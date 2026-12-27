pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import qs.modules.valora.services

// Shared backdrop, label, focus ring and activation behavior for galleries.
// The preview is a static miniature. No second running bar or widget.
ValoraSurface {
    id: tile
    default property alias preview: miniature.data
    required property bool selected
    required property string title
    required property string detail
    required property url wallpaper
    property bool compact: false
    signal chosen()
    readonly property bool roundedPreview: GraphicsInfo.api !== GraphicsInfo.Software && !ValoraPerformance.gameModeActive
    surfaceRadius: ValoraTheme.radiusLarge
    active: selected
    interactive: true
    activeFocusOnTab: true
    hovered: pointer.containsMouse || activeFocus
    pressed: pointer.pressed
    idleColor: ValoraTheme.surfaceDeep
    activeColor: ValoraTheme.accentSoft
    idleBorderColor: ValoraTheme.borderFaint
    border.color: activeFocus || active ? ValoraTheme.accent : hovered ? ValoraTheme.borderStrong : ValoraTheme.borderFaint
    showSheen: false
    showInnerRim: false
    Accessible.role: Accessible.RadioButton
    Accessible.checked: selected
    Accessible.name: tile.title
    Accessible.description: tile.detail
    Accessible.onPressAction: chosen()
    Keys.onSpacePressed: chosen()
    Keys.onEnterPressed: chosen()
    Keys.onReturnPressed: chosen()

    Rectangle {
        id: rounding
        anchors.fill: miniature
        radius: ValoraTheme.radius
        layer.enabled: tile.roundedPreview
        visible: false
    }

    Item {
        id: miniature
        anchors { top: parent.top; left: parent.left; right: parent.right; margins: 7 }
        height: Math.max(1, parent.height - (tile.compact ? 42 : 71))
        layer.enabled: tile.roundedPreview
        clip: !tile.roundedPreview
        layer.effect: MultiEffect { maskEnabled: true; maskSource: rounding }

        Image {
            anchors.fill: parent
            source: tile.wallpaper
            sourceSize: tile.compact ? Qt.size(340, 158) : Qt.size(550, 265)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
        Rectangle {
            anchors.fill: parent
            color: Qt.alpha(ValoraTheme.background, tile.hovered ? 0.06 : 0.22)
        }
    }

    Text {
        id: label
        anchors { top: miniature.bottom; topMargin: 6; left: parent.left; leftMargin: 12; right: status.left; rightMargin: 4 }
        text: tile.title
        color: tile.selected ? ValoraTheme.accent : ValoraTheme.text
        font.family: ValoraTheme.interfaceFont
        font.weight: Font.DemiBold
        font.pixelSize: tile.compact ? ValoraTheme.typeClock : 14
        elide: Text.ElideRight
    }
    ValoraIcon {
        id: status
        visible: tile.selected
        anchors { verticalCenter: label.verticalCenter; right: parent.right; rightMargin: 11 }
        text: "check_circle"
        fill: 1
        color: ValoraTheme.accent
        iconSize: 17
    }
    Text {
        id: description
        visible: !tile.compact
        anchors { top: label.bottom; topMargin: 2; left: label.left; right: parent.right; rightMargin: 10 }
        text: tile.detail
        color: ValoraTheme.textMuted
        font.family: ValoraTheme.interfaceFont
        font.pixelSize: 11
        wrapMode: Text.Wrap
        maximumLineCount: 2
        elide: Text.ElideRight
    }
    MouseArea {
        id: pointer
        z: 1
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: tile.chosen()
    }
    ValoraHint {
        visible: tile.hovered && (tile.compact || description.truncated || label.truncated)
        text: (label.truncated ? tile.title + " · " : "") + tile.detail
    }
}
