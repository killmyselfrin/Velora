pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

import qs.modules.valora.config

Singleton {
    id: root

    property bool busy: false
    property string operation: ""
    property string lastPath: ""
    property var result: ({})
    readonly property bool succeeded: !busy && result.ok === true
    readonly property bool canRestore: succeeded && operation === "inspect" && !!result.revision
    readonly property bool ready: !busy && ValoraConfig.ready && !ValoraConfig.localChangesPending

    function start(action: string, value): void {
        const path = ValoraPaths.cleanPath(value)
        if (!root.ready || !path || !["export", "inspect", "restore"].includes(action))
            return
        const args = ["python3", Quickshell.shellPath("scripts/valora-backup.py"), action,
                      action === "export" ? "--output" : "--input", path]
        if (action === "restore") {
            if (!root.canRestore || root.lastPath !== path)
                return
            args.push("--revision", root.result.revision)
        } else if (action === "inspect") {
            args.push("--summary")
        }
        root.busy = true
        root.operation = action
        root.lastPath = path
        root.result = {}
        worker.exec(args)
    }

    function dismiss(): void {
        if (root.busy && root.operation !== "inspect") return
        root.operation = ""
        root.lastPath = ""
        root.result = {}
    }

    function restartShell(): void {
        Quickshell.execDetached(["valora", "restart"])
    }

    Process {
        id: worker
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text)
                    if (data && typeof data === "object")
                        root.result = data
                } catch (error) {
                    root.result = {}
                }
            }
        }
        onExited: (exitCode, exitStatus) => {
            if (!root.operation)
                root.result = {}
            else if (exitCode !== 0 || !root.result.ok)
                root.result = {ok: false, code: root.result.code,
                    error: root.result.error || qsTr("The backup tool exited with an error.")}
            root.busy = false
        }
    }
}
