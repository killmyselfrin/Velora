pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.valora.config
import "../config/AppTransparency.js" as Apps

// Only explicit edits reach the native config writer. Switching a theme,
// importing a shell profile or seeing a new window cannot edit another app.
Singleton {
    id: root
    property var active: null
    property var queue: []
    property string error: ""
    readonly property bool busy: !!active || queue.length > 0
    readonly property var rules: {
        let result = ValoraConfig.appTransparency
        if (active) result = Apps.updated(result, active)
        for (const job of queue) result = Apps.updated(result, job)
        return result
    }

    function request(id: string, percent: int): void {
        const app = Apps.adapter(id)
        const index = Apps.indexOf(rules, id)
        if (!app) {
            // Discard an old whole-window rule without running any helper.
            if (percent === -1 && index >= 0)
                ValoraConfig.appTransparency = Apps.updated(ValoraConfig.appTransparency, {appId: id, percent: -1})
            return
        }
        if (percent < -1 || percent > 100 || (index < 0 && (rules.length >= 64 || percent === -1))) return
        root.error = ""
        const job = {appId: id, app: app, percent: percent}
        root.queue = queue.filter(pending => pending.app !== app).concat([job])
        root.startNext()
    }

    function startNext(): void {
        if (active || !queue.length) return
        root.active = queue[0]
        root.queue = queue.slice(1)
        worker.exec(["python3", Quickshell.shellPath("scripts/app_backgrounds.py"),
            active.app, active.percent === -1 ? "remove" : String(active.percent)])
    }

    function finish(code: int): void {
        if (!active) return
        if (code === 0) {
            ValoraConfig.appTransparency = Apps.updated(ValoraConfig.appTransparency, active)
        } else {
            root.error = code === 2 ? qsTr("%1 has a linked, custom or edited configuration. It was left unchanged.").arg(active.app)
                : qsTr("Could not save the background for %1. Check file permissions.").arg(active.app)
            root.queue = queue.filter(job => job.app !== active.app)
        }
        root.active = null
        Qt.callLater(root.startNext)
    }

    Process {
        id: worker
        onExited: (exitCode, exitStatus) => root.finish(exitStatus === 0 ? exitCode : 3)
    }
}
