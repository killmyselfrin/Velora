pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property bool available: ValoraTools.has("wf-recorder")
    readonly property bool soundAvailable: available && ValoraTools.has("pactl")
    readonly property bool screenshotAvailable: ValoraTools.has("grim") && ValoraTools.has("wl-copy")
    property bool blocked: false
    property bool externalRecording: false
    property string lastError: ""
    property string captureMode: "fullscreen"
    property string captureOutput: ""
    property bool captureSound: false
    property double startedAtMs: 0
    property int elapsedSeconds: 0
    property bool stopping: false
    property bool saved: false

    readonly property string recorderScript: Quickshell.shellPath("scripts/videos/record.sh")
    readonly property bool ownedRecording: recordProcess.running && root.startedAtMs > 0
    readonly property bool recording: root.ownedRecording || root.externalRecording
    readonly property bool busy: recordProcess.running || root.stopping
    readonly property string elapsedText: root.formatElapsed(root.elapsedSeconds)

    signal selectionRequested(bool sound)
    signal captureStarted(string mode)
    signal captureStopped()

    function formatElapsed(seconds): string {
        const value = Math.max(0, Math.floor(Number(seconds) || 0))
        const minutes = Math.floor(value / 60)
        const remainder = value % 60
        return String(minutes).padStart(2, "0") + ":" + String(remainder).padStart(2, "0")
    }

    function refreshExternalState(): void {
        if (!stateProbe.running && !root.busy)
            stateProbe.running = true
    }

    function startSelected(output: string, geometry: string, sound: bool): bool {
        if (root.blocked || root.busy)
            return false

        root.captureMode = geometry.length ? "region" : "fullscreen"
        root.captureOutput = output
        root.captureSound = sound
        root.lastError = ""
        root.saved = false
        // Availability can change without restarting the shell. The helper
        // checks its dependencies again and reports a specific exit code.
        const command = ["bash", root.recorderScript, "--owned"]
        if (output.length)
            command.push("--output", output)
        if (geometry.length)
            command.push("--region", geometry)
        else
            command.push("--fullscreen")
        if (sound)
            command.push("--sound")
        recordProcess.command = command
        recordProcess.running = true
        return true
    }

    function startFullscreen(sound): bool {
        return root.startSelected("", "", !!sound)
    }

    function startRegion(sound): bool {
        if (root.blocked || root.busy)
            return false
        root.selectionRequested(!!sound)
        return true
    }

    function stop(): bool {
        if (!recordProcess.running || root.stopping)
            return false
        root.stopping = true
        // Quickshell may inherit ignored SIGINT as a background job. Use
        // SIGTERM for the helper, which forwards SIGINT to its encoder only.
        recordProcess.signal(15)
        return true
    }

    function toggleFullscreen(sound): bool {
        return root.busy ? root.stop() : root.startFullscreen(sound)
    }

    function failure(code: int): string {
        switch (code) {
        case 20: return qsTr("Install wf-recorder to record the screen.")
        case 21: return qsTr("Choose an available display.")
        case 22: return qsTr("System audio is unavailable. Try recording without sound.")
        case 23: return qsTr("Check access to your video folder.")
        case 26: return qsTr("Install libpulse (pactl) for system audio.")
        case 25: return qsTr("The video was saved without system audio.")
        default: return qsTr("Check the selected area and available disk space.")
        }
    }

    onBlockedChanged: if (root.blocked) root.stop()
    Component.onDestruction: root.stop()

    Connections {
        target: Quickshell
        function onScreensChanged(): void {
            if (root.busy && root.captureOutput && !Quickshell.screens.some(s => s.name === root.captureOutput))
                root.stop()
        }
    }

    Process {
        id: stateProbe
        command: ["bash", "-c", "pgrep -u \"$UID\" -x wf-recorder >/dev/null"]
        onExited: exitCode => {
            if (!root.busy)
                root.externalRecording = exitCode === 0
        }
    }

    Process {
        id: recordProcess
        // Only consume the helper's protocol. Encoder diagnostics can be
        // arbitrarily long and contain device names and paths.
        stdout: SplitParser {
            onRead: line => {
                if (line === "recording") {
                    if (!root.available) ValoraTools.refresh()
                    root.externalRecording = false
                    root.startedAtMs = Date.now()
                    root.elapsedSeconds = 0
                    root.captureStarted(root.captureMode)
                } else if (line === "saved") {
                    root.saved = true
                }
            }
        }
        onExited: exitCode => {
            const cancelled = root.stopping && !root.startedAtMs
            const completed = root.saved && exitCode === 0
            root.startedAtMs = 0
            root.elapsedSeconds = 0
            root.stopping = false
            if (exitCode === 20 || exitCode === 26) ValoraTools.refresh()
            if (completed) {
                root.captureStopped()
                if (!root.blocked)
                    ValoraNotifications.transientMessage(qsTr("Recording saved"), qsTr("MP4 in your video folder"))
            } else if (!cancelled) {
                root.lastError = root.failure(exitCode)
                if (!root.blocked)
                    ValoraNotifications.transientMessage(exitCode === 25 ? qsTr("Recording saved") : qsTr("Recording unavailable"), root.lastError)
            }
            Qt.callLater(root.refreshExternalState)
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.ownedRecording
        onTriggered: root.elapsedSeconds = Math.max(0, Math.floor((Date.now() - root.startedAtMs) / 1000))
    }

    Timer {
        interval: 1600
        repeat: true
        running: root.externalRecording && !root.ownedRecording
        onTriggered: root.refreshExternalState()
    }

    IpcHandler {
        target: "recorder"

        function status(): string {
            return JSON.stringify({
                available: root.available,
                recording: root.recording,
                owned: root.ownedRecording,
                stopping: root.stopping,
                mode: root.captureMode,
                sound: root.captureSound,
                elapsed: root.elapsedSeconds,
                error: root.lastError
            })
        }

        function fullscreen(): string {
            return root.startFullscreen(false) ? "started" : (root.busy ? "already-recording" : "unavailable")
        }

        function region(): string {
            return root.startRegion(false) ? "selecting" : (root.busy ? "already-recording" : "unavailable")
        }

        function stop(): string {
            return root.stop() ? "stopping" : "not-recording"
        }

        function toggle(): string {
            const wasRecording = root.busy
            const changed = root.toggleFullscreen(false)
            if (!changed)
                return "unavailable"
            return wasRecording ? "stopping" : "started"
        }
    }

    Component.onCompleted: {
        stateProbe.running = true
    }
}
