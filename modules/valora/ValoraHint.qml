pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls

// Keep native popup placement (notably at the edge of a layer window) but
// match the active palette. Network and device names are untrusted text.
Controls.ToolTip {
    id: root
    delay: parent?.activeFocus ? 0 : 350
    timeout: -1
    margins: 6
    horizontalPadding: ValoraTheme.spacing
    verticalPadding: ValoraTheme.spacingSmall
    width: Math.min(implicitWidth, 330, Math.max(1, (parent?.Window.window?.width ?? 342) - 2 * margins))
    x: Math.round(((parent?.width ?? 0) - width) / 2)
    y: -height - ValoraTheme.spacingTiny
    contentItem: Text {
        text: root.text
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
        maximumLineCount: 3
        elide: Text.ElideRight
        font.family: ValoraTheme.interfaceFont
        font.pixelSize: ValoraTheme.typeClock
        font.weight: Font.Medium
        color: ValoraTheme.text
        horizontalAlignment: Text.AlignHCenter
    }
    background: Rectangle {
        radius: ValoraTheme.radiusSmall
        color: Qt.alpha(ValoraTheme.surfaceRaised, 1)
        border.color: ValoraTheme.borderStrong
    }
    enter: Transition {
        enabled: ValoraMotion.panelMotionEnabled
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: ValoraMotion.micro }
    }
    exit: Transition {}
}
