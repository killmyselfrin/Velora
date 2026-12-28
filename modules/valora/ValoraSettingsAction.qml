pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

// One keyboard and pointer contract for labelled actions across Settings.
ValoraSurface {
    id: root

    required property string label
    property string icon: ""
    property bool emphasized: false
    property bool destructive: false
    property bool dense: false
    signal triggered()

    activeFocusOnTab: enabled
    implicitWidth: contents.implicitWidth + (dense ? 18 : 24)
    implicitHeight: dense ? 32 : 36
    surfaceRadius: ValoraTheme.radiusSmall
    opacity: enabled ? 1 : ValoraMotion.disabledOpacity
    raised: false
    interactive: enabled
    hovered: pointer.containsMouse
    pressed: pointer.pressed
    hoverScale: 1
    pressedScale: 1
    showSheen: false
    showInnerRim: false
    showStateRail: false
    active: emphasized
    pressedColor: emphasized ? ValoraTheme.accent : ValoraTheme.surfacePressed
    activeColor: ValoraTheme.accent
    idleColor: ValoraTheme.surfaceSubtle
    hoverColor: ValoraTheme.surfaceHover
    border.width: activeFocus ? 2 : 1
    border.color: activeFocus ? (emphasized ? ValoraTheme.accentInk : ValoraTheme.accent)
        : emphasized ? "transparent" : hovered ? ValoraTheme.borderStrong : ValoraTheme.borderFaint
    Accessible.role: Accessible.Button
    Accessible.name: label
    Accessible.onPressAction: if (enabled) triggered()

    RowLayout {
        id: contents
        anchors.centerIn: parent
        width: Math.max(0, Math.min(implicitWidth, parent.width - 14))
        spacing: 7

        ValoraIcon {
            visible: root.icon !== "" && root.width >= 60
            text: root.icon
            iconSize: 16
            fill: root.hovered || root.activeFocus ? 1 : 0
            color: caption.color
        }

        Text {
            id: caption
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            text: root.label
            textFormat: Text.PlainText
            elide: Text.ElideRight
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: ValoraTheme.typeClock
            font.weight: Font.DemiBold
            color: root.emphasized ? ValoraTheme.accentInk
                : root.destructive ? ValoraTheme.error : ValoraTheme.text
        }
    }

    MouseArea {
        id: pointer
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: root.forceActiveFocus(Qt.MouseFocusReason)
        onClicked: root.triggered()
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            event.accepted = true
            if (root.enabled && !event.isAutoRepeat)
                root.triggered()
        }
    }
}
