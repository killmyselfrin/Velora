pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

// One PATH and QML module check per session. A settings page can explicitly
// refresh it after installing a feature. Never poll pacman from a UI binding.
Singleton {
    id: root

    property var snapshot: null
    readonly property bool ready: snapshot !== null
    readonly property bool checking: probe.running
    readonly property var capture: snapshot?.capture ?? ({})
    readonly property var desktop: snapshot?.desktop ?? ({})

    function has(tool: string): bool {
        return ready && capture[tool] === undefined && desktop[tool] === undefined
    }

    function refresh(): void {
        if (!probe.running)
            probe.running = true
    }

    Process {
        id: probe
        command: ["python3", Quickshell.shellPath("scripts/runtime-tools.py"), "--runtime"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const value = JSON.parse(text)
                    if (value.capture && value.desktop) root.snapshot = value
                } catch (error) {
                    console.warn("[Valora] Tool discovery failed. Run valora doctor deps.")
                }
            }
        }
    }
}
