pragma ComponentBehavior: Bound

import QtQuick

import qs.modules.valora.services

// The layer keeps its final input geometry. Only its contents move, from
// the edge that owns the action. Reversing never restarts from an endpoint.
ValoraSurface {
    id: root

    property bool entered: true
    property point entryOffset: Qt.point(0, -8)
    property bool lockSurfaceGeometry: false
    // Smooth panel pigment is replaced by the shared material at a seam.
    property bool connectedMaterial: false
    property real progress: entered ? 1 : 0
    readonly property real reveal: ValoraMotion.panelMotionEnabled ? progress : (entered ? 1 : 0)
    readonly property real retreat: ValoraMotion.panelTransformEnabled && !lockSurfaceGeometry ? (1 - reveal) * ValoraMotion.strength : 0
    // Reversing a partly open panel should not take a full traversal again.
    // Calculate once when the target changes, never bind duration to each
    // animation frame. Keep the existing maximum hold/teardown contract.
    function travelDuration(from: real, to: real, nominal: int): int {
        const distance = Math.min(1, Math.abs(to - from))
        return distance < 0.001 ? 0 : Math.round(nominal * (0.25 + 0.75 * Math.sqrt(distance)))
    }
    readonly property int transitionDuration: motion.duration
    Behavior on progress {
        id: transition
        enabled: ValoraMotion.panelMotionEnabled
        onTargetValueChanged: {
            motion.duration = root.travelDuration(root.progress, targetValue, targetValue > root.progress
                ? Math.round(ValoraMotion.panelEnterDuration * 1.28) : ValoraMotion.panelExitDuration)
        }
        NumberAnimation {
            id: motion
            duration: Math.round(ValoraMotion.panelEnterDuration * 1.28)
            easing.type: root.entered ? ValoraMotion.easeEnter : ValoraMotion.easeExit
        }
    }

    opacity: reveal
    transformOrigin: entryOffset.x < 0 ? Item.TopLeft
        : entryOffset.y > 0 ? Item.BottomRight : Item.TopRight
    scale: 1 - retreat * Math.min(0.055, 22 / Math.max(1, width, height))
    transform: Translate {
        x: root.entryOffset.x * root.retreat
        y: root.entryOffset.y * root.retreat
    }

    readonly property bool opaqueFallback: ValoraPerformance.gameModeActive
    readonly property color pigment: ValoraTheme.materialLight
    readonly property real lightStrength: ValoraTheme.materialGloss
    readonly property color matte: ValoraTheme.background

    raised: true
    surfaceRadius: ValoraTheme.radiusHero + ValoraTheme.radiusSmall
    idleColor: opaqueFallback ? Qt.rgba(matte.r, matte.g, matte.b, 1) : ValoraTheme.surface
    idleBorderColor: ValoraTheme.border
    showSheen: !opaqueFallback && ValoraTheme.sheenEnabled
    showInnerRim: false
    // Fold only the edge facing the anchor. The input region stays put.
    joinTop: entryOffset.y < 0 ? 0.62 * retreat : 0
    joinBottom: entryOffset.y > 0 ? 0.62 * retreat : 0
    joinLeft: entryOffset.x < 0 ? 0.62 * retreat : 0
    joinRight: entryOffset.x > 0 ? 0.62 * retreat : 0
    clip: true

    Rectangle {
        anchors.fill: parent
        topLeftRadius: root.topLeftRadius
        topRightRadius: root.topRightRadius
        bottomLeftRadius: root.bottomLeftRadius
        bottomRightRadius: root.bottomRightRadius
        visible: !root.connectedMaterial && root.lightStrength > 0 && !root.opaqueFallback && ValoraTheme.sheenEnabled
        gradient: Gradient {
            GradientStop {
                position: 0
                color: Qt.rgba(root.pigment.r, root.pigment.g, root.pigment.b, 0.12 * root.lightStrength)
            }
            GradientStop {
                position: ValoraTheme.material === "satin" ? 0.67 : 0.38
                color: Qt.rgba(root.pigment.r, root.pigment.g, root.pigment.b, 0)
            }
            GradientStop {
                position: 1
                color: Qt.rgba(root.pigment.r, root.pigment.g, root.pigment.b, 0)
            }
        }
    }
}
