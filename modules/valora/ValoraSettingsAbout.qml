pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

import qs.modules.valora.services

Item {
    id: root

    property string version: "development"
    property string copied: ""
    property bool played: false
    property int tab: 0

    readonly property bool busy: ValoraUpdater.applying || ValoraUpdater.checking
    readonly property string updateTitle: ValoraUpdater.applying
        ? qsTr("Installing update…")
        : ValoraUpdater.checking
            ? qsTr("Checking for updates…")
            : ValoraUpdater.errorText.length > 0 || ValoraUpdater.lastApplyError.length > 0
                ? qsTr("Update check needs attention")
                : ValoraUpdater.channelOlder ? qsTr("Installed build is newer")
                : ValoraUpdater.updateAvailable
                    ? qsTr("A new Valora build is available")
                    : ValoraUpdater.lastCheckedText.length > 0
                        ? qsTr("Valora is up to date")
                        : qsTr("Not checked yet")

    readonly property string updateDetail: ValoraUpdater.applying
        ? qsTr("Valora is validating the official archive, applying the runtime and will restart automatically when it is ready.")
        : ValoraUpdater.updateAvailable && ValoraUpdater.restartBlocker ? ValoraUpdater.restartBlocker
        : ValoraUpdater.errorText || ValoraUpdater.lastApplyError || (ValoraUpdater.channelOlder
            ? qsTr("This channel would downgrade Valora. Choose another channel or wait for a newer build.")
            : ValoraUpdater.updateAvailable ? qsTr("Installing this build will restart Valora.")
            : qsTr("Updates are checked directly against the official Valora repository."))

    readonly property string revisionSummary: {
        if (!ValoraUpdater.latestRevision)
            return qsTr("Channel · %1").arg(ValoraUpdater.channel)
        const current = ValoraUpdater.currentShortRevision.length > 0 ? ValoraUpdater.currentShortRevision : "—"
        const latest = (ValoraUpdater.latestVersion ? ValoraUpdater.latestVersion + " · " : "")
            + (ValoraUpdater.latestShortRevision || "—")
        const checked = ValoraUpdater.lastCheckedText.length > 0
            ? qsTr(" · checked %1").arg(ValoraUpdater.lastCheckedText)
            : ""
        return qsTr("%1 channel · current %2 · latest %3%4")
            .arg(ValoraUpdater.channel)
            .arg(current)
            .arg(latest)
            .arg(checked)
    }

    readonly property string diagnosticTitle: ValoraDiagnostics.running
        ? qsTr("Checking runtime health…")
        : !ValoraDiagnostics.hasResult
            ? qsTr("Runtime health not checked")
            : ValoraDiagnostics.lastOk
                ? qsTr("Runtime smoke passed")
                : qsTr("Runtime smoke needs attention")

    readonly property string diagnosticDetail: ValoraDiagnostics.running
        ? qsTr("Checking live IPC and recent Quickshell/QML errors from the current Valora session.")
        : !ValoraDiagnostics.hasResult
            ? qsTr("Run the non-destructive smoke check to verify live IPC and recent runtime errors.")
            : ValoraDiagnostics.lastOk
                ? qsTr("No high-signal QML or runtime failures were found in the current session.")
                : (ValoraDiagnostics.errorText.length > 0
                    ? ValoraDiagnostics.errorText
                    : qsTr("The current session reported a runtime problem. Copy the output for details."))

    function diagnosticsText(): string {
        const runtimeState = ValoraDiagnostics.running
            ? "running"
            : !ValoraDiagnostics.hasResult
                ? "not checked"
                : ValoraDiagnostics.lastOk ? "pass" : "attention"
        const lines = [
            "Valora " + root.version,
            ValoraSystemInfo.distroName,
            "Kernel: " + ValoraSystemInfo.kernelVersion,
            "CPU: " + ValoraSystemInfo.cpu,
            "GPU: " + ValoraSystemInfo.gpu,
            "Memory: " + ValoraSystemInfo.memory,
            "Shell: " + ValoraSystemInfo.shell,
            "Update channel: " + ValoraUpdater.channel,
            "Revision: " + (ValoraUpdater.currentRevision || "unknown"),
            "Runtime smoke: " + runtimeState,
            "",
            "Diagnostic commands:",
            "valora doctor all",
            "valora doctor compositor",
            "valora validate smoke"
        ]
        return lines.join("\n")
    }

    function goTo(control: string): void {
        tab = control === "diagnostics" ? 1 : 0
        list.contentY = 0
    }

    function copyText(key: string, value: string): void {
        Quickshell.clipboardText = value
        copied = key
        copiedTimer.restart()
    }

    onTabChanged: if (tab === 1) {
        root.played = true
        ValoraSystemInfo.refresh()
    }

    FileView {
        id: versionFile
        path: Quickshell.shellPath("VERSION")
        onLoaded: root.version = versionFile.text().trim() || "development"
    }

    Timer {
        id: copiedTimer
        interval: 1400
        onTriggered: root.copied = ""
    }

    ValoraSettingsTabs {
        id: tabs
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(ValoraTheme.settingsWidth(root.width), 520)
        y: 8
        labels: [qsTr("Updates"), qsTr("Diagnostics")]
        currentIndex: root.tab
        onChosen: index => root.goTo(index === 1 ? "diagnostics" : "updates")
    }

    Flickable {
        id: list
        anchors.fill: parent
        anchors.topMargin: tabs.y + tabs.height + 2
        contentWidth: width
        contentHeight: content.implicitHeight + 24
        clip: true
        onContentYChanged: if (logo.height > 0 && contentY >= logo.height) root.played = true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        ColumnLayout {
            id: content
            width: ValoraTheme.settingsWidth(list.width)
            anchors.horizontalCenter: parent.horizontalCenter
            y: 10
            spacing: 10

            ValoraSettingsSummary {
                id: logo
                Layout.fillWidth: true
                title: "Valora · " + root.version
                detail: "Éther  /  Hyprland · Quickshell" + (ValoraUpdater.currentShortRevision
                    ? "  ·  " + ValoraUpdater.currentShortRevision : "")
                artwork: Item {
                    implicitWidth: 54
                    implicitHeight: 54
                    Image {
                        anchors.fill: parent
                        source: Qt.resolvedUrl("../../assets/icons/valora.svg")
                        sourceSize: Qt.size(128, 128)
                        visible: !player.item?.ready
                    }
                    // Running without Qt Lottie must never block page creation.
                    Loader {
                        id: player
                        anchors.fill: parent
                        active: root.visible && root.tab === 0 && !root.played
                            && list.contentY < logo.height && ValoraMotion.transformMotionEnabled
                            && ValoraTools.has("Qt/labs/lottieqt")
                        source: active ? Qt.resolvedUrl("optional/ValoraVelaLottie.qml") : ""
                    }
                    Connections {
                        target: player.item
                        ignoreUnknownSignals: true
                        function onFinished(): void { root.played = true }
                    }
                }
                actions: ValoraActionButton {
                    icon: "code"
                    label: qsTr("Valora repository")
                    onTriggered: Qt.openUrlExternally("https://github.com/killmyselfrin/Velora")
                }
            }

            ValoraSettingsSummary {
                Layout.fillWidth: true
                visible: root.tab === 0
                icon: root.busy ? "sync" : ValoraUpdater.errorText ? "error"
                    : ValoraUpdater.channelOlder ? "history" : ValoraUpdater.updateAvailable ? "new_releases" : "update"
                highlighted: ValoraUpdater.updateAvailable || ValoraUpdater.errorText.length > 0
                title: root.updateTitle
                detail: root.updateDetail + "\n" + root.revisionSummary
                actions: GridLayout {
                    columns: root.width < 404 ? 1 : 2
                    columnSpacing: 8
                    ValoraActionButton {
                        icon: "refresh"
                        label: qsTr("Check")
                        enabled: !root.busy && ValoraUpdater.preferenceReady
                        emphasized: !ValoraUpdater.updateAvailable
                        onTriggered: ValoraUpdater.checkNow(false)
                    }
                    ValoraActionButton {
                        visible: ValoraUpdater.updateAvailable
                        icon: "download"
                        label: qsTr("Update now")
                        enabled: !root.busy && !ValoraUpdater.restartBlocker
                        emphasized: true
                        onTriggered: ValoraUpdater.applyUpdate()
                    }
                }
            }

            ValoraSettingsControlRow {
                Layout.fillWidth: true
                visible: root.tab === 0
                standalone: true
                enabled: ValoraUpdater.preferenceReady && !ValoraUpdater.applying && ValoraUpdater.channel === "main"
                entry: ({
                    key: "automaticUpdates", type: "toggle", icon: "autorenew", label: qsTr("Automatic updates"),
                    detail: qsTr("Install main updates at startup. New packages may require permission. Later checks only report updates.")
                })
                serviceBinding: ({
                    value: ValoraUpdater.automaticUpdates,
                    write: checked => ValoraUpdater.setAutomaticUpdates(checked)
                })
            }

            ValoraSettingsControlRow {
                Layout.fillWidth: true
                visible: root.tab === 0
                standalone: true
                enabled: ValoraUpdater.preferenceReady && !root.busy
                entry: ({
                    key: "experimental", type: "toggle", icon: "science", label: qsTr("Experimental channel"),
                    detail: qsTr("Preview builds require manual installation. Switching channels disables automatic updates.")
                })
                serviceBinding: ({
                    value: ValoraUpdater.channel === "experimental",
                    write: checked => ValoraUpdater.setExperimental(checked)
                })
            }

            ValoraSettingsSummary {
                Layout.fillWidth: true
                visible: root.tab === 0
                icon: "waving_hand"
                title: qsTr("Introduction")
                detail: qsTr("Replay the butterfly intro.")
                actions: ValoraActionButton {
                    icon: "replay"
                    label: qsTr("Show again")
                    onTriggered: ValoraStartupState.replayIntro()
                }
            }

            ValoraSettingsSummary {
                Layout.fillWidth: true
                visible: root.tab === 1
                icon: ValoraDiagnostics.running ? "progress_activity" : !ValoraDiagnostics.hasResult
                    ? "monitor_heart" : ValoraDiagnostics.lastOk ? "check_circle" : "warning"
                title: root.diagnosticTitle
                detail: root.diagnosticDetail + (ValoraDiagnostics.hasResult
                    ? "\n" + qsTr("Checked %1 · valora validate smoke").arg(ValoraDiagnostics.lastCheckedText || "—") : "")
                highlighted: ValoraDiagnostics.hasResult && !ValoraDiagnostics.lastOk
                actions: GridLayout {
                    columns: root.width < 476 ? 1 : 2
                    columnSpacing: 8
                    ValoraActionButton {
                        icon: "monitor_heart"
                        label: ValoraDiagnostics.running ? qsTr("Checking…") : qsTr("Run check")
                        enabled: !ValoraDiagnostics.running
                        emphasized: true
                        onTriggered: ValoraDiagnostics.runSmoke()
                    }
                    ValoraActionButton {
                        visible: ValoraDiagnostics.lastOutput.length > 0 && !ValoraDiagnostics.running
                        icon: root.copied === "raw" ? "check" : "content_copy"
                        label: root.copied === "raw" ? qsTr("Copied") : qsTr("Copy output")
                        onTriggered: root.copyText("raw", ValoraDiagnostics.lastOutput)
                    }
                }
            }

            ValoraSettingsSummary {
                Layout.fillWidth: true
                visible: root.tab === 1
                icon: "devices"
                title: qsTr("System")
                detail: qsTr("The summary includes device details. Logs are copied separately.")
                actions: GridLayout {
                    columns: root.width < 422 ? 1 : 2
                    columnSpacing: 8
                    ValoraActionButton {
                        icon: "refresh"
                        label: qsTr("Refresh")
                        enabled: !ValoraSystemInfo.refreshing
                        onTriggered: ValoraSystemInfo.refresh(true)
                    }
                    ValoraActionButton {
                        icon: root.copied === "info" ? "check" : "content_copy"
                        label: root.copied === "info" ? qsTr("Copied") : qsTr("Copy info")
                        onTriggered: root.copyText("info", root.diagnosticsText())
                    }
                }
            }

            Loader {
                Layout.fillWidth: true
                active: root.tab === 1
                visible: active
                sourceComponent: ValoraSurface {
                    implicitHeight: specs.implicitHeight + 14
                    showInnerRim: false
                    showSheen: false
                    surfaceRadius: ValoraTheme.radiusLarge
                    idleColor: ValoraTheme.surfaceDeep
                    Column {
                        id: specs
                        anchors.centerIn: parent
                        width: parent.width - 26
                        spacing: 2
                        SystemRow { width: parent.width; icon: "computer"; label: qsTr("Distribution"); value: ValoraSystemInfo.distroName }
                        SystemRow { width: parent.width; icon: "terminal"; label: qsTr("Kernel"); value: ValoraSystemInfo.kernelVersion }
                        SystemRow { width: parent.width; icon: "memory"; label: qsTr("CPU"); value: ValoraSystemInfo.cpu }
                        SystemRow { width: parent.width; icon: "developer_board"; label: qsTr("GPU"); value: ValoraSystemInfo.gpu }
                        SystemRow { width: parent.width; icon: "memory_alt"; label: qsTr("Memory"); value: ValoraSystemInfo.memory }
                        SystemRow { width: parent.width; icon: "hard_drive"; label: qsTr("Disk"); value: ValoraSystemInfo.disk }
                        SystemRow { width: parent.width; icon: "code"; label: qsTr("Shell"); value: ValoraSystemInfo.shell }
                        SystemRow { width: parent.width; icon: "package_2"; label: qsTr("Packages"); value: ValoraSystemInfo.packages }
                    }
                }
            }

            ValoraActionButton {
                visible: root.tab === 1
                Layout.maximumWidth: content.width
                icon: root.copied === "doctor" ? "check" : "terminal"
                label: root.copied === "doctor" ? qsTr("Copied") : qsTr("Copy doctor command")
                onTriggered: root.copyText("doctor", "valora doctor all")
            }
        }
    }

    component SystemRow: RowLayout {
        id: systemRow
        required property string icon
        required property string label
        required property string value

        spacing: 10
        ValoraIcon {
            text: systemRow.icon
            iconSize: 17
            color: ValoraTheme.textMuted
        }
        Text {
            Layout.preferredWidth: Math.min(140, systemRow.width * 0.32)
            Layout.minimumWidth: 0
            Layout.topMargin: 8
            Layout.bottomMargin: 8
            text: systemRow.label
            font.family: ValoraTheme.interfaceFont
            color: ValoraTheme.text
            font.pixelSize: ValoraTheme.typeClock
            font.weight: Font.Medium
            wrapMode: Text.Wrap
        }
        Text {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            text: systemRow.value || (ValoraSystemInfo.refreshing ? qsTr("Loading…") : qsTr("Not detected"))
            textFormat: Text.PlainText
            font.family: ValoraTheme.interfaceFont
            color: ValoraTheme.textMuted
            font.pixelSize: ValoraTheme.typeClock
            horizontalAlignment: Text.AlignRight
            wrapMode: Text.Wrap
        }
    }
}
