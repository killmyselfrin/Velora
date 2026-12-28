pragma ComponentBehavior: Bound

import QtQuick

// Settings pages share a compact, arrow-key navigable selection strip.
Rectangle {
    id: root
    required property var labels
    required property int currentIndex
    signal chosen(int index)

    readonly property real slotWidth: Math.max(1, width - 6) / Math.max(1, labels.length)
    implicitHeight: 38
    color: ValoraTheme.surfaceDeep
    border.color: ValoraTheme.borderFaint
    border.width: 1
    radius: ValoraTheme.radius
    Accessible.role: Accessible.PageTabList

    function moveTo(index: int): void {
        if (!items.count) return
        const next = (index + items.count) % items.count
        items.itemAt(next)?.forceActiveFocus()
        root.chosen(next)
    }

    Rectangle {
        visible: root.currentIndex >= 0 && root.currentIndex < root.labels.length
        x: 3 + root.currentIndex * root.slotWidth
        y: 3
        width: root.slotWidth
        height: parent.height - 6
        radius: ValoraTheme.radiusSmall
        color: ValoraTheme.accentSoft
        border.width: 1
        border.color: ValoraTheme.accentBorder
        Behavior on x {
            enabled: root.visible && ValoraMotion.panelTransformEnabled
            NumberAnimation { duration: ValoraMotion.panelEnterDuration; easing.type: ValoraMotion.easeEmphasized }
        }
    }

    Repeater {
        id: items
        model: root.labels
        delegate: Rectangle {
            id: tab
            required property string modelData
            required property int index
            readonly property bool selected: root.currentIndex === index
            x: 3 + index * root.slotWidth
            y: 3
            height: root.height - 6
            width: root.slotWidth
            radius: ValoraTheme.radiusSmall
            activeFocusOnTab: selected
            color: pointer.hovered && !selected ? ValoraTheme.surfaceHover : "transparent"
            border.width: activeFocus ? 2 : 0
            border.color: ValoraTheme.accent
            Accessible.role: Accessible.PageTab
            Accessible.name: modelData
            Accessible.selected: selected
            Accessible.onPressAction: root.moveTo(index)
            Keys.onSpacePressed: root.moveTo(index)
            Keys.onReturnPressed: root.moveTo(index)
            Keys.onEnterPressed: root.moveTo(index)
            Keys.onLeftPressed: root.moveTo(index - 1)
            Keys.onRightPressed: root.moveTo(index + 1)
            Keys.onPressed: event => {
                if (event.key !== Qt.Key_Home && event.key !== Qt.Key_End) return
                root.moveTo(event.key === Qt.Key_Home ? 0 : items.count - 1)
                event.accepted = true
            }
            Text {
                id: label
                anchors.centerIn: parent
                width: parent.width - 12
                horizontalAlignment: Text.AlignHCenter
                text: tab.modelData
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: root.slotWidth < 84 ? ValoraTheme.typeLabel : ValoraTheme.typeClock
                font.weight: tab.selected ? Font.DemiBold : Font.Medium
                elide: Text.ElideRight
                color: tab.selected ? ValoraTheme.accent : ValoraTheme.textMuted
            }
            HoverHandler { id: pointer; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.moveTo(tab.index) }
            ValoraHint { visible: pointer.hovered && label.truncated; text: tab.modelData }
        }
    }
}
