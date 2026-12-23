pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool gameModeActive: false
    property bool busy: false
    property bool requestedGameMode: false
    property bool applyPending: false
    property string lastError: ""
    property string probeError: ""
    property string commandError: ""
    property double lastRefreshMs: 0

    readonly property int minimumRefreshInterval: 6000

    signal gameModeApplied(bool enabled)

    readonly property string modernGameModeExpression:
        "hl.config({ animations = { enabled = false }, decoration = { shadow = { enabled = false }, blur = { enabled = false }, rounding = 0 }, general = { gaps_in = 0, gaps_out = 0, border_size = 1 } })"

    function refreshGameMode(force): void {
        if (gameModeProbe.running || gameModeCommand.running || legacyGameModeCommand.running)
            return

        const forced = force === true
        const now = Date.now()
        if (!forced && root.lastRefreshMs > 0
                && now - root.lastRefreshMs < root.minimumRefreshInterval)
            return

        root.lastRefreshMs = now
        root.busy = true
        gameModeProbe.running = true
    }

    function setGameMode(enabled: bool): void {
        if (root.busy || gameModeProbe.running || gameModeCommand.running || legacyGameModeCommand.running || root.gameModeActive === enabled)
            return

        root.busy = true
        root.requestedGameMode = enabled
        root.applyPending = true
        root.lastError = ""
        root.commandError = ""

        if (enabled) {
            gameModeCommand.command = ["hyprctl", "eval", root.modernGameModeExpression]
        } else {
            gameModeCommand.command = ["hyprctl", "reload"]
        }
        gameModeCommand.running = true
    }

    function toggleGameMode(): void {
        root.setGameMode(!root.gameModeActive)
    }

    function commandSucceeded(): void {
        root.lastError = ""
        settleTimer.restart()
    }

    function commandFailed(message: string): void {
        root.busy = false
        root.applyPending = false
        root.lastError = message.length > 0 ? message : qsTr("Hyprland rejected the performance-mode request")
        errorRefreshTimer.restart()
    }

    // A missing value is not "animations off". Cache only a complete,
    // successful read and never confirm a command from a later refresh.
    function finishProbe(exitCode: int, output: string): void {
        const confirming = root.applyPending
        root.applyPending = false
        root.busy = false
        let value
        if (exitCode === 0) {
            try {
                const payload = JSON.parse(output)
                value = payload?.int ?? payload?.bool ?? payload?.value
            } catch (_) {
                value = undefined
            }
        }
        if (![true, false, 1, 0, "1", "0", "true", "false"].includes(value)) {
            root.probeError = exitCode === 0 ? qsTr("Could not read Hyprland animation state")
                : qsTr("Could not query Hyprland performance state")
            if (confirming)
                root.lastError = root.probeError
            return
        }

        if (root.lastError === root.probeError)
            root.lastError = ""
        root.probeError = ""
        root.gameModeActive = [false, 0, "0", "false"].includes(value)
        if (!confirming)
            return
        if (root.gameModeActive === root.requestedGameMode) {
            root.lastError = ""
            root.gameModeApplied(root.gameModeActive)
            return
        }

        root.lastError = qsTr("Hyprland did not apply the requested performance state")
    }

    Process {
        id: gameModeCommand

        stderr: StdioCollector {
            onStreamFinished: {
                const value = String(text ?? "").trim()
                root.commandError = value.length > 0 ? value.split("\n").pop() : ""
            }
        }

        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0) {
                root.commandSucceeded()
                return
            }

            // Hyprland <= 0.54 does not expose `hyprctl eval`. Keep the old
            // keyword path only as a compatibility fallback instead of making
            // the current 0.55+ runtime depend on deprecated hyprlang IPC.
            if (root.requestedGameMode && !legacyGameModeCommand.running) {
                root.commandError = ""
                legacyGameModeCommand.running = true
                return
            }

            root.commandFailed(root.commandError)
        }
    }

    Process {
        id: legacyGameModeCommand
        command: [
            "hyprctl", "--batch",
            "keyword animations:enabled 0; keyword decoration:shadow:enabled 0; keyword decoration:blur:enabled 0; keyword general:gaps_in 0; keyword general:gaps_out 0; keyword general:border_size 1; keyword decoration:rounding 0"
        ]

        stderr: StdioCollector {
            onStreamFinished: {
                const value = String(text ?? "").trim()
                root.commandError = value.length > 0 ? value.split("\n").pop() : ""
            }
        }

        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0)
                root.commandSucceeded()
            else
                root.commandFailed(root.commandError)
        }
    }

    Process {
        id: gameModeProbe
        property string response: ""

        // We only need shell fallback semantics for Hyprland's old/new option
        // spelling. A non-login shell avoids user profile startup on every
        // cached Control Center refresh.
        command: [
            "bash", "-c",
            "hyprctl -j getoption animations.enabled 2>/dev/null || hyprctl -j getoption animations:enabled 2>/dev/null"
        ]

        onRunningChanged: {
            if (running)
                response = ""
        }

        stdout: StdioCollector {
            onStreamFinished: gameModeProbe.response = String(text ?? "")
        }

        onExited: exitCode => root.finishProbe(exitCode, gameModeProbe.response)
    }

    Timer {
        id: settleTimer
        interval: 260
        repeat: false
        onTriggered: root.refreshGameMode(true)
    }

    Timer {
        id: errorRefreshTimer
        interval: 420
        repeat: false
        onTriggered: root.refreshGameMode(true)
    }

    Component.onCompleted: root.refreshGameMode(true)
}
