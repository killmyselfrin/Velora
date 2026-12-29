pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

import qs.modules.valora.config

Singleton {
    id: root

    property bool automaticUpdates: false
    property bool preferenceReady: false
    property bool checking: false
    property bool applying: false
    property bool updateAvailable: false
    property bool channelOlder: false
    property string currentRevision: ""
    property string latestRevision: ""
    property string latestVersion: ""
    property string channel: "main"
    property string errorText: ""
    property string lastApplyError: ""
    property string lastCheckedText: ""
    property bool autoApplyAfterCheck: false

    readonly property string preferencePath: ValoraPaths.join(ValoraPaths.stateDirectory, "updater-mode.state")
    // A check can finish after the user starts a sensitive operation. The
    // same reason is read again over IPC immediately before the service stop.
    property bool captureSelecting: false
    readonly property string restartBlocker: ValoraRecorder.blocked
        ? qsTr("Unlock the session and finish authentication before restarting Valora.")
        : root.captureSelecting || ValoraRecorder.busy
            ? qsTr("Finish the screen capture before restarting Valora.")
        : ValoraMonitorManager.pending || ValoraMonitorManager.writing || ValoraMonitorManager.verifying
            ? qsTr("Confirm or undo the display change before restarting Valora.")
        : ValoraBackup.busy
            ? qsTr("Wait for the backup or restore to finish.")
        : !ValoraConfig.ready || ValoraConfig.localChangesPending || ValoraConfig.applyingHyprland
            ? qsTr("Wait for Valora to finish saving settings.") : ""

    readonly property string updaterScript: Quickshell.shellPath("scripts/update-valora.py")
    readonly property string currentShortRevision: root.currentRevision.length >= 7 ? root.currentRevision.slice(0, 7) : root.currentRevision
    readonly property string latestShortRevision: root.latestRevision.length >= 7 ? root.latestRevision.slice(0, 7) : root.latestRevision

    function setExperimental(value: bool): void {
        if (!root.preferenceReady || root.checking || root.applying) return
        root.automaticUpdates = false
        root.channel = value ? "experimental" : "main"
        preferenceFile.setText(value ? "experimental\n" : "manual\n")
        root.checkNow(false)
    }

    function setAutomaticUpdates(value: bool): void {
        if (!root.preferenceReady || root.channel !== "main" || root.applying) return
        root.automaticUpdates = value
        preferenceFile.setText(value ? "automatic\n" : "manual\n")
    }

    function invalidateCheck(): void {
        root.updateAvailable = false
        root.channelOlder = false
        root.latestRevision = ""
        root.latestVersion = ""
        root.lastCheckedText = ""
    }

    function checkNow(allowAutomaticApply = false): void {
        if (root.checking || checkProcess.running || root.applying)
            return
        root.invalidateCheck()
        root.autoApplyAfterCheck = allowAutomaticApply
        root.errorText = ""
        root.checking = true
        checkProcess.running = true
    }

    function applyUpdate(): void {
        if (root.applying || root.checking || root.restartBlocker || !root.updateAvailable || root.channelOlder
                || !/^[0-9a-f]{40}$/.test(root.latestRevision))
            return
        root.errorText = ""
        root.lastApplyError = ""
        root.applying = true
        const transactionId = `${root.latestShortRevision}-${Date.now()}`
        applyProcess.command = [
            "systemd-run",
            "--user",
            "--quiet",
            "--wait",
            "--pipe",
            "--collect",
            `--unit=valora-update-${transactionId}`,
            "python3",
            root.updaterScript,
            "--channel", root.channel,
            "apply",
            "--revision",
            root.latestRevision
        ]
        applyProcess.running = true
    }

    function consumeCheckPayload(payload: string): void {
        root.invalidateCheck()
        try {
            const line = String(payload ?? "").trim().split("\n").filter(value => value.trim().length > 0).pop() ?? ""
            const data = JSON.parse(line)
            if (data.ok !== true) {
                root.errorText = String(data.error ?? qsTr("Update check failed"))
                return
            }
            if (data.channel !== root.channel || !/^[0-9a-f]{40}$/.test(String(data.latest))
                    || typeof data.available !== "boolean" || typeof data.older !== "boolean") {
                root.errorText = qsTr("Could not read update information")
                return
            }
            root.currentRevision = String(data.current ?? "")
            root.latestRevision = String(data.latest ?? "")
            root.latestVersion = String(data.latest_version ?? "")
            root.channelOlder = data.older
            root.updateAvailable = data.available && !data.older && root.currentRevision !== root.latestRevision
            root.lastCheckedText = Qt.formatDateTime(new Date(), "HH:mm")
            root.errorText = ""
            root.lastApplyError = String(data.last_error ?? "")

        } catch (error) {
            root.errorText = qsTr("Could not read update information")
        }
    }

    Component.onCompleted: {
        startupCheck.start()
        periodicCheck.start()
    }

    // An unpacked checkout may have no revision marker. Reading it locally
    // keeps the diagnostic summary useful even before the first online check.
    FileView {
        id: revisionFile
        printErrors: false
        path: Quickshell.shellPath("REVISION")
        onLoaded: {
            const value = revisionFile.text().trim()
            if (/^[0-9a-f]{40}$/.test(value))
                root.currentRevision = value
        }
    }

    ValoraUserFile {
        id: preferenceFile
        location: root.preferencePath

        onLoaded: {
            const mode = preferenceFile.text().trim()
            root.channel = mode === "experimental" ? "experimental" : "main"
            root.automaticUpdates = mode === "automatic"
            root.preferenceReady = true
        }
        onLoadFailed: error => {
            root.preferenceReady = error === FileViewError.FileNotFound
            root.automaticUpdates = false
        }
        onSaveFailed: {
            root.automaticUpdates = false
            root.preferenceReady = false
            preferenceFile.reload()
        }
    }

    // Keep login/startup warm-up free of network and git work. Manual checks
    // remain immediate; the automatic check begins only after the shell has had
    // enough time to settle and the user has started interacting with it.
    Timer {
        id: startupCheck
        interval: 90000
        repeat: false
        onTriggered: root.checkNow(true)
    }

    Timer {
        id: periodicCheck
        interval: 6 * 60 * 60 * 1000
        repeat: true
        onTriggered: root.checkNow(false)
    }

    Process {
        id: checkProcess
        command: ["python3", root.updaterScript, "--channel", root.channel, "check"]

        stdout: StdioCollector {
            onStreamFinished: root.consumeCheckPayload(text)
        }

        stderr: StdioCollector {
            onStreamFinished: {
                const value = String(text ?? "").trim()
                if (value.length > 0 && root.errorText.length === 0)
                    root.errorText = value.split("\n").pop()
            }
        }

        onExited: (exitCode, exitStatus) => {
            // applyUpdate() rejects concurrent checks. Wait until the
            // process has exited before considering an automatic install.
            const automaticApplyRequested = root.autoApplyAfterCheck
            root.checking = false
            root.autoApplyAfterCheck = false
            if (exitCode !== 0 && root.errorText.length === 0)
                root.errorText = qsTr("Update check failed")
            if (exitCode !== 0 || root.errorText.length > 0)
                root.invalidateCheck()
            if (exitCode === 0 && root.errorText.length === 0
                    && root.updateAvailable && root.automaticUpdates
                    && automaticApplyRequested)
                Qt.callLater(() => {
                    if (root.automaticUpdates && root.channel === "main")
                        root.applyUpdate()
                })
        }
    }

    Process {
        id: applyProcess

        stdout: StdioCollector {
            onStreamFinished: {
                const lines = String(text ?? "").trim().split("\n").filter(value => value.trim().length > 0)
                if (lines.length === 0)
                    return
                try {
                    const data = JSON.parse(lines[lines.length - 1])
                    if (!data.ok) {
                        root.errorText = String(data.error ?? qsTr("Update failed"))
                        root.lastApplyError = root.errorText
                    } else {
                        root.lastApplyError = ""
                    }
                } catch (error) {
                    // The updater may write progress before its final JSON record.
                }
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                const value = String(text ?? "").trim()
                if (value.length > 0 && root.errorText.length === 0) {
                    root.errorText = value.split("\n").pop()
                    root.lastApplyError = root.errorText
                }
            }
        }

        onExited: (exitCode, exitStatus) => {
            root.applying = false
            if (exitCode !== 0 && root.errorText.length === 0) {
                root.errorText = qsTr("Update installation failed")
                root.lastApplyError = root.errorText
            }
            if (exitCode === 0)
                Qt.callLater(() => root.checkNow(false))
        }
    }
}
