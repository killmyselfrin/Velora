import QtQuick
import QtQuick.Shapes

import qs.modules.valora.services

Rectangle {
    id: root

    property bool raised: false
    property bool active: false
    property bool hovered: false
    property bool pressed: false
    property bool interactive: false
    property bool transparentIdle: false
    property int surfaceRadius: ValoraTheme.radius
    property bool showSheen: true
    property bool showInnerRim: raised && !interactive
    // Each edge can meet a neighbouring surface independently. Keep the
    // contour and its coating on the same path even at partial attachment.
    property real joinTop: 0
    property real joinBottom: 0
    property real joinLeft: 0
    property real joinRight: 0
    readonly property real topJoin: Math.max(0, Math.min(1, joinTop))
    readonly property real rightJoin: Math.max(0, Math.min(1, joinRight))
    readonly property real bottomJoin: Math.max(0, Math.min(1, joinBottom))
    readonly property real leftJoin: Math.max(0, Math.min(1, joinLeft))
    readonly property real contourRadius: Math.max(0, Math.min(radius, width / 2, height / 2))
    readonly property vector4d cornerRadii: Qt.vector4d(topLeftRadius, topRightRadius, bottomRightRadius, bottomLeftRadius)
    readonly property vector4d joinedEdges: Qt.vector4d(topJoin, rightJoin, bottomJoin, leftJoin)
    topLeftRadius: contourRadius * (1 - Math.max(topJoin, leftJoin))
    topRightRadius: contourRadius * (1 - Math.max(topJoin, rightJoin))
    bottomLeftRadius: contourRadius * (1 - Math.max(bottomJoin, leftJoin))
    bottomRightRadius: contourRadius * (1 - Math.max(bottomJoin, rightJoin))
    // Éther Surface Engine: a connection removes only the wetted part
    // of a rim. The remaining straight segments and all unrelated corners
    // keep their normal outline. Direction and span are logical pixels.
    property string connectionEdge: ""
    property real connectionCenter: -1
    property real connectionSpan: 0
    property real connectionAmount: 0
    property bool connectionMarker: false
    readonly property bool connectionHorizontal: connectionEdge === "top" || connectionEdge === "bottom"
    readonly property bool connectionDefined: connectionHorizontal || connectionEdge === "left" || connectionEdge === "right"
    readonly property real connectionExtent: connectionHorizontal ? width : height
    readonly property real connectionWeight: Math.max(0, Math.min(1, connectionAmount))
    readonly property real connectionHalfSpan: Math.min(connectionExtent,
        Math.max(0, connectionSpan)) * connectionWeight / 2
    readonly property real connectionLeadingRadius: connectionEdge === "top" || connectionEdge === "left"
        ? topLeftRadius : connectionEdge === "right" ? topRightRadius : bottomLeftRadius
    readonly property real connectionTrailingRadius: connectionEdge === "bottom" || connectionEdge === "right"
        ? bottomRightRadius : connectionEdge === "top" ? topRightRadius : bottomLeftRadius
    readonly property real connectionMidpoint: {
        const requested = connectionCenter < 0 ? connectionExtent / 2 : connectionCenter
        if (!connectionMarker) return Math.max(0, Math.min(connectionExtent, requested))
        // Pin a locator to the straight part of even a tiny rounded edge.
        const low = Math.min(connectionExtent / 2, connectionLeadingRadius + connectionHalfSpan)
        const high = Math.max(low, connectionExtent - connectionTrailingRadius - connectionHalfSpan)
        return Math.max(low, Math.min(high, requested))
    }
    readonly property real connectionStart: Math.min(connectionExtent, Math.max(connectionLeadingRadius, connectionMidpoint - connectionHalfSpan))
    readonly property real connectionEnd: Math.max(connectionStart, Math.min(connectionExtent - connectionTrailingRadius, connectionMidpoint + connectionHalfSpan))
    readonly property bool connectionActive: connectionDefined && connectionEnd - connectionStart > 0.1
    // Preserve the usual border-state color on the detached part of a rim.
    readonly property int outlineWidth: transparentIdle && !active && !hovered && !pressed ? 0 : 1

    function opticalRadii(inset: real): vector4d {
        return Qt.vector4d(Math.max(0, topLeftRadius - inset), Math.max(0, topRightRadius - inset),
                           Math.max(0, bottomRightRadius - inset), Math.max(0, bottomLeftRadius - inset))
    }

    // One closed rounded outline with an open interval on the attached
    // straight edge. Paths use a half-pixel inset for crisp one-pixel rims;
    // a tiny/collapsed surface never emits negative or reversed segments.
    function connectionOutline(): string {
        const inset = 0.5
        const l = Math.min(inset, width / 2), r = Math.max(l, width - inset)
        const t = Math.min(inset, height / 2), b = Math.max(t, height - inset)
        const cap = Math.max(0, Math.min(r - l, b - t) / 2)
        const tl = Math.min(cap, Math.max(0, topLeftRadius - inset))
        const tr = Math.min(cap, Math.max(0, topRightRadius - inset))
        const br = Math.min(cap, Math.max(0, bottomRightRadius - inset))
        const bl = Math.min(cap, Math.max(0, bottomLeftRadius - inset))
        const parts = []
        function move(x, y) { parts.push("M " + x + " " + y) }
        function line(x, y) { parts.push("L " + x + " " + y) }
        function curve(x1, y1, x, y) { parts.push("Q " + x1 + " " + y1 + " " + x + " " + y) }
        function edge(name, horizontal, fixed, start, end) {
            const point = value => horizontal ? [value, fixed] : [fixed, value]
            const low = Math.min(start, end), high = Math.max(start, end)
            const a = Math.max(low, connectionStart), z = Math.min(high, connectionEnd)
            if (connectionEdge !== name || z <= a) {
                line(...point(end))
                return
            }
            const entry = start <= end ? a : z
            const exit = start <= end ? z : a
            if (Math.abs(entry - start) > 0.001) line(...point(entry))
            move(...point(exit))
            if (Math.abs(end - exit) > 0.001) line(...point(end))
        }
        move(l + tl, t)
        edge("top", true, t, l + tl, r - tr)
        curve(r, t, r, t + tr)
        edge("right", false, r, t + tr, b - br)
        curve(r, b, r - br, b)
        edge("bottom", true, b, r - br, l + bl)
        curve(l, b, l, b - bl)
        edge("left", false, l, b - bl, t + tl)
        curve(l, t, l + tl, t)
        return parts.join(" ")
    }

    property bool transformMotion: true
    property real hoverScale: 1
    property real pressedScale: 1
    property string feedback: "tap"

    // Shared material-state contract. Consumers can tune a surface without
    // replacing its state machine with one-off Rectangle bindings.
    property color idleColor: root.raised
        ? ValoraTheme.surfaceRaised
        : root.transparentIdle
            ? "transparent"
            : ValoraTheme.surface
    property color hoverColor: ValoraTheme.surfaceHover
    property color pressedColor: ValoraTheme.surfacePressed
    property color activeColor: ValoraTheme.accentSoft
    property color idleBorderColor: root.raised ? ValoraTheme.borderStrong : ValoraTheme.border
    property color hoverBorderColor: ValoraTheme.borderStrong
    property color pressedBorderColor: ValoraTheme.borderStrong
    property color activeBorderColor: ValoraTheme.accentBorder

    // A restrained state rail is the canonical compact emphasis marker used
    // by Settings rows, command tiles and other dense Valora surfaces.
    property bool showStateRail: false
    property color stateRailColor: ValoraTheme.accent
    property real stateRailOpacity: 0.76
    property int stateRailWidth: 3
    property int stateRailLength: Math.min(26, Math.max(0, Math.round(root.height - 16)))
    property int stateRailInset: 2
    property int stateRailRadius: 2

    readonly property bool transformMotionAllowed: root.transformMotion
        && ValoraMotion.transformMotionEnabled
        && !ValoraPerformance.gameModeActive

    // Interpolate local hover/press feedback, but switch opposite light
    // and dark roles together. Two independent fades through grey can
    // temporarily erase the glyph against its background.
    function canBlend(from, to): bool {
        return root.transformMotionAllowed && !!to
            && (from.a < 0.05 || to.a < 0.05
                || Math.abs(from.hslLightness - to.hslLightness) < 0.30)
    }

    radius: surfaceRadius
    scale: interactive && transformMotionAllowed
        ? (pressed ? pressedScale : hovered ? hoverScale : 1)
        : 1
    property real materialOpacity: 1
    readonly property color stateFill: pressed
        ? root.pressedColor
        : active
            ? root.activeColor
            : hovered
                ? root.hoverColor
                : root.idleColor
    // Controls floating directly over a wallpaper need a predictable base
    // under their hover, selected and pressed colors. No extra scene node.
    property bool solidBase: false
    readonly property color coating: solidBase
        ? Qt.tint(Qt.alpha(ValoraTheme.backgroundElevated, 1), stateFill) : stateFill
    color: materialOpacity === 1 ? coating
        : Qt.alpha(coating, coating.a * Math.max(0, Math.min(1, materialOpacity)))
    border.width: connectionActive ? 0 : outlineWidth
    border.color: active
        ? root.activeBorderColor
        : pressed
            ? root.pressedBorderColor
            : hovered
                ? root.hoverBorderColor
                : root.idleBorderColor

    onPressedChanged: {
        if (root.interactive && root.pressed && root.feedback.length > 0)
            ValoraUiFeedback.play(root.feedback)
    }

    // Soft glass rim: one inexpensive 1px layer shared by all cards. Raised
    // surfaces reflect more light without animated blurs or frame shaders.
    Rectangle {
        visible: !root.connectionActive && !ValoraTheme.mattePreset && root.showInnerRim && (!root.transparentIdle || root.active || root.hovered || root.pressed)
        z: 98
        anchors.fill: parent
        anchors.margins: 1
        topLeftRadius: Math.max(0, root.topLeftRadius - 1)
        topRightRadius: Math.max(0, root.topRightRadius - 1)
        bottomLeftRadius: Math.max(0, root.bottomLeftRadius - 1)
        bottomRightRadius: Math.max(0, root.bottomRightRadius - 1)
        color: "transparent"
        border.width: 1
        border.color: root.active
            ? Qt.rgba(root.activeBorderColor.r, root.activeBorderColor.g, root.activeBorderColor.b, 0.16)
            : Qt.rgba(ValoraTheme.highlight.r, ValoraTheme.highlight.g, ValoraTheme.highlight.b,
                root.hovered ? 0.14 : root.raised ? 0.095 : 0.055)
        opacity: root.pressed ? 0.55 : 1

        Behavior on border.color {
            enabled: root.transformMotionAllowed
            ColorAnimation { duration: ValoraMotion.micro }
        }
        Behavior on opacity {
            enabled: root.transformMotionAllowed
            NumberAnimation { duration: ValoraMotion.micro; easing.type: ValoraMotion.easeStandard }
        }
    }

    Rectangle {
        visible: root.showStateRail && root.stateRailLength > 0
        z: 99
        anchors {
            left: parent.left
            leftMargin: root.stateRailInset
            verticalCenter: parent.verticalCenter
        }
        width: root.stateRailWidth
        height: root.stateRailLength
        radius: Math.min(root.stateRailRadius, width / 2)
        color: root.stateRailColor
        opacity: root.stateRailOpacity

        Behavior on color {
            enabled: root.transformMotionAllowed
            ColorAnimation { duration: ValoraMotion.micro }
        }
        Behavior on opacity {
            enabled: root.transformMotionAllowed
            NumberAnimation { duration: ValoraMotion.micro; easing.type: ValoraMotion.easeStandard }
        }
    }

    // A one-pixel top catch-light gives the smoky panels the same polished rim
    // across the shell without a compositor-expensive shadow/glow layer.
    Rectangle {
        visible: !ValoraTheme.mattePreset && root.showSheen && ValoraTheme.sheenEnabled && !root.transparentIdle
        z: 100
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            leftMargin: Math.max(8, root.surfaceRadius - 2)
            rightMargin: Math.max(8, root.surfaceRadius - 2)
        }
        height: 1
        color: root.active ? root.activeBorderColor : ValoraTheme.highlight
        opacity: (1 - Math.max(root.topJoin, root.connectionEdge === "top" ? root.connectionWeight : 0)) * (root.pressed ? 0.03 : root.active ? 0.24 : root.hovered ? 0.18 : root.raised ? 0.12 : 0.07)

        Behavior on opacity {
            enabled: root.transformMotionAllowed
            NumberAnimation { duration: ValoraMotion.micro; easing.type: ValoraMotion.easeStandard }
        }
    }

    // Lazily create the path only on attached surfaces. Ordinary controls
    // keep the cheap Rectangle border and add no per-frame rendering work.
    Loader {
        anchors.fill: parent
        z: 97
        active: root.connectionActive && (root.outlineWidth > 0 || root.connectionMarker)
        sourceComponent: Item {
            Shape {
                anchors.fill: parent
                visible: root.outlineWidth > 0
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: root.border.color
                    strokeWidth: root.outlineWidth
                    fillColor: "transparent"
                    capStyle: ShapePath.FlatCap
                    PathSvg { path: root.connectionOutline() }
                }
            }

            Rectangle {
                visible: root.connectionMarker
                width: root.connectionHorizontal ? root.connectionEnd - root.connectionStart : 2
                height: root.connectionHorizontal ? 2 : root.connectionEnd - root.connectionStart
                radius: 1
                color: Qt.alpha(ValoraTheme.accent, 0.62)
                x: root.connectionHorizontal ? root.connectionStart : root.connectionEdge === "right" ? parent.width - width - 1 : 1
                y: root.connectionHorizontal ? root.connectionEdge === "bottom" ? parent.height - height - 1 : 1 : root.connectionStart
                opacity: root.connectionWeight
            }
        }
    }

    Behavior on color {
        id: fillChange
        enabled: root.canBlend(root.color, fillChange.targetValue)
        ColorAnimation { duration: ValoraMotion.micro }
    }
    Behavior on border.color {
        enabled: root.transformMotionAllowed
        ColorAnimation { duration: ValoraMotion.micro }
    }
    Behavior on border.width {
        enabled: root.transformMotionAllowed && !root.connectionDefined
        NumberAnimation { duration: ValoraMotion.micro; easing.type: ValoraMotion.easeStandard }
    }
    Behavior on scale {
        enabled: root.transformMotionAllowed && (root.hoverScale !== 1 || root.pressedScale !== 1)
        NumberAnimation { duration: ValoraMotion.micro; easing.type: ValoraMotion.easeEmphasized }
    }
}
