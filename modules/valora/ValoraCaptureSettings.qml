pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.modules.valora.config
import qs.modules.valora.services

Column {
    id: root
    property string highlightedControl: ""
    property bool withSound: false
    readonly property string recordingPath: {
        const path = Quickshell.env("VALORA_RECORDING_DIR") || root.mediaFolder(ValoraPaths.videos, "Videos")
        return path.startsWith("/") ? path : ValoraPaths.join(ValoraPaths.home, path)
    }
    readonly property string imagePath: ValoraPaths.join(root.mediaFolder(ValoraPaths.pictures, "Pictures"), "Screenshots")
    readonly property var missing: Array.from(new Set(Object.values(ValoraTools.capture)))
    readonly property bool allowed: !ValoraState.screenLocked && !ValoraState.authenticating
    spacing: ValoraTheme.spacing

    function mediaFolder(path: string, fallback: string): string {
        return path.startsWith("/") && path.replace(/\/$/, "") !== ValoraPaths.home
            ? path : ValoraPaths.join(ValoraPaths.home, fallback)
    }

    function controlTarget(key: string): Item {
        return key === "captureTools" ? tools : video
    }

    function shortcut(key: string): string {
        const value = ValoraConfig.keybinds[key]
        return value ? "   ·   " + String(value).replace("SUPER", "Super").replace("SHIFT", "Shift")
            .replace(/\s*\+\s*/g, "\u202f+\u202f") : ""
    }

    GridLayout {
        width: parent.width
        columns: width >= 760 ? 2 : 1
        columnSpacing: ValoraTheme.spacing
        rowSpacing: ValoraTheme.spacing

        ValoraSettingsSummary {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: 1
            title: qsTr("Screenshot") + root.shortcut("screenshot")
            detail: qsTr("Copy a selection or an entire display to the clipboard.")
                + (ValoraConfig.captureSave ? "\n" + root.imagePath : "")
            artwork: Item {
                implicitWidth: 62
                implicitHeight: 50
                Rectangle {
                    anchors.fill: parent
                    radius: ValoraTheme.radius
                    color: ValoraTheme.surfaceRaised
                    border.color: ValoraTheme.border
                    Rectangle {
                        anchors.centerIn: parent
                        width: 42; height: 28
                        radius: ValoraTheme.radiusSmall
                        color: ValoraTheme.accentSoft
                        border.color: ValoraTheme.accent
                        ValoraIcon {
                            anchors.centerIn: parent
                            text: "crop_free"
                            color: ValoraTheme.accent
                            iconSize: 20
                        }
                    }
                }
            }
            actions: ValoraActionButton {
                objectName: "captureSelection"
                icon: "crop_free"
                label: qsTr("Select area")
                emphasized: true
                enabled: root.allowed && ValoraRecorder.screenshotAvailable
                onTriggered: ValoraState.setSurfaceOpen("regionSelector", true)
            }
        }

        ValoraSettingsSummary {
            id: video
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: 1
            highlighted: root.highlightedControl === "recording"
            title: qsTr("Screen recording") + root.shortcut("regionRecord")
            artwork: Item {
                implicitWidth: 62
                implicitHeight: 50
                Rectangle {
                    anchors.fill: parent
                    radius: ValoraTheme.radius
                    color: ValoraTheme.surfaceRaised
                    border.color: ValoraRecorder.busy ? ValoraTheme.critical : ValoraTheme.border
                    ValoraIcon {
                        anchors.centerIn: parent
                        text: ValoraRecorder.busy ? "stop_circle" : "videocam"
                        iconSize: 26
                        color: ValoraRecorder.busy ? ValoraTheme.critical : ValoraTheme.accent
                    }
                    Rectangle {
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: 5
                        width: 7; height: 7; radius: 4
                        visible: ValoraRecorder.busy
                        color: ValoraTheme.critical
                    }
                }
            }
            detail: ValoraRecorder.stopping ? qsTr("Saving…")
                : ValoraRecorder.busy ? ValoraRecorder.elapsedText + "  ·  " + (ValoraRecorder.captureSound
                    ? qsTr("System audio") : qsTr("Video only"))
                : ValoraRecorder.externalRecording ? qsTr("Another recorder is active")
                : (root.withSound && ValoraRecorder.soundAvailable ? qsTr("System audio · No microphone") : qsTr("Video only"))
                    + "  ·  MP4\n" + root.recordingPath
            actions: Row {
                readonly property alias primaryAction: recordButton
                spacing: 8

                ValoraIconButton {
                    objectName: "captureSound"
                    visible: !ValoraRecorder.recording && !ValoraRecorder.busy
                    buttonSize: 36
                    enabled: ValoraRecorder.soundAvailable
                    icon: emphasized ? "volume_up" : "volume_off"
                    emphasized: enabled && root.withSound
                    Accessible.role: Accessible.CheckBox
                    Accessible.checked: emphasized
                    Accessible.name: qsTr("System audio · No microphone")
                    onClicked: root.withSound = !root.withSound
                }
                ValoraActionButton {
                    id: recordButton
                    objectName: "captureVideo"
                    icon: ValoraRecorder.busy ? "stop" : "videocam"
                    label: ValoraRecorder.busy ? qsTr("Stop recording") : qsTr("Select screen area")
                    destructive: ValoraRecorder.busy
                    enabled: ValoraRecorder.busy ? !ValoraRecorder.stopping
                        : root.allowed && ValoraRecorder.available && !ValoraRecorder.externalRecording
                    onTriggered: {
                        if (ValoraRecorder.busy) ValoraRecorder.stop()
                        else ValoraRecorder.startRegion(root.withSound && ValoraRecorder.soundAvailable)
                    }
                }
            }
        }
    }

    ValoraSettingsSummary {
        id: tools
        width: parent.width
        highlighted: root.highlightedControl === "captureTools"
        icon: !ValoraTools.ready || root.missing.length ? "build" : "check_circle"
        title: ValoraTools.checking ? qsTr("Checking tools…")
            : !ValoraTools.ready ? qsTr("Unable to check tools")
            : root.missing.length ? qsTr("Missing packages") : qsTr("Capture tools are installed")
        detail: !ValoraTools.ready ? "valora doctor capture"
            : root.missing.length ? root.missing.join("  ·  ") + "\nArch / CachyOS    valora deps --capture"
                + (ValoraTools.capture.slurp ? "\n" + qsTr("slurp is only needed for CLI selection and OCR.") : "")
            : "grim  ·  wl-clipboard  ·  wf-recorder  ·  ffmpeg"
        actions: ValoraActionButton {
            label: qsTr("Check again")
            icon: "refresh"
            enabled: !ValoraTools.checking
            onTriggered: {
                ValoraTools.refresh()
                ValoraRecorder.refreshExternalState()
            }
        }
    }
}
