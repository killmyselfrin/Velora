pragma ComponentBehavior: Bound

import QtQuick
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
    // Let the page and the desktop travel together. Even a warm page used
    // to wait through half a second of desktop motion and a second fade.
    readonly property int travel: Math.max(1, Math.round(ValoraMotion.relaxed * 1.65))
    property var requestedOutput: null
    property bool waiting: false
    property bool started: false
    property bool revealed: false
    property real animatedDistance: started && opened ? 1 : 0
    property real animatedReveal: opened && revealed ? 1 : 0
    readonly property real distance: motion ? animatedDistance : (started && opened ? 1 : 0)
    readonly property real reveal: motion ? animatedReveal : (opened && revealed ? 1 : 0)
    readonly property bool cacheWallpaper: opened && visible && accelerated && distance === 1 && !requestedOutput
    // Incubate the page while the desktop moves. At full depth, finish any
    // remaining items on this turn. Slow renderers can otherwise starve an
    // asynchronous Loader indefinitely while the opening mark animates.
    // The parent starts loading just before the layer becomes visible.
    // Completing a Loader can reveal the page synchronously. Its loading
    // policy must depend only on travel, never on the result of that load.
    readonly property bool deferLoading: motion && distance < 0.88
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
        if (root.opened && root.started && root.contentReady && (!root.motion || root.distance >= 0.38))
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

    Behavior on animatedDistance {
        enabled: root.motion
        NumberAnimation {
            duration: root.opened ? root.travel : ValoraMotion.panelExitDuration
            easing.type: root.opened ? Easing.InOutCubic : ValoraMotion.easeExit
        }
    }
    Behavior on animatedReveal {
        enabled: root.motion && ValoraMotion.panelMotionEnabled
        NumberAnimation {
            duration: root.opened ? Math.round(ValoraMotion.panelEnterDuration * 1.85) : ValoraMotion.panelExitDuration
            easing.type: root.opened ? Easing.InOutQuad : ValoraMotion.easeExit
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
        // Make room at the edges, then settle behind the two panels.
        scale: root.motion ? 1 - 0.108 * root.distance + 0.053 * root.reveal : 1

        ShaderEffect {
            id: backdrop
            anchors.fill: parent
            visible: root.accelerated
            // Once the desktop frame has been released, this is only the
            // softened wallpaper. Reuse it while controls and cursors move.
            layer.enabled: root.cacheWallpaper
            layer.textureSize: texture.textureSize
            layer.smooth: true
            readonly property variant source: texture
            readonly property vector2d paneSize: Qt.vector2d(Math.max(1, width), Math.max(1, height))
            readonly property real curve: ValoraTheme.radiusHero * 1.4
            readonly property real retreat: root.distance
            fragmentShader: Qt.resolvedUrl("shaders/settings-depth.frag.qsb")
            opacity: 1 - 0.46 * root.distance + 0.20 * root.reveal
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
}
