pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtMultimedia
import qs.modules.valora.config
import qs.modules.valora.services

Item {
    id: root

    required property string outputName
    required property real paneRadius
    // TL, TR, BR, BL and top, right, bottom, left. The base radius remains
    // useful for isolated cards and backwards-compatible consumers.
    property vector4d paneCorners: Qt.vector4d(paneRadius, paneRadius, paneRadius, paneRadius)
    property vector4d paneJoins: Qt.vector4d(0, 0, 0, 0)
    required property point offset
    required property size viewport
    // Transient panels share one low-resolution sample. They never start
    // a second player if a video wallpaper has no cached poster.
    property bool transientPanel: false
    readonly property int sampleLimit: transientPanel ? 640 : 960
    readonly property var style: ValoraConfig.style
    readonly property bool liquid: style.liquidGlass === true
    readonly property bool accelerated: root.visible && GraphicsInfo.api !== GraphicsInfo.Software
        && !ValoraMotion.conserving && !ValoraPerformance.gameModeActive
    readonly property string path: ValoraConfig.wallpaperPathForScreen(outputName) || ValoraPaths.defaultWallpaperPath
    readonly property bool video: ValoraWallpapers.isVideo(path)
    readonly property string picture: video ? ValoraWallpapers.generatedVideoPosterUrl(path) : ValoraPaths.fileUrl(path)
    readonly property bool ready: picture.length ? image.status === Image.Ready : still.item?.ready ?? false
    readonly property real strength: Number(style.glassBlur ?? 0.56)
    readonly property real tint: Number(style.glassTint ?? 0.44)
    readonly property real depth: liquid ? Number(style.glassDepth ?? 0.64) : 0
    readonly property real gloss: liquid ? Number(style.glassGloss ?? 0.7) : 0
    readonly property bool prism: liquid && style.glassFinish === "prism"
    readonly property bool satin: liquid && style.glassFinish === "satin"

    readonly property bool sand: liquid && style.glassFinish === "grain"
    readonly property bool filtered: accelerated && strength > 0 && !fallback
    readonly property bool fallback: !accelerated || lens.status === ShaderEffect.Error
    clip: fallback

    // A single, bounded texture of the current desktop, never a screen capture.
    // Moving the window changes sample coordinates, not the blur input.
    Item {
        id: wallpaper
        visible: root.fallback
        x: root.fallback ? -root.offset.x : 0
        y: root.fallback ? -root.offset.y : 0
        opacity: root.fallback ? 1 - root.tint : 1
        width: root.fallback ? root.viewport.width : Math.min(root.sampleLimit, root.viewport.width)
        height: Math.max(1, Math.round(width * root.viewport.height / Math.max(1, root.viewport.width)))
        layer.enabled: !root.fallback
        layer.smooth: true
        Image {
            id: image
            anchors.fill: parent
            source: root.visible ? root.picture : ""
            // Software rendering softens the wallpaper by upscaling a thumbnail.
            sourceSize.width: root.fallback ? Math.round(1280 / (1 + root.strength * 64))
                : Math.max(1, Math.min(root.transientPanel ? root.sampleLimit : 1280, Math.ceil(root.viewport.width)))
            smooth: true
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
        Loader {
            id: still
            anchors.fill: parent
            active: root.visible && root.video && !root.picture && !root.transientPanel
            sourceComponent: VideoOutput {
                id: frame
                property bool ready: false
                fillMode: VideoOutput.PreserveAspectCrop
                MediaPlayer {
                    source: ValoraPaths.fileUrl(root.path)
                    videoOutput: frame
                    activeAudioTrack: -1
                    onTracksChanged: activeAudioTrack = -1
                    autoPlay: true
                    onSourceChanged: frame.ready = false
                    onPositionChanged: value => {
                        if (value > 0 && playing) {
                            pause()
                            frame.ready = true
                        }
                    }
                }
            }
        }
    }

    MultiEffect {
        id: frost
        visible: false
        width: wallpaper.width
        height: wallpaper.height
        source: root.filtered ? wallpaper : null
        autoPaddingEnabled: false
        blurEnabled: root.filtered
        blurMax: 48
        blur: root.strength * (root.satin || !root.liquid ? 1 : root.sand ? 0.68 : 0.46)
        layer.enabled: root.filtered
        layer.smooth: true
    }

    HoverHandler { id: pointer; enabled: root.liquid && root.ready && !root.fallback && root.gloss > 0 && ValoraMotion.panelTransformEnabled }

    ShaderEffect {
        id: lens
        anchors.fill: parent
        visible: !root.fallback && root.ready
        readonly property variant source: root.filtered ? frost : wallpaper
        readonly property vector2d paneSize: Qt.vector2d(width, height)
        readonly property vector2d screenSize: Qt.vector2d(Math.max(1, root.viewport.width), Math.max(1, root.viewport.height))
        readonly property vector2d origin: Qt.vector2d(root.offset.x, root.offset.y)
        readonly property vector2d light: pointer.hovered
            ? Qt.vector2d(pointer.point.position.x, pointer.point.position.y) : Qt.vector2d(width * 0.15, -height * 0.3)
        readonly property vector4d corners: root.paneCorners
        readonly property vector4d joins: root.paneJoins
        readonly property real depth: root.depth * (root.satin ? 0.45 : root.sand ? 0.3 : 1)
        readonly property real gloss: root.gloss * (root.sand ? 0.48 : root.satin ? 0.6 : 1)
        readonly property real grain: (root.sand ? 1 : root.satin ? 0.32 : 0) * Number(root.style.glassGrain ?? 0.28)
        readonly property real silk: root.satin ? 1 : 0
        readonly property real dispersion: root.prism ? 1 : 0
        readonly property real saturation: root.satin ? 0.65 : root.liquid ? 1.25 : 1
        readonly property real density: (1 - root.tint) * (root.transientPanel ? 0.26 : 1)
        readonly property color tone: ValoraTheme.backgroundElevated
        fragmentShader: Qt.resolvedUrl("shaders/liquid.frag.qsb")
    }
}
