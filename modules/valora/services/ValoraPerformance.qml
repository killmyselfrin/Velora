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
    property string legacyRestore: ""
    property double lastRefreshMs: 0

    readonly property int minimumRefreshInterval: 6000

    signal gameModeApplied(bool enabled)

    // Keep the snapshot in the compositor's Lua state. Reloading its full
    // config to exit Game Mode would replace live output modes and layouts.
    readonly property string modernGameModeExpression: `
local function option(name)
    local value = hl.get_config(name)
    assert(value ~= nil, name)
    return value
end
if not __valora_game_restore then
    __valora_game_restore = {
        animations = { enabled = option("animations.enabled") },
        decoration = { shadow = { enabled = option("decoration.shadow.enabled") },
            blur = { enabled = option("decoration.blur.enabled") }, rounding = option("decoration.rounding") },
        general = { gaps_in = option("general.gaps_in"), gaps_out = option("general.gaps_out"),
            border_size = option("general.border_size") }
    }
end
hl.config({ animations = { enabled = false }, decoration = { shadow = { enabled = false }, blur = { enabled = false }, rounding = 0 }, general = { gaps_in = 0, gaps_out = 0, border_size = 1 } })
`.trim()
    readonly property string restoreGameModeExpression: `
if __valora_game_restore then
    hl.config(__valora_game_restore)
    __valora_game_restore = nil
else
    hl.config({ animations = { enabled = true } })
end
`.trim()

    // On Hyprlang, read only the settings we change. In particular, do not
    // reload the entire compositor when the user leaves Game Mode.
    readonly property var legacyOptions: ({
        "animations:enabled": 0, "decoration:shadow:enabled": 0,
        "decoration:blur:enabled": 0, "decoration:rounding": 0,
        "general:gaps_in": 0, "general:gaps_out": 0, "general:border_size": 1
    })

    function legacyBatches(output: string): var {
        const apply = [], restore = []
        const lines = output.trim().split(/\n\s*\n/)
        const keys = Object.keys(root.legacyOptions)
        if (lines.length !== keys.length) return null
        for (let i = 0; i < keys.length; ++i) {
            const key = keys[i]
            let data
            try { data = JSON.parse(lines[i]) } catch (_) { continue }
            if (data?.option !== key) continue
            const raw = data.int ?? data.bool ?? data.custom
            const value = typeof raw === "boolean" ? String(Number(raw)) : String(raw ?? "").trim()
            const valid = key.startsWith("general:gaps_") ? /^-?\d+( +-?\d+){0,3}$/ : /^\d+$/
            if (!valid.test(value)) continue
            apply.push("keyword " + key + " " + root.legacyOptions[key])
            restore.push("keyword " + key + " " + value)
        }
        return apply[0] === "keyword animations:enabled 0"
            ? { apply: apply.join("; "), restore: restore.join("; ") } : null
    }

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
            gameModeCommand.command = ["hyprctl", "eval", root.restoreGameModeExpression]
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
        stdout: StdioCollector { id: gameModeOutput }

        stderr: StdioCollector {
            onStreamFinished: {
                const value = String(text ?? "").trim()
                root.commandError = value.length > 0 ? value.split("\n").pop() : ""
            }
        }

        onExited: (exitCode, exitStatus) => {
            const reply = gameModeOutput.text.trim()
            if (exitCode === 0 && (!reply || reply === "ok")) {
                root.commandSucceeded()
                return
            }

            // Older versions and 0.55–0.56 with a .conf file can reject eval
            // on stdout while still returning exit status zero.
            if (!legacyGameModeCommand.running && /unknown (request|command)|eval is only supported|unrecognized|invalid command/i.test(reply + " " + root.commandError)) {
                root.commandError = ""
                legacyGameModeCommand.capture = root.requestedGameMode
                if (root.requestedGameMode) {
                    const query = Object.keys(root.legacyOptions).map(key => "getoption " + key).join("; ")
                    legacyGameModeCommand.exec(["hyprctl", "-j", "--batch", query])
                } else {
                    legacyGameModeCommand.exec(["hyprctl", "--batch", root.legacyRestore || "keyword animations:enabled 1"])
                }
                return
            }

            root.commandFailed(root.commandError || reply.split("\n")[0])
        }
    }

    Process {
        id: legacyGameModeCommand
        property bool capture: false
        stdout: StdioCollector { id: legacyOutput }

        stderr: StdioCollector {
            onStreamFinished: {
                const value = String(text ?? "").trim()
                root.commandError = value.length > 0 ? value.split("\n").pop() : ""
            }
        }

        onExited: (exitCode, exitStatus) => {
            const reply = legacyOutput.text.trim()
            if (legacyGameModeCommand.capture) {
                legacyGameModeCommand.capture = false
                const batches = exitCode === 0 ? root.legacyBatches(reply) : null
                if (!batches) {
                    root.commandFailed(root.commandError)
                    return
                }
                root.legacyRestore = batches.restore
                Qt.callLater(() => legacyGameModeCommand.exec(["hyprctl", "--batch", batches.apply]))
                return
            }
            if (exitCode !== 0 || !/^(ok\s*)*$/i.test(reply)) {
                root.commandFailed(root.commandError)
                return
            }
            if (!root.requestedGameMode) root.legacyRestore = ""
            root.commandSucceeded()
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
            "if state=$(hyprctl -j getoption animations.enabled 2>/dev/null) && [[ $state == *'{'* ]]; then printf '%s\\n' \"$state\"; else hyprctl -j getoption animations:enabled 2>/dev/null; fi"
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
