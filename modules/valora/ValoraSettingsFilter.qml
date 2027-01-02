pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls

Controls.TextField {
    id: root
    ValoraInputPulse { field: root }
    property string leadingIcon: "search"

    implicitHeight: 36
    leftPadding: 35
    rightPadding: clearButton.visible ? 36 : 10
    color: ValoraTheme.text
    font.family: ValoraTheme.interfaceFont
    font.pixelSize: ValoraTheme.typeBody
    selectionColor: ValoraTheme.accent
    selectedTextColor: ValoraTheme.accentInk
    placeholderTextColor: ValoraTheme.textMuted
    Accessible.name: placeholderText
    selectByMouse: true
    background: Rectangle {
        radius: ValoraTheme.radiusSmall
        color: ValoraTheme.surfaceDeep
        border.width: root.activeFocus ? 2 : 1
        border.color: root.activeFocus ? ValoraTheme.accent : ValoraTheme.borderFaint
    }

    ValoraIcon {
        anchors.verticalCenter: parent.verticalCenter
        x: 10
        text: root.leadingIcon
        iconSize: 17
        color: root.activeFocus ? ValoraTheme.accent : ValoraTheme.textMuted
    }

    ValoraIconButton {
        id: clearButton
        visible: root.text.length > 0
        anchors.verticalCenter: parent.verticalCenter
        anchors.right: parent.right
        anchors.rightMargin: 5
        buttonSize: 26
        icon: "close"
        Accessible.name: qsTr("Clear")
        onClicked: {
            root.clear()
            root.forceActiveFocus()
        }
    }

    Keys.onEscapePressed: event => {
        event.accepted = root.text.length > 0
        if (event.accepted) root.clear()
    }
}
