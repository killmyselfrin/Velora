pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import Quickshell.Wayland
import qs.modules.valora.config
import qs.modules.valora.services

// The opening uses at most one still of the original output. Crossfade to the
// user's wallpaper as the desktop moves back, then release the compositor frame.
Item {
    id: root

    required property var output
    required property bool opened
    required property bool contentReady
    readonly property string mode: ValoraConfig.style.settingsTransition ?? "desktop"
    readonly property bool accelerated: mode !== "off" && GraphicsInfo.api !== GraphicsInfo.Software
        && !ValoraMotion.conserving && !ValoraPerformance.gameModeActive
        && backdrop.status !== ShaderEffect.Error
    readonly property bool motion: ValoraMotion.panelTransformEnabled && accelerated
    readonly property bool canSample: motion && mode === "desktop" && ValoraConfig.ready
        && opened && !!output && !ValoraState.screenLocked
        && !ValoraContext.recording && !ValoraState.authenticating
    readonly property int travel: Math.max(1, Math.round(ValoraMotion.relaxed * 2.8))
    property var requestedOutput: null
    property bool waiting: false
    property bool started: false
    property bool revealed: false
    property real distance: started && opened ? 1 : 0
    property real reveal: opened && revealed ? 1 : 0
    readonly property bool showingLoader: opened && started && reveal < 0.6
    readonly property string path: ValoraConfig.wallpaperPathForScreen(output?.name ?? "") || ValoraPaths.defaultWallpaperPath
    readonly property string picture: ValoraWallpapers.isVideo(path)
        ? ValoraWallpapers.generatedVideoPosterUrl(path) : ValoraPaths.fileUrl(path)

    function present(): void {
        if (!root.opened || root.started || root.waiting) return
        if (!root.canSample || root.distance > 0) {
            root.begin(false)
            return
        }
        root.waiting = true
        frameDeadline.restart()
        root.requestedOutput = root.output
    }

    function begin(captured: bool): void {
        frameDeadline.stop()
        root.waiting = false
        if (!captured) root.requestedOutput = null
        root.started = root.opened
        root.tryReveal()
    }

    function tryReveal(): void {
        if (root.opened && root.started && root.contentReady && (!root.motion || root.distance >= 0.52))
            root.revealed = true
    }

    function releaseFrame(): void {
        if (root.waiting) root.begin(false)
        root.requestedOutput = null
    }

    Component.onCompleted: Qt.callLater(root.present)
    onOpenedChanged: {
        if (root.opened) {
            Qt.callLater(root.present)
        } else {
            root.revealed = false
            root.started = false
            root.releaseFrame()
        }
    }
    onCanSampleChanged: if (!root.canSample) root.releaseFrame()
    onOutputChanged: if (root.requestedOutput !== root.output) root.releaseFrame()
    onContentReadyChanged: root.tryReveal()
    onMotionChanged: root.tryReveal()
    onDistanceChanged: {
        if (root.distance >= 0.96) root.releaseFrame()
        root.tryReveal()
    }

    // Some compositors deny screencopy. The first page must still appear.
    Timer {
        id: frameDeadline
        interval: 85
        onTriggered: root.begin(false)
    }

    Behavior on distance {
        enabled: root.motion
        NumberAnimation {
            duration: root.opened ? root.travel : ValoraMotion.panelExitDuration
            easing.type: root.opened ? Easing.InOutCubic : ValoraMotion.easeExit
        }
    }
    Behavior on reveal {
        enabled: root.motion && ValoraMotion.panelMotionEnabled
        NumberAnimation {
            duration: root.opened ? Math.round(ValoraMotion.panelEnterDuration * 1.75) : ValoraMotion.panelExitDuration
            easing.type: root.opened ? ValoraMotion.easeEmphasized : ValoraMotion.easeExit
        }
    }

    Rectangle {
        anchors.fill: parent
        visible: root.mode !== "off"
        opacity: Math.min(1, root.distance * 2.4)
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.tint(ValoraTheme.background, Qt.alpha(ValoraTheme.accent, 0.11)) }
            GradientStop { position: 1; color: ValoraTheme.background }
        }
    }

    Item {
        id: frame
        visible: root.accelerated
        width: Math.max(1, root.width)
        height: Math.max(1, root.height)
        Image {
            anchors.fill: parent
            source: root.accelerated ? root.picture : ""
            sourceSize.width: 1000
            asynchronous: true
            fillMode: Image.PreserveAspectCrop
            smooth: true
        }
        Loader {
            id: oneFrame
            anchors.fill: parent
            active: root.canSample && !!root.requestedOutput && root.output === root.requestedOutput
            opacity: Math.max(0, Math.min(1, (0.95 - root.distance) * 2.65))
            sourceComponent: ScreencopyView {
                captureSource: root.requestedOutput
                live: false
                paintCursor: false
                onHasContentChanged: if (hasContent && root.waiting) root.begin(true)
            }
        }
    }

    ShaderEffectSource {
        id: texture
        sourceItem: root.accelerated ? frame : null
        mipmap: true
        hideSource: true
        visible: false
        readonly property real resolution: Math.min(1, 1200 / Math.max(1, root.width, root.height))
        textureSize: Qt.size(Math.max(1, Math.round(frame.width * resolution)), Math.max(1, Math.round(frame.height * resolution)))
        smooth: true
    }

    Item {
        anchors.fill: parent
        opacity: Math.min(1, root.distance * 8)
        scale: root.motion ? 1 - 0.055 * root.distance : 1

        ShaderEffect {
            id: backdrop
            anchors.fill: parent
            visible: root.accelerated
            readonly property variant source: texture
            readonly property vector2d paneSize: Qt.vector2d(Math.max(1, width), Math.max(1, height))
            readonly property real curve: ValoraTheme.radiusHero * 1.4
            readonly property real retreat: root.distance
            fragmentShader: Qt.resolvedUrl("shaders/settings-depth.frag.qsb")
            opacity: 1 - 0.26 * root.distance
        }
        Image {
            anchors.fill: parent
            visible: !root.accelerated && root.mode !== "off"
            source: visible ? root.picture : ""
            sourceSize.width: 48
            smooth: true
            fillMode: Image.PreserveAspectCrop
            opacity: 0.65
        }
    }

    // An indeterminate orbit follows the actual loader. A slow page holds
    // this mark, while a warm page flows straight into the reveal.
    Loader {
        anchors.centerIn: parent
        active: root.showingLoader
        opacity: Math.min(1, root.distance * 12) * Math.max(0, 1 - root.reveal / 0.6)
        scale: root.motion ? 0.9 + 0.1 * Math.min(1, root.distance * 4) + 0.09 * root.reveal : 1
        sourceComponent: Item {
            implicitWidth: statusPill.width
            implicitHeight: 160
            Accessible.role: Accessible.ProgressBar
            Accessible.name: statusText.text
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 110
                height: width
                radius: width / 2
                color: Qt.alpha(ValoraTheme.surfaceDeep, 0.93)
                border.color: ValoraTheme.borderStrong

                Shape {
                    anchors.fill: parent
                    visible: root.motion
                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: ValoraTheme.accent
                        strokeWidth: 2.5
                        capStyle: ShapePath.RoundCap
                        PathAngleArc { centerX: 55; centerY: 55; radiusX: 54; radiusY: 54; startAngle: 198; sweepAngle: 108 }
                    }
                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: ValoraTheme.accentBlue
                        strokeWidth: 2.5
                        capStyle: ShapePath.RoundCap
                        PathAngleArc { centerX: 55; centerY: 55; radiusX: 54; radiusY: 54; startAngle: 48; sweepAngle: 48 }
                    }
                    RotationAnimation on rotation {
                        running: root.motion && root.showingLoader
                        from: 0; to: 360
                        duration: 1080
                        loops: Animation.Infinite
                    }
                }
                ValoraDesktopVelaWidget {
                    anchors.centerIn: parent
                    width: 76
                    height: 68
                    flutter: root.motion && root.showingLoader
                    enabled: false
                }
            }
            Rectangle {
                id: statusPill
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                width: statusText.implicitWidth + 34
                height: 34
                radius: height / 2
                color: Qt.alpha(ValoraTheme.surfaceDeep, 0.93)
                border.color: ValoraTheme.borderStrong
                Text {
                    id: statusText
                    anchors.centerIn: parent
                    text: qsTr("Opening settings…")
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    color: ValoraTheme.text
                }
            }
        }
    }
}
