pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

ValoraSurface {
    id: root

    required property int currentIndex
    required property var modes
    signal modeRequested(string prefix)

    function choose(index: int, focusTab: bool): void {
        if (!tabs.count) return
        const next = (index + tabs.count) % tabs.count
        root.modeRequested(root.modes[next].prefix)
        if (focusTab) tabs.itemAt(next)?.forceActiveFocus(Qt.TabFocusReason)
    }

    implicitHeight: 40
    idleColor: ValoraTheme.surfaceSubtle
    idleBorderColor: "transparent"
    showSheen: false
    showInnerRim: false
    surfaceRadius: ValoraTheme.radiusLarge

    Accessible.role: Accessible.PageTabList

    ValoraSelectionHighlight {
        delegates: tabs
        currentIndex: root.currentIndex
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 3
        spacing: 2
        Repeater {
            id: tabs
            model: root.modes
            delegate: ModeChip {}
        }
    }

    component ModeChip: ValoraSurface {
        id: chip

        required property int index
        required property var modelData
        readonly property string label: modelData.label
        readonly property string icon: modelData.icon
        readonly property string prefix: modelData.prefix
        readonly property bool selected: root.currentIndex === index
        readonly property string shortcut: "Ctrl+" + (index + 1)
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
        // Qt will not remove a focused item from the tab chain. Leave it
        // reachable until focus has moved to the newly selected mode.
        activeFocusOnTab: selected || activeFocus
        activeBorderColor: activeFocus ? ValoraTheme.accent : "transparent"
        hoverBorderColor: activeFocus ? ValoraTheme.accent : ValoraTheme.borderStrong
        Accessible.role: Accessible.PageTab
        Accessible.name: label
        Accessible.description: shortcut
        Accessible.selected: selected
        Accessible.onPressAction: root.modeRequested(chip.prefix)
        ValoraHint {
            visible: chip.visible && chip.hovered
            text: chip.label + " · " + chip.shortcut + (chip.prefix ? "  " + chip.prefix : "")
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

        Keys.onLeftPressed: root.choose(index - 1, true)
        Keys.onRightPressed: root.choose(index + 1, true)
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                if (!event.isAutoRepeat) root.modeRequested(chip.prefix)
                event.accepted = true
            }
        }
    }
}
