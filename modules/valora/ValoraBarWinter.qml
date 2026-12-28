pragma ComponentBehavior: Bound

import QtQuick
import qs.modules.valora.config
import qs.modules.valora.services
import "ValoraSnow.js" as Snow

// A decoration inside the existing bar surface. Never enlarge the input
// mask or exclusive zone. Spans are the real visible pods, in local pixels.
Item {
    id: root
    property bool vertical: false
    property bool rightEdge: false
    property bool snow: ValoraConfig.barSnow
    property bool lights: ValoraConfig.barLights
    property var spans: [[2, length - 2]]
    readonly property real length: vertical ? height : width
    readonly property real depth: vertical ? width : height
    readonly property bool animated: visible && (lights || snow) && ValoraMotion.transformMotionEnabled
        && !ValoraPerformance.gameModeActive
    readonly property color frost: ValoraTheme.winterFrost
    readonly property var bulbs: [ValoraTheme.winterGold, ValoraTheme.winterFrost,
        ValoraTheme.accent, ValoraTheme.winterGold, ValoraTheme.accentBlue]
    property var field: length > 0 && depth > 0 ? Snow.field(length, depth) : null
    property double lastFrame: 0

    readonly property bool active: visible && (lights || snow) && width > 0 && height > 0
    readonly property bool usePainter: active && animated && !painterFailed && ValoraConfig.barCanvasPainter
        && GraphicsInfo.api !== GraphicsInfo.Software && ValoraTools.has("QtCanvas2D")
    readonly property bool accelerated: usePainter && acceleratedCanvas.item?.rendered === true
    property bool painterFailed: false

    function requestPaint(): void {
        if (!active) return
        if (acceleratedCanvas.item) acceleratedCanvas.item.requestPaint()
        if (standardCanvas.item) standardCanvas.item.requestPaint()
    }

    Loader {
        id: acceleratedCanvas
        anchors.fill: parent
        active: root.usePainter
        source: active ? Qt.resolvedUrl("optional/ValoraCanvas2D.qml") : ""
        onLoaded: {
            item.draw = root.draw
            item.requestPaint()
        }
        onStatusChanged: if (status === Loader.Error) root.painterFailed = true
        Connections {
            target: acceleratedCanvas.item
            ignoreUnknownSignals: true
            function onFailedChanged() {
                if (acceleratedCanvas.item?.failed) Qt.callLater(() => root.painterFailed = true)
            }
        }
    }

    Loader {
        id: standardCanvas
        anchors.fill: parent
        active: root.active && !root.accelerated
        sourceComponent: Canvas {
            onPaint: root.draw(getContext("2d"))
        }
    }

    onFieldChanged: requestPaint()
    onBulbsChanged: requestPaint()
    onSnowChanged: requestPaint()
    onLightsChanged: requestPaint()
    onSpansChanged: requestPaint()
    onRightEdgeChanged: requestPaint()
    onAnimatedChanged: {
        lastFrame = 0
        if (!animated && field) field.spray.length = 0
        requestPaint()
    }

    HoverHandler {
        enabled: root.snow
        blocking: false
        onHoveredChanged: if (!hovered && root.field) root.field.cursor = -1
        onPointChanged: {
            if (!root.field || !hovered) return
            Snow.sweep(root.field, root.vertical ? point.position.y : point.position.x, root.animated)
            root.requestPaint()
        }
    }

    Timer {
        interval: root.snow ? 40 : 100
        running: root.active && root.animated && !!root.field
        repeat: true
        onTriggered: {
            const now = Date.now()
            const elapsed = root.lastFrame ? (now - root.lastFrame) / 1000 : 0
            root.lastFrame = now
            if (root.snow) Snow.advance(root.field, elapsed, root.vertical)
            else root.field.time += elapsed
            root.requestPaint()
        }
    }

    function garland(ctx, start, end): void {
        const count = Math.max(1, Math.round((end - start) / 49))
        const step = (end - start) / count
        ctx.globalAlpha = 0.28
        ctx.lineWidth = 0.9
        ctx.strokeStyle = root.frost
        ctx.beginPath()
        ctx.moveTo(start, 0)
        for (let n = 0; n < count; ++n)
            ctx.quadraticCurveTo(start + (n + 0.5) * step, 6, start + (n + 1) * step, 0)
        ctx.stroke()
        for (let n = 0; n < count; ++n) {
            const x = start + step * (n + 0.5)
            const color = root.bulbs[n % root.bulbs.length]
            const k = 0.76 + Math.sin(n * 1.65 + field.time * 2.45) * 0.23
            const r = 6 + 4 * k
            const glow = ctx.createRadialGradient(x, 4, 0, x, 4, r)
            glow.addColorStop(0, Qt.alpha(color, 0.87))
            glow.addColorStop(0.35, Qt.alpha(color, 0.26))
            glow.addColorStop(1, Qt.alpha(color, 0))
            ctx.globalAlpha = k
            ctx.fillStyle = glow
            ctx.fillRect(x - r, 0, 2 * r, 4 + r)
            ctx.fillStyle = color
            ctx.globalAlpha = 1
            ctx.beginPath()
            ctx.arc(x, 4, 1.25 + 0.6 * k, 0, Math.PI * 2)
            ctx.fill()
        }
    }

    function bank(ctx, start, end): void {
        ctx.globalAlpha = 0.86
        ctx.fillStyle = root.frost
        ctx.beginPath()
        ctx.moveTo(start, depth)
        for (let i = Math.ceil(start / field.step); i * field.step <= end && i < field.drift.length; ++i) {
            const x = i * field.step
            const y = depth - Math.min(field.drift[i], (x - start) / 3, (end - x) / 3)
            ctx.quadraticCurveTo(x, y, Math.min(end, x + field.step / 2), y)
        }
        ctx.lineTo(end, depth)
        ctx.closePath()
        ctx.fill()
    }

    function draw(ctx): void {
        ctx.reset()
        ctx.clearRect(0, 0, width, height)
        if (!field) return
        if (vertical) {
            ctx.translate(rightEdge ? 0 : width, 0)
            ctx.rotate(Math.PI / 2)
            if (rightEdge) ctx.scale(1, -1)
        }
        for (const span of spans) {
            const start = Math.max(0, span[0])
            const end = Math.min(length, span[1])
            if (end - start < 12) continue
            if (lights) garland(ctx, start, end)
            if (snow) bank(ctx, start, end)
        }
        if (!snow) return
        ctx.fillStyle = frost
        ctx.beginPath()
        ctx.globalAlpha = 0.72
        for (const flake of field.flakes) {
            ctx.moveTo(flake.x + flake.radius, flake.y)
            ctx.arc(flake.x, flake.y, flake.radius, 0, Math.PI * 2)
        }
        ctx.fill()
        for (const particle of field.spray) {
            ctx.globalAlpha = Math.min(1, particle.life * 4)
            ctx.fillRect(particle.x, particle.y, 1.5, 1.5)
        }
    }
}
