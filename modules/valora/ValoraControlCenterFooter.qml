pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

Item {
    id: root

    property bool privacyActive: false
    property string systemIdentity: ""

    signal reloadRequested()
    signal closeRequested()

    readonly property bool compactFooter: root.width < 520

    implicitHeight: 32

    RowLayout {
        anchors.fill: parent
        spacing: ValoraTheme.spacingSmall

        Rectangle {
            Layout.preferredWidth: 8
            Layout.preferredHeight: 8
            radius: 4
            color: root.privacyActive ? ValoraTheme.critical : ValoraTheme.success
        }

        Text {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            text: root.privacyActive ? qsTr("Privacy activity") : qsTr("System ready")
            color: root.privacyActive ? ValoraTheme.text : ValoraTheme.textFaint
            font.pixelSize: ValoraTheme.typeLabel
            font.weight: Font.Medium
            elide: Text.ElideRight
        }

        Text {
            visible: !root.compactFooter && root.systemIdentity.length > 0
            Layout.minimumWidth: 0
            Layout.maximumWidth: root.width * 0.36
            text: root.systemIdentity
            color: ValoraTheme.textFaint
            font.pixelSize: ValoraTheme.typeLabel
            elide: Text.ElideRight
        }

        FooterButton {
            icon: "restart_alt"
            Accessible.name: qsTr("Reload Hyprland and Valora")
            onClicked: root.reloadRequested()
        }

        FooterButton {
            icon: "close"
            Accessible.name: qsTr("Close")
            onClicked: root.closeRequested()
        }
    }

    component FooterButton: ValoraIconButton {
        Layout.preferredWidth: 32
        Layout.preferredHeight: 32
        buttonSize: 32
        iconSize: 15
        transparentIdle: true
        showSheen: false
        hoverScale: 1
        pressedScale: 1
    }
}
