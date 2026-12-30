pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

ValoraSurface {
    id: root

    required property string currentMode
    signal modeRequested(string prefix)

    implicitHeight: 40
    idleColor: ValoraTheme.surface
    idleBorderColor: ValoraTheme.borderFaint
    showSheen: false
    showInnerRim: false
    surfaceRadius: ValoraTheme.radiusLarge

    Accessible.role: Accessible.PageTabList

    ValoraSelectionHighlight { strip: modes }

    RowLayout {
        id: modes
        anchors.fill: parent
        anchors.margins: 3
        spacing: 2
        ModeChip { label: qsTr("Apps"); icon: "apps"; prefix: ""; selected: root.currentMode === "app" }
        ModeChip { label: qsTr("Actions"); icon: "bolt"; prefix: "/"; selected: root.currentMode === "action" }
        ModeChip { label: qsTr("Commands"); icon: "terminal"; prefix: ">"; selected: root.currentMode === "command" }
        ModeChip { label: qsTr("Calculator"); icon: "calculate"; prefix: "="; selected: root.currentMode === "calculator" }
        ModeChip { label: qsTr("Clipboard"); icon: "content_paste"; prefix: ":"; selected: root.currentMode === "clipboard" }
    }

    component ModeChip: ValoraSurface {
        id: chip

        required property string label
        required property string icon
        required property string prefix
        property bool selected: false
        readonly property bool compact: root.width < 530

        Layout.fillHeight: true
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Layout.preferredWidth: compact && selected && root.width >= 340 ? 2 : 1
        surfaceRadius: ValoraTheme.radiusSmall
        active: selected
        activeColor: "transparent"
        hovered: chipMouse.containsMouse || activeFocus
        pressed: chipMouse.pressed
        interactive: true
        transparentIdle: true
        showSheen: false
        showInnerRim: false
        activeFocusOnTab: true
        activeBorderColor: activeFocus ? ValoraTheme.accent : "transparent"
        hoverBorderColor: activeFocus ? ValoraTheme.accent : ValoraTheme.borderStrong
        Accessible.role: Accessible.PageTab
        Accessible.name: label
        Accessible.selected: selected
        Accessible.onPressAction: root.modeRequested(chip.prefix)
        ValoraHint {
            visible: chip.visible && chip.hovered && (!caption.visible || chip.prefix.length > 0)
            text: chip.label + (chip.prefix ? "  " + chip.prefix : "")
        }

        Row {
            anchors.centerIn: parent
            spacing: ValoraTheme.spacingTiny
            ValoraIcon {
                anchors.verticalCenter: parent.verticalCenter
                text: chip.icon
                iconSize: caption.visible ? 15 : 18
                fill: chip.selected ? 1 : 0
                symbolWeight: chip.selected ? 540 : 430
                color: chip.selected ? ValoraTheme.accent : ValoraTheme.textMuted
            }
            Text {
                id: caption
                anchors.verticalCenter: parent.verticalCenter
                font.family: ValoraTheme.interfaceFont
                text: chip.label
                color: chip.selected ? ValoraTheme.text : ValoraTheme.textMuted
                font.pixelSize: ValoraTheme.typeLabel
                visible: (!chip.compact || chip.selected) && chip.width >= implicitWidth + 26
                font.weight: chip.selected ? Font.DemiBold : Font.Medium
            }
        }

        MouseArea {
            id: chipMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPressed: chip.forceActiveFocus()
            onClicked: root.modeRequested(chip.prefix)
        }

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                if (!event.isAutoRepeat) root.modeRequested(chip.prefix)
                event.accepted = true
            }
        }
    }
}
