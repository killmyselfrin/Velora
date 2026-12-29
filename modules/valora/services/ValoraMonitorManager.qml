pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

import qs.modules.valora.config
import "MonitorModes.js" as Modes

Singleton {
    id: root

    property var monitors: []
    property var profiles: ({})
    property bool ready: false
    property bool profilesReady: false
    property bool refreshing: false
    property string errorMessage: ""
    property string actionError: ""
    property string profileError: ""
    property var knownOutputs: []
    property bool restoreRequested: true

    property var writes: []
    property var activeWrite: null
    property var restoreChecks: []
    readonly property bool writing: activeWrite !== null || writes.length > 0
    readonly property int restoreLimit: 6
    readonly property bool verifying: restoreChecks.some(check => check.attempts < root.restoreLimit)
    readonly property bool busy: refreshing || writing || verifying
    onRefreshingChanged: {
        if (!refreshing && writes.length) Qt.callLater(root.writeNext)
    }
    property var pendingPrevious: null
    property var pendingConfig: null
    readonly property bool pending: pendingConfig !== null
    readonly property string pendingMonitorName: pendingConfig?.name ?? ""
    property int revertSeconds: 0
    property double revertAt: 0
    property int readbackAttempts: 0
    readonly property bool pendingVerified: pending && readbackAttempts > 0
        && !writing && !refreshing && !errorMessage && profilesReady
        && Modes.matches(monitorByName(pendingMonitorName), pendingConfig)

    signal configurationApplied(string monitorName)
    signal configurationConfirmed(string monitorName)
    signal configurationReverted(string monitorName)

    function monitorByName(name: string): var {
        return root.monitors.find(monitor => monitor.name === name) ?? null
    }

    function normalizeMode(value: string): string {
        return String(value ?? "").replace(/Hz$/i, "")
    }

    function currentConfiguration(name: string): var {
        const monitor = root.monitorByName(name)
        if (!Modes.editable(monitor)) return null
        const saved = Modes.sameDisplay(monitor, root.profiles[name]) ? Modes.config(root.profiles[name]) : null
        const format = String(monitor.currentFormat ?? "")
        return Modes.config({
            name: name,
            mode: Modes.current(monitor).mode,
            position: Modes.position(monitor),
            scale: monitor.scale,
            transform: monitor.transform,
            vrr: saved?.vrr ?? (monitor.vrr ? 1 : -1),
            bitdepth: /101010|2101010/.test(format) ? 10 : /8888/.test(format) ? 8 : saved?.bitdepth ?? 8
        })
    }

    // Only validated output names, positions and numeric modes reach either IPC syntax.
    function buildCommand(c, legacy: bool): var {
        if (legacy)
            return ["keyword", "monitor", `${c.name},${c.mode},${c.position},${c.scale},transform,${c.transform},vrr,${c.vrr},bitdepth,${c.bitdepth}`]
        return ["eval", `hl.monitor({ output = "${c.name}", mode = "${c.mode}", position = "${c.position}", scale = ${c.scale}, transform = ${c.transform}, vrr = ${c.vrr}, bitdepth = ${c.bitdepth} })`]
    }

    // Serialize writes. Closing Settings while a mode change is in flight must
    // leave the rollback last, even if the first hyprctl is slow to return.
    function enqueue(config, purpose: string): void {
        root.writes = root.writes.concat([{ config, purpose, legacy: false }])
        Qt.callLater(root.writeNext)
    }

    function writeNext(): void {
        if (root.refreshing || root.activeWrite || !root.writes.length) return
        root.activeWrite = root.writes[0]
        root.writes = root.writes.slice(1)
        const job = root.activeWrite
        if (!Modes.sameDisplay(root.monitorByName(job.config.name), job.config)) {
            root.activeWrite = null
            Qt.callLater(root.writeNext)
            refreshDelay.restart()
            return
        }
        writer.exec(["timeout", "4", "hyprctl"].concat(root.buildCommand(job.config, job.legacy)))
    }

    function finishWrite(exitCode: int, output: string, error: string): void {
        const job = root.activeWrite
        root.activeWrite = null
        const reply = output.trim()
        if (!job.legacy && /unknown (request|command)|eval is only supported|unrecognized|invalid command/i.test(reply + " " + error)) {
            root.writes = [Object.assign({}, job, { legacy: true })].concat(root.writes)
        } else if (exitCode !== 0 || (reply !== "" && !/^(ok|nil)$/i.test(reply))) {
            if (job.purpose === "preview" && root.pending)
                root.revertTemporary()
            root.actionError = job.purpose === "rollback" ? qsTr("Could not restore the previous display mode.")
                : qsTr("Hyprland rejected the display settings.")
        } else if (job.purpose === "rollback" || job.purpose === "restore") {
            root.restoreChecks = root.restoreChecks.concat([{ config: job.config, attempts: 0 }])
        }
        if (root.writes.length)
            Qt.callLater(root.writeNext)
        else
            refreshDelay.restart()
    }

    function applyTemporary(value): void {
        if (root.pending || root.busy || !root.profilesReady || root.errorMessage) return
        const config = Modes.config(value)
        const monitor = config && root.monitorByName(config.name)
        if (!Modes.editable(monitor) || !Modes.supported(monitor, config.mode)) {
            root.actionError = qsTr("This display mode is no longer available.")
            return
        }
        const previous = root.currentConfiguration(config.name)
        if (!previous) {
            root.actionError = qsTr("Could not capture the current monitor state.")
            return
        }
        root.actionError = ""
        root.pendingPrevious = Object.assign(previous, { make: monitor.make, model: monitor.model })
        root.readbackAttempts = 0
        root.pendingConfig = config
        root.revertSeconds = 15
        root.revertAt = Date.now() + 15000
        revertTick.restart()
        root.enqueue(config, "preview")
    }

    function finishPreview(): void {
        revertTick.stop()
        root.pendingConfig = null
        root.pendingPrevious = null
        root.readbackAttempts = 0
        root.revertSeconds = 0
    }

    function saveProfile(value): void {
        const name = value.name
        const monitor = root.monitorByName(name)
        // Freeze the actual timings, including the result of an explicit
        // "Preferred" reset. A later reload must not guess another rate.
        const config = Object.assign({}, value, { make: monitor.make, model: monitor.model,
            mode: Modes.current(monitor).mode })
        const next = Object.assign({}, root.profiles)
        next[name] = config
        root.persist(next)
    }

    function removeProfile(name: string): void {
        if (root.pending || root.busy || !root.profilesReady || !Modes.isOutput(name)) return
        const next = Object.assign({}, root.profiles)
        delete next[name]
        root.persist(next)
        root.configurationConfirmed(name)
    }

    function persist(next): void {
        root.actionError = ""
        root.profiles = next
        profileFile.setText(JSON.stringify({ schemaVersion: 1, monitors: next }, null, 2) + "\n")
    }

    function saveCurrent(name: string): void {
        if (root.pending || root.busy || root.errorMessage || !root.profilesReady) return
        const current = root.currentConfiguration(name)
        if (!current) return
        root.actionError = ""
        root.saveProfile(current)
        root.configurationConfirmed(name)
    }

    function confirmTemporary(): void {
        if (!root.pendingVerified) return
        const name = root.pendingMonitorName
        root.saveProfile(root.pendingConfig)
        root.finishPreview()
        root.configurationConfirmed(name)
    }

    function revertTemporary(): void {
        if (!root.pending) return
        const name = root.pendingMonitorName
        const previous = root.pendingPrevious
        const monitor = root.monitorByName(name)
        root.finishPreview()
        if (Modes.sameDisplay(monitor, previous) && !monitor.disabled)
            root.enqueue(previous, "rollback")
        root.configurationReverted(name)
    }

    function resetToPreferred(name: string): void {
        root.applyTemporary({ name, mode: "preferred", position: "auto", scale: 1, transform: 0, vrr: -1, bitdepth: 8 })
    }

    // Account for failed reads as well as valid snapshots. A disconnected
    // compositor must not leave the page (or its retry button) busy forever.
    function verifyRestores(valid: bool): void {
        if (root.restoreChecks.length && !root.writing) {
            root.restoreChecks = root.restoreChecks.filter(check => {
                const monitor = root.monitorByName(check.config.name)
                if (valid && (!Modes.sameDisplay(monitor, check.config) || Modes.matches(monitor, check.config))) return false
                check.attempts = Math.min(root.restoreLimit, check.attempts + 1)
                // No reply does not prove that the rollback failed. Keep the
                // check for the next manual refresh, without polling forever.
                if (!valid || check.attempts < root.restoreLimit) return true
                root.actionError = qsTr("Could not restore the previous display mode.")
                return false
            })
            if (root.verifying) refreshDelay.restart()
        }
    }

    function applySavedProfiles(): void {
        if (!root.ready || !root.profilesReady || root.errorMessage || root.refreshing) return
        if (root.pending) {
            const monitor = root.monitorByName(root.pendingMonitorName)
            if (!Modes.sameDisplay(monitor, root.pendingPrevious) || monitor.disabled) {
                root.revertTemporary()
                root.actionError = qsTr("The display was disconnected.")
            } else if (!root.writing) {
                ++root.readbackAttempts
                if (root.pendingVerified) {
                    if (root.readbackAttempts === 1) root.configurationApplied(monitor.name)
                } else if (root.readbackAttempts < 8) {
                    refreshDelay.restart()
                } else {
                    root.revertTemporary()
                    root.actionError = qsTr("The display did not switch to the requested mode.")
                }
            }
        }

        // Reconcile on boot, hotplug and compositor config reload only. A
        // manual refresh must never overwrite an external mode change.
        const previous = root.knownOutputs
        const reload = root.restoreRequested
        root.restoreRequested = false
        root.knownOutputs = root.monitors.filter(Modes.editable)
            .map(m => ({ name: m.name, make: m.make, model: m.model }))
        for (const monitor of root.monitors) {
            if (!Modes.editable(monitor) || monitor.name === root.pendingMonitorName
                    || (!reload && previous.some(p => Modes.sameDisplay(monitor, p)))) continue
            const profile = root.profiles[monitor.name]
            const config = Modes.config(profile)
            if (!config || !Modes.sameDisplay(monitor, profile) || !Modes.supported(monitor, config.mode)) continue
            // Fullscreen VRR is a policy, while hyprctl only reports its instantaneous state.
            if (Modes.matches(monitor, config) && config.vrr <= 1
                    && (config.vrr < 0 || monitor.vrr === Boolean(config.vrr))) continue
            root.enqueue(Object.assign(config, { make: monitor.make, model: monitor.model }), "restore")
        }
    }

    function refresh(): void {
        if (root.refreshing || root.writing) {
            refreshDelay.restart()
            return
        }
        root.refreshing = true
        monitorProbe.exec(["timeout", "4", "hyprctl", "-j", "monitors", "all"])
    }

    function dpms(name: string, enabled: bool): void {
        if (root.pending || root.busy || root.errorMessage || !Modes.isOutput(name) || !root.monitorByName(name)) return
        const action = enabled ? "enable" : "disable"
        const code = `hl.dispatch(hl.dsp.dpms({ action = "${action}", monitor = "${name}" }))`
        Quickshell.execDetached(["hyprctl", "eval", code])
        refreshDelay.restart()
    }

    Connections {
        target: Hyprland
        function onRawEvent(event): void {
            if (event.name === "configreloaded")
                root.restoreRequested = true
            else if (!["monitoradded", "monitoraddedv2", "monitorremoved", "monitorremovedv2"].includes(event.name))
                return
            refreshDelay.restart()
        }
    }

    Process {
        id: writer
        environment: ({ LANG: "C", LC_ALL: "C" })
        stdout: StdioCollector { id: writeOutput }
        stderr: StdioCollector { id: writeErrors }
        onExited: exitCode => root.finishWrite(exitCode, writeOutput.text, writeErrors.text)
    }

    ValoraUserFile {
        id: profileFile
        location: ValoraPaths.monitorConfigFile
        watchChanges: true
        onUnavailable: root.profileError = qsTr("Could not prepare the Valora config directory.")
        onLoaded: {
            try {
                const parsed = JSON.parse(profileFile.text())
                if (!parsed?.monitors || typeof parsed.monitors !== "object" || Array.isArray(parsed.monitors))
                    throw new Error("Missing monitor profiles")
                root.profiles = parsed.monitors
                root.profilesReady = true
                root.profileError = ""
                if (!root.pending && !root.busy) root.applySavedProfiles()
            } catch (error) {
                root.profilesReady = false
                root.profileError = qsTr("Could not read the display profiles.")
            }
        }

        onFileChanged: profileReload.restart()
        onSaveFailed: {
            root.actionError = qsTr("Could not save the display profile.")
            profileReload.restart()
        }
        onLoadFailed: error => {
            root.profilesReady = error === FileViewError.FileNotFound
            root.profileError = root.profilesReady ? "" : qsTr("Could not read the display profiles.")
            root.profiles = ({})
            if (!root.pending && !root.busy) root.applySavedProfiles()
        }
    }

    function readMonitorOutput(exitCode: int, output: string): void {
        root.refreshing = false
        root.ready = true
        // hyprctl can write connection errors to stdout. Only a successful
        // query is a monitor snapshot, even if the failure looks like JSON.
        if (exitCode !== 0) {
            root.errorMessage = qsTr("hyprctl could not read the monitor state.")
            root.verifyRestores(false)
            return
        }
        try {
            const parsed = JSON.parse(output)
            if (!Array.isArray(parsed) || parsed.some(item => typeof item?.name !== "string" || !item.name.trim()))
                throw new Error("Expected a monitor list")
            const next = parsed.map(item => ({
                name: item.name,
                description: String(item?.description ?? ""),
                make: String(item?.make ?? ""),
                model: String(item?.model ?? ""),
                width: Number(item?.width ?? 0),
                height: Number(item?.height ?? 0),
                refreshRate: Number(item?.refreshRate ?? 0),
                x: Number(item?.x ?? 0),
                y: Number(item?.y ?? 0),
                scale: Number(item?.scale ?? 1),
                transform: Number(item?.transform ?? 0),
                focused: Boolean(item?.focused),
                disabled: Boolean(item?.disabled),
                dpmsStatus: item?.dpmsStatus === undefined ? true : Boolean(item.dpmsStatus),
                vrr: Boolean(item?.vrr),
                currentFormat: String(item?.currentFormat ?? ""),
                mirrorOf: String(item?.mirrorOf ?? "none"),
                availableModes: Array.isArray(item?.availableModes)
                    ? item.availableModes.map(mode => root.normalizeMode(mode))
                    : []
            }))
            root.monitors = next
            root.errorMessage = ""
            root.verifyRestores(true)
            root.applySavedProfiles()
        } catch (error) {
            root.errorMessage = qsTr("Could not parse Hyprland monitor information.")
            root.verifyRestores(false)
            console.warn("[ValoraMonitorManager] hyprctl monitor parse failed:", error)
        }
    }

    Process {
        id: monitorProbe
        environment: ({ LANG: "C", LC_ALL: "C" })

        stdout: StdioCollector { id: monitorOutput }

        onExited: (exitCode, exitStatus) => root.readMonitorOutput(exitCode, monitorOutput.text)
    }

    Timer {
        id: refreshDelay
        interval: 350
        repeat: false
        onTriggered: root.refresh()
    }

    Timer {
        id: profileReload
        interval: 100
        repeat: false
        onTriggered: profileFile.reload()
    }

    Timer {
        id: revertTick
        interval: 1000
        repeat: true
        onTriggered: {
            root.revertSeconds = Math.max(0, Math.min(root.revertSeconds - 1, Math.ceil((root.revertAt - Date.now()) / 1000)))
            if (root.revertSeconds <= 0)
                root.revertTemporary()
        }
    }

    Component.onCompleted: root.refresh()
}
