pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

// No probes at shell startup, no default sink writes. Only explicit Settings
// actions operate the dedicated transient PipeWire client.
Singleton {
    id: root
    property bool available: false
    property bool running: false
    property bool linked: false
    property var targets: []
    property bool compressor: false
    property string error: ""
    readonly property bool busy: worker.running

    function request(args: var): void {
        if (worker.running)
            return
        root.error = ""
        worker.exec(["python3", Quickshell.shellPath("scripts/audio-engine.py")].concat(args))
    }

    function refresh(): void { request(["status"]) }
    function bypass(): void { request(["stop"]) }
    function start(serial: string, gains: var, balance: real, compress: bool): void {
        if (!available || running)
            return
        let args = ["start", serial, "--gains"].concat(gains.map(g => String(g)))
        args.push("--balance", String(balance))
        if (compress) args.push("--compress")
        request(args)
    }

    function consume(payload: string): void {
        try {
            const result = JSON.parse(payload)
            root.available = result.available === true
            root.running = result.running === true
            root.linked = result.linked === true
            root.compressor = result.compressor === true
            root.targets = Array.isArray(result.targets) ? result.targets : []
            root.error = String(result.error ?? "")
        } catch (e) {
            root.available = false
            root.error = "command"
        }
    }

    Process {
        id: worker
        stdout: StdioCollector { id: reply }
        onExited: (exitCode, exitStatus) => root.consume(reply.text)
    }
}
