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
    // Independent from corner radii: a seam can keep its outer corners
    // while the actual wallpaper coating blends into a neighbouring matte
    // pod. This avoids allocating a second blur texture on the bar.
    property vector4d coatingJoins: Qt.vector4d(0, 0, 0, 0)
    required property point offset
    required property size viewport
    // Transient panels share one low-resolution sample. They never start
    // a second player if a video wallpaper has no cached poster.
    property bool transientPanel: false
    // A restrained mineral texture can give a compact panel its own finish
    // without enabling refraction or changing the user's global glass style.
    property bool transientSand: false
    readonly property int sampleLimit: transientPanel ? 640 : 960
    // Theme Studio may audition a staged material and palette without
    // changing the singleton configuration or another visible surface.
    property var styleOverride: null
    property color backdropTone: ValoraTheme.backgroundElevated
    property color backdropAccent: ValoraTheme.accent
    property color backdropDeep: ValoraTheme.surfaceDeep
    readonly property var style: styleOverride ?? ValoraConfig.style
    readonly property bool liquid: style.liquidGlass === true
    readonly property bool accelerated: root.visible && GraphicsInfo.api !== GraphicsInfo.Software
        && !ValoraMotion.conserving && !ValoraPerformance.gameModeActive
    readonly property string path: ValoraWallpapers.desktopPathForOutput(outputName)
    readonly property bool video: ValoraWallpapers.isVideo(path)
    readonly property string picture: video ? ValoraWallpapers.generatedVideoPosterUrl(path) : ValoraPaths.fileUrl(path)
    readonly property bool ready: fallback || (picture.length ? image.status === Image.Ready : still.item?.ready ?? false)
    readonly property real strength: Number(style.glassBlur ?? 0.56)
    readonly property real tint: Number(style.glassTint ?? 0.44)
    readonly property real depth: liquid ? Number(style.glassDepth ?? 0.64) : 0
    readonly property real gloss: liquid ? Number(style.glassGloss ?? 0.7) : 0
    readonly property bool prism: liquid && style.glassFinish === "prism"
    readonly property bool satin: liquid && style.glassFinish === "satin"

    readonly property bool sand: (liquid && style.glassFinish === "grain")
        || (transientSand && (!liquid || style.glassFinish === "clear"))
    readonly property bool filtered: accelerated && strength > 0 && !fallback
    readonly property bool fallback: !accelerated || lens.status === ShaderEffect.Error
    // Software and failed shader paths must never paint a rectangular
    // wallpaper over rounded/shaped corners. Use a cheap, palette-tinted
    // matte surface with the exact same corner contract instead.
    Rectangle {
        anchors.fill: parent
        visible: root.fallback
        topLeftRadius: root.paneCorners.x
        topRightRadius: root.paneCorners.y
        bottomRightRadius: root.paneCorners.z
        bottomLeftRadius: root.paneCorners.w
        color: root.backdropTone
        gradient: Gradient {
            GradientStop {
                position: 0
                color: Qt.tint(root.backdropTone,
                    Qt.alpha(root.backdropAccent, root.satin ? 0.07 : root.sand ? 0.04 : 0.10))
            }
            GradientStop { position: 0.65; color: root.backdropTone }
            GradientStop {
                position: 1
                color: Qt.tint(root.backdropTone,
                    Qt.alpha(root.backdropDeep, root.satin ? 0.14 : 0.22))
            }
        }
    }

    // A single, bounded texture of the current desktop, never a screen capture.
    // Moving the window changes sample coordinates, not the blur input.
    Item {
        id: wallpaper
        visible: false
        width: Math.min(root.sampleLimit, root.viewport.width)
        height: Math.max(1, Math.round(width * root.viewport.height / Math.max(1, root.viewport.width)))
        layer.enabled: !root.fallback
        layer.smooth: true
        Image {
            id: image
            anchors.fill: parent
            source: root.visible && !root.fallback ? root.picture : ""
            sourceSize.width: Math.max(1, Math.min(root.transientPanel ? root.sampleLimit : 1280, Math.ceil(root.viewport.width)))
            smooth: true
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
        Loader {
            id: still
            anchors.fill: parent
            active: root.visible && !root.fallback && root.video && !root.picture && !root.transientPanel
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
        readonly property vector4d joins: Qt.vector4d(Math.max(root.paneJoins.x, root.coatingJoins.x),
            Math.max(root.paneJoins.y, root.coatingJoins.y), Math.max(root.paneJoins.z, root.coatingJoins.z),
            Math.max(root.paneJoins.w, root.coatingJoins.w))
        readonly property vector4d coatingEdges: root.coatingJoins
        readonly property real depth: root.depth * (root.satin ? 0.45 : root.sand ? 0.3 : 1)
        readonly property real gloss: root.gloss * (root.sand ? 0.48 : root.satin ? 0.6 : 1)
        readonly property real grain: (root.sand ? 1 : root.satin ? 0.32 : 0) * Number(root.style.glassGrain ?? 0.28)
        readonly property real silk: root.satin ? 1 : 0
        readonly property real dispersion: root.prism ? 1 : 0
        readonly property real saturation: root.satin ? 0.65 : root.liquid ? 1.25 : 1
        readonly property real density: (1 - root.tint) * (root.transientPanel ? 0.26 : 1)
        readonly property color tone: root.backdropTone
        fragmentShader: Qt.resolvedUrl("shaders/liquid.frag.qsb")
    }
}
