pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import QtMultimedia
import Quickshell.Hyprland
import Quickshell.Io

import qs.modules.valora.config
import qs.modules.valora.services

Item {
    id: root

    required property var context
    readonly property date now: timeSource.now
    property bool entered: false

    readonly property bool motionAllowed: ValoraMotion.transformMotionEnabled
    property string outputName: ""
    readonly property string wallpaperSource: ValoraConfig.wallpaperPathForScreen(outputName) || ValoraPaths.defaultWallpaperPath

    property string layoutName: ""
    Process {
        id: keyboard
        command: ["hyprctl", "-j", "devices"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const devices = JSON.parse(text).keyboards ?? []
                    const device = devices.find(item => item.main) ?? devices[0]
                    root.layoutName = device?.active_keymap ?? ""
                } catch (error) { root.layoutName = "" }
            }
        }
    }
    Connections {
        target: Hyprland
        function onRawEvent(event): void {
            if (event.name === "activelayout")
                keyboard.running = true
        }
    }
    Component.onCompleted: {
        Qt.callLater(() => root.entered = root.visible)
        keyboard.running = true
    }

    onVisibleChanged: entered = visible
    onMotionAllowedChanged: {
        if (!motionAllowed && failureAnimation.running) {
            failureAnimation.stop()
            failureTranslate.x = 0
        }
    }
    ValoraTimeSource {
        id: timeSource
        running: root.visible
    }

    Rectangle { anchors.fill: parent; color: ValoraTheme.surfaceDeep }
    readonly property bool videoWallpaper: ValoraWallpapers.isVideo(wallpaperSource)
    readonly property string poster: videoWallpaper ? ValoraWallpapers.generatedVideoPosterUrl(wallpaperSource) : ""
    Image {
        anchors.fill: parent
        // The password card has its own first frame, even when image decode
        // and shader compilation take longer than the entrance animation.
        readonly property bool softFocus: !ValoraMotion.conserving && !ValoraPerformance.gameModeActive
            && GraphicsInfo.api !== GraphicsInfo.Software
        layer.enabled: root.visible && status === Image.Ready && softFocus
        layer.effect: MultiEffect { blurEnabled: true; blur: stage.cinema ? 0.12 : 0.46; blurMax: 36 }
        source: root.videoWallpaper ? root.poster : ValoraPaths.fileUrl(root.wallpaperSource)
        sourceSize: Qt.size(Math.max(1, root.width), Math.max(1, root.height))
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        opacity: status === Image.Ready ? 1 : 0
        scale: (root.entered && status === Image.Ready) || !root.motionAllowed ? 1 : 1.035
        Behavior on opacity {
            enabled: root.motionAllowed && root.visible
            NumberAnimation { duration: ValoraMotion.standard; easing.type: ValoraMotion.easeEnter }
        }
        Behavior on scale {
            enabled: root.motionAllowed && root.visible
            NumberAnimation { duration: ValoraMotion.relaxed * 2; easing.type: ValoraMotion.easeStandard }
        }
    }

    // A monitor can use a video that has never been opened in the picker.
    // Decode one still from that file without an audio output or a loop.
    Loader {
        anchors.fill: parent
        active: root.videoWallpaper && !root.poster && root.visible
        sourceComponent: VideoOutput {
            id: still
            fillMode: VideoOutput.PreserveAspectCrop
            MediaPlayer {
                source: ValoraPaths.fileUrl(root.wallpaperSource)
                videoOutput: still
                activeAudioTrack: -1
                onTracksChanged: activeAudioTrack = -1
                autoPlay: true
                onPositionChanged: value => {
                    if (value > 0 && playing)
                        pause()
                }
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        gradient: ValoraLockTint { dim: stage.effectiveDim }
    }

    ValoraLockStage {
        id: stage
        outputName: root.outputName
        anchors.centerIn: parent
        now: root.now
        entered: root.entered

        // Never fade out credentials. Input and focus are usable while this
        // small translation settles or when the compositor skips a frame.
        anchors.verticalCenterOffset: root.entered || !root.motionAllowed ? 0 : 14
        Behavior on anchors.verticalCenterOffset {
            enabled: root.motionAllowed && root.visible
            NumberAnimation { duration: ValoraMotion.enter; easing.type: ValoraMotion.easeEnter }
        }

        controls: [
            ValoraSurface {
                id: passwordBox
                Layout.fillWidth: true
                Layout.preferredHeight: 52
                surfaceRadius: 14
                raised: false
                hovered: passwordInput.activeFocus
                showSheen: false
                border.color: root.context.showFailure ? ValoraTheme.critical
                    : passwordInput.activeFocus ? ValoraTheme.accentBorder : ValoraTheme.border
                transform: Translate { id: failureTranslate; x: 0 }
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 15
                    anchors.rightMargin: 7
                    spacing: 9
                    ValoraIcon {
                        text: root.context.showFailure ? "lock_reset" : "lock"
                        iconSize: 18
                        fill: root.context.showFailure ? 1 : 0
                        symbolWeight: root.context.showFailure ? 560 : 430
                        color: root.context.showFailure ? ValoraTheme.critical : ValoraTheme.textMuted
                        Behavior on color { ColorAnimation { duration: ValoraMotion.micro } }
                    }
                    TextInput {
                        id: passwordInput
                        ValoraInputPulse { field: passwordInput }
                        objectName: "lockPassword"
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.preferredHeight: 38
                        verticalAlignment: TextInput.AlignVCenter
                        Accessible.name: qsTr("Password")
                        // Keep the edit across output changes without mirroring
                        // its length on every locked display.
                        text: root.Window.active ? root.context.currentText : ""
                        color: ValoraTheme.text
                        selectionColor: ValoraTheme.accentSoft
                        selectedTextColor: ValoraTheme.text
                        echoMode: TextInput.Password
                        passwordCharacter: "●"
                        passwordMaskDelay: 0
                        inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                        font.family: ValoraTheme.interfaceFont
                        font.pixelSize: 15
                        clip: true
                        activeFocusOnTab: enabled
                        enabled: !root.context.unlockInProgress
                        onTextEdited: root.context.currentText = text
                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Escape) {
                                root.context.currentText = ""
                                event.accepted = true
                            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                root.context.tryUnlock()
                                event.accepted = true
                            }
                        }
                        Component.onCompleted: forceActiveFocus()
                        ValoraLabel {
                            anchors.fill: parent
                            anchors.leftMargin: 4
                            visible: !passwordInput.length && !passwordInput.preeditText && !root.context.unlockInProgress
                            verticalAlignment: Text.AlignVCenter
                            text: qsTr("Password")
                            color: ValoraTheme.textMuted
                        }
                    }
                    ValoraLabel {
                        visible: root.layoutName.length > 0
                        Layout.maximumWidth: 74
                        text: root.layoutName
                        font.pixelSize: 11
                        color: ValoraTheme.textMuted
                    }
                    ValoraIconButton {
                        Accessible.role: Accessible.Button
                        Accessible.name: qsTr("Unlock")
                        Accessible.onPressAction: if (enabled) root.context.tryUnlock()
                        buttonSize: 39
                        iconSize: 18
                        icon: root.context.unlockInProgress ? "hourglass_top" : "arrow_forward"
                        emphasized: enabled
                        transparentIdle: !emphasized
                        showSheen: false
                        enabled: !root.context.unlockInProgress && passwordInput.length > 0
                        onClicked: root.context.tryUnlock()
                    }
                }
            },
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                opacity: root.context.showFailure || root.context.fingerprintsConfigured || root.context.unlockInProgress ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: ValoraMotion.micro } }
                spacing: 8
                ValoraIcon {
                    text: root.context.showFailure ? "error" : root.context.fingerprintsConfigured ? "fingerprint" : "shield_lock"
                    iconSize: 16
                    fill: root.context.showFailure ? 1 : 0
                    symbolWeight: 500
                    color: root.context.showFailure ? ValoraTheme.critical
                        : root.context.fingerprintsConfigured ? ValoraTheme.accent : ValoraTheme.textMuted
                }
                ValoraLabel {
                    Layout.fillWidth: true
                    text: root.context.showFailure
                        ? qsTr("Authentication failed. Check your password and try again.")
                        : root.context.unlockInProgress
                            ? qsTr("Checking your credentials…")
                            : root.context.fingerprintsConfigured
                                ? qsTr("Fingerprint sensor is ready")
                                : ""
                    color: root.context.showFailure ? ValoraTheme.critical : ValoraTheme.textMuted
                    font.pixelSize: 11
                    wrapMode: Text.WordWrap
                    Behavior on color { ColorAnimation { duration: ValoraMotion.micro } }
                }
            }
        ]
    }

    Row {
        id: powerActions
        readonly property var current: suspendButton.hovered ? suspendButton
            : rebootButton.hovered ? rebootButton : shutdownButton.hovered ? shutdownButton : null
        visible: root.height >= 270
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 16
        spacing: 6
        ValoraLabel {
            visible: root.width > 550 && !!powerActions.current
            anchors.verticalCenter: parent.verticalCenter
            text: powerActions.current?.hint ?? ""
            color: ValoraTheme.photoInk
            font.pixelSize: 12
            style: Text.Raised
            styleColor: Qt.alpha(ValoraTheme.photoShade, 0.8)
        }
        SystemButton {
            id: suspendButton
            holdMs: 1100
            label: qsTr("Sleep")
            icon: "bedtime"
            onTriggered: ValoraSession.suspend()
        }
        SystemButton {
            id: rebootButton
            holdMs: 1375
            label: qsTr("Reboot")
            icon: "restart_alt"
            danger: true
            onTriggered: ValoraSession.reboot()
        }
        SystemButton {
            id: shutdownButton
            holdMs: 2000
            label: qsTr("Shutdown")
            icon: "power_settings_new"
            danger: true
            onTriggered: ValoraSession.poweroff()
        }
    }

    Connections {
        target: root.context

        function onShouldRefocus(): void {
            passwordInput.forceActiveFocus()
        }

        function onShowFailureChanged(): void {
            if (!root.context.showFailure)
                return
            if (root.motionAllowed)
                failureAnimation.restart()
            else
                failureTranslate.x = 0
        }
    }

    SequentialAnimation {
        id: failureAnimation
        running: false
        NumberAnimation { target: failureTranslate; property: "x"; to: -7; duration: 55 }
        NumberAnimation { target: failureTranslate; property: "x"; to: 7; duration: 70 }
        NumberAnimation { target: failureTranslate; property: "x"; to: -4; duration: 60 }
        NumberAnimation { target: failureTranslate; property: "x"; to: 4; duration: 55 }
        NumberAnimation { target: failureTranslate; property: "x"; to: 0; duration: 50 }
    }

    component SystemButton: ValoraSurface {
        id: control
        required property string icon
        required property int holdMs
        required property string label
        readonly property string hint: label + " · " + qsTr("Hold for %1 s").arg(holdMs / 1000)
        property bool danger: false
        signal triggered()

        width: 40
        height: 40
        surfaceRadius: 12
        idleColor: ValoraTheme.surfaceRaised
        showSheen: false
        interactive: true
        feedback: danger ? "confirm" : "tap"
        hovered: pointer.containsMouse || pointer.activeFocus
        pressed: pointer.pressed || pointer.charging
        hoverScale: 1
        pressedScale: 1
        activeFocusOnTab: false
        border.color: control.danger && control.hovered ? ValoraTheme.critical
            : control.hovered || control.pressed ? ValoraTheme.borderStrong : ValoraTheme.border

        ValoraIcon {
            anchors.centerIn: parent
            text: control.icon
            iconSize: 18
            fill: control.hovered || control.activeFocus ? 1 : 0
            symbolWeight: control.pressed ? 560 : control.hovered || control.activeFocus ? 520 : 430
            color: control.danger && (control.hovered || control.activeFocus)
                ? ValoraTheme.critical
                : control.hovered || control.activeFocus ? ValoraTheme.text : ValoraTheme.textMuted

            Behavior on color { ColorAnimation { duration: ValoraMotion.micro } }
        }

        ValoraHoldArea {
            id: pointer
            anchors.fill: parent
            holdMs: control.holdMs
            ink: control.danger ? ValoraTheme.critical : ValoraTheme.accent
            animateFill: ValoraMotion.transformMotionEnabled
            corner: control.surfaceRadius
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: control.hint
            onCommitted: control.triggered()
        }
    }
}
