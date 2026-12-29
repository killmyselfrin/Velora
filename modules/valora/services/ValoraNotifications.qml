pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

import qs.modules.valora.config

Singleton {
    id: root

    property bool silent: false
    property bool focusActive: false
    property int nextId: 0
    property int readThrough: 0
    property int feedbackId: 0
    property bool historyLoaded: false
    property bool historyWritable: false
    property bool clearedDuringStartup: false
    // Restored rows are plain data. Only live clients need Qt objects, signal
    // connections and timers, regardless of the previous profile's size.
    property var list: []
    readonly property int historyLimit: 100
    readonly property var history: root.list.filter(entry => !entry.isTransient)
    readonly property int unread: root.history.filter(entry => entry.notificationId > root.readThrough).length
    readonly property bool popupInhibited: root.silent || root.focusActive
    readonly property var popupList: root.list.filter(entry => entry.popup)
    readonly property var groupsByAppName: {
        const groups = Object.create(null)
        for (const entry of root.history) {
            const app = entry.appName || qsTr("Notification")
            if (!groups[app]) groups[app] = { count: 0, time: 0 }
            ++groups[app].count
            groups[app].time = Math.max(groups[app].time, entry.time)
        }
        return groups
    }
    readonly property var appNameList: Object.keys(groupsByAppName).sort((a, b) =>
        groupsByAppName[b].time - groupsByAppName[a].time)

    component NotificationEntry: QtObject {
        id: entry
        required property int notificationId
        readonly property bool legacy: false
        property Notification notification: null
        readonly property var actions: notification ? notification.actions.map(action => ({
            identifier: action.identifier, text: action.text
        })) : []
        property bool popup: false
        property bool isTransient: false
        property string appIcon: ""
        property string appName: ""
        property string body: ""
        property string image: ""
        property string summary: ""
        property double time: 0
        property string urgency: "normal"
        property Timer timer: null

        function showFor(milliseconds: int): void {
            if (timer) timer.stop()
            if (!popup || milliseconds === 0) return
            if (!timer) timer = expiry.createObject(entry, { owner: entry })
            timer.interval = milliseconds < 0 ? 7000 : milliseconds
            timer.restart()
        }

        function release(dismiss: bool): void {
            if (timer) timer.stop()
            const client = notification
            notification = null
            if (dismiss && client) client.dismiss()
            entry.destroy()
        }
    }

    Component {
        id: expiry
        Timer {
            required property NotificationEntry owner
            onTriggered: {
                if (owner.isTransient) root.discardNotification(owner.notificationId)
                else owner.popup = false
            }
        }
    }

    Component {
        id: entryComponent
        NotificationEntry {}
    }

    // Quickshell updates an existing object in-place for a replacement ID.
    // Read the complete new payload once after the property change burst.
    Component {
        id: liveComponent
        NotificationEntry {
            id: live
            property Connections events: Connections {
                target: live.notification
                function onClosed(): void { root.remove(live.notificationId, false) }
                function onSummaryChanged(): void { live.queueUpdate() }
                function onBodyChanged(): void { live.queueUpdate() }
                function onAppNameChanged(): void { live.queueUpdate() }
                function onAppIconChanged(): void { live.queueUpdate() }
                function onImageChanged(): void { live.queueUpdate() }
                function onUrgencyChanged(): void { live.queueUpdate() }
                function onTransientChanged(): void { live.queueUpdate() }
                function onActionsChanged(): void { live.queueUpdate() }
                function onExpireTimeoutChanged(): void { live.queueUpdate() }
            }

            function queueUpdate(): void { Qt.callLater(live.update) }

            function update(): void {
                const client = notification
                if (!client) return
                if (client.transient && root.popupInhibited) {
                    root.discardNotification(notificationId)
                    return
                }
                const wasTransient = isTransient
                isTransient = client.transient
                appIcon = client.appIcon
                appName = client.appName
                summary = client.summary
                body = client.body
                image = client.image
                urgency = client.urgency === NotificationUrgency.Critical ? "critical"
                    : client.urgency === NotificationUrgency.Low ? "low" : "normal"
                time = Date.now()
                popup = !root.popupInhibited
                showFor(client.expireTimeout)
                if (wasTransient !== isTransient) root.enforceLimits()
                if (!wasTransient || !isTransient) root.saveHistory()
            }
        }
    }

    function enforceLimits(): void {
        // Transient feedback must never push a real message out of history.
        // Preserve the user's unbounded pre-RC history until they dismiss it.
        const recent = root.history.filter(entry => !entry.legacy)
        const excess = recent.slice(0, Math.max(0, recent.length - root.historyLimit))
        const temporary = root.list.filter(entry => entry.isTransient)
        const removed = excess.concat(temporary.slice(0, -3))
        if (removed.length === 0) return
        root.list = root.list.filter(entry => !removed.includes(entry))
        for (const old of removed) if (old.notificationId > 0) old.release(true)
    }

    function append(entry): void {
        root.list = [...root.list, entry]
        root.enforceLimits()
        if (!entry.isTransient) root.saveHistory()
    }

    function dismissFeedback(): void {
        if (root.feedbackId > 0) root.discardNotification(root.feedbackId)
    }

    function transientMessage(title: string, detail: string): void {
        if (root.popupInhibited) return
        root.dismissFeedback()
        root.feedbackId = ++root.nextId
        const entry = entryComponent.createObject(root, {
            notificationId: root.feedbackId, popup: true, isTransient: true,
            appName: "Valora", summary: title, body: detail, time: Date.now()
        })
        entry.showFor(3000)
        root.append(entry)
    }

    function markAllRead(): void { root.readThrough = root.nextId }

    function remove(id: int, dismiss: bool): void {
        const entry = root.list.find(item => item.notificationId === id)
        if (!entry) return
        if (root.feedbackId === id) root.feedbackId = 0
        root.list = root.list.filter(item => item !== entry)
        if (!entry.isTransient) root.saveHistory()
        if (id > 0) entry.release(dismiss)
    }

    function discardNotification(id: int): void { root.remove(id, true) }

    function discardAllNotifications(): void {
        const entries = root.list.slice()
        root.list = []
        root.feedbackId = 0
        for (const entry of entries) if (entry.notificationId > 0) entry.release(true)
        root.clearedDuringStartup = !root.historyLoaded
        root.historyWritable = historyFile.directoryReady
        if (root.historyLoaded && root.historyWritable) root.writeHistory()
    }

    function attemptInvokeAction(id: int, identifier: string): void {
        const client = root.list.find(item => item.notificationId === id)?.notification
        const action = client?.actions.find(item => item.identifier === identifier)
        if (!action) return
        const resident = client.resident
        action.invoke()
        if (!resident) root.discardNotification(id)
    }

    onPopupInhibitedChanged: {
        if (!root.popupInhibited) return
        for (const entry of root.popupList.slice()) {
            if (entry.isTransient) root.discardNotification(entry.notificationId)
            else {
                entry.popup = false
                if (entry.timer) entry.timer.stop()
            }
        }
    }

    NotificationServer {
        actionsSupported: true
        bodyMarkupSupported: false
        bodySupported: true
        imageSupported: true
        keepOnReload: false
        persistenceSupported: true

        onNotification: notification => {
            if (notification.transient && root.popupInhibited) return
            notification.tracked = true
            const entry = liveComponent.createObject(root, {
                notificationId: ++root.nextId, notification,
                popup: !root.popupInhibited, isTransient: notification.transient
            })
            entry.update()
            root.append(entry)
        }
    }

    function serializable(entry): var {
        return {
            legacy: entry.legacy || undefined,
            appIcon: entry.appIcon, appName: entry.appName, body: entry.body,
            image: entry.image.startsWith("image://") ? "" : entry.image,
            summary: entry.summary, time: entry.time, urgency: entry.urgency
        }
    }

    function saveHistory(): void {
        if (root.historyLoaded && root.historyWritable) historySave.restart()
    }

    function writeHistory(): void {
        historySave.stop()
        historyFile.setText(JSON.stringify(root.history.map(root.serializable)))
    }

    Timer {
        id: historySave
        interval: 100
        onTriggered: root.writeHistory()
    }

    function restoreHistory(saved): void {
        const live = root.list.slice()
        if (!root.clearedDuringStartup) {
            const restored = []
            for (const row of saved) {
                if (!row || typeof row !== "object" || Array.isArray(row) || row.isTransient) continue
                // A notification can arrive before disk I/O completes.
                // Negative IDs keep historical cards separate from live IDs.
                restored.push({
                    notificationId: -(restored.length + 1), actions: [],
                    legacy: row.legacy === true || Number.isInteger(row.notificationId),
                    appIcon: String(row.appIcon ?? ""), appName: String(row.appName ?? ""),
                    body: String(row.body ?? ""), image: String(row.image ?? ""),
                    summary: String(row.summary ?? ""), time: Number(row.time) || 0,
                    urgency: String(row.urgency ?? "normal")
                })
            }
            root.list = restored.concat(live)
            root.enforceLimits()
        }
        root.historyWritable = true
        root.historyLoaded = true
        if (root.clearedDuringStartup || live.some(entry => !entry.isTransient)) root.saveHistory()
    }

    ValoraUserFile {
        id: historyFile
        location: ValoraPaths.notificationsFile
        onLoaded: {
            try {
                const saved = JSON.parse(historyFile.text())
                if (!Array.isArray(saved)) throw new Error("Expected an array")
                root.restoreHistory(saved)
            } catch (error) {
                root.historyLoaded = true
                console.warn("[Valora] Notification history left unchanged:", error)
            }
        }
        onUnavailable: root.historyLoaded = true
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound) root.restoreHistory([])
            else root.historyLoaded = true
        }
    }
}
