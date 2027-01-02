pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import qs.modules.valora.services

// Reuse a still of this output's wallpaper. A preview never decodes video,
// grabs a live screen, or allocates a blur pass.
Item {
    id: root
    default property alias content: frame.data
    required property url wallpaper
    property int resolution: 820
    property real shade: 0.26
    property alias shadeGradient: tint.gradient
    property real rounding: ValoraTheme.radius
    property int alignment: Image.AlignVCenter
    property real zoom: 1
    readonly property bool imageReady: still.status === Image.Ready
    readonly property bool mask: visible && width > 0 && height > 0 && rounding > 0
        && GraphicsInfo.api !== GraphicsInfo.Software && !ValoraPerformance.gameModeActive
        && !ValoraMotion.conserving

    Rectangle {
        id: shape
        anchors.fill: parent
        radius: root.rounding
        layer.enabled: root.mask
        visible: false
    }

    Item {
        id: frame
        anchors.fill: parent
        layer.enabled: root.mask
        clip: !root.mask
        layer.effect: MultiEffect { maskEnabled: true; maskSource: shape }

        Image {
            id: still
            anchors.fill: parent
            source: root.wallpaper
            scale: root.zoom
            sourceSize.width: root.resolution
            verticalAlignment: root.alignment
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
        Rectangle {
            id: tint
            anchors.fill: parent
            color: Qt.alpha(ValoraTheme.background, root.shade)
        }
    }
}
