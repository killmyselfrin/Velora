pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.modules.valora.config

// The visible grid is the editor. Its tiles never issue radio, power or
// network commands. Changes go to the same sanitized order as the drawer.
ColumnLayout {
    id: root
    readonly property var layout: ValoraQuickControlRegistry.sanitizeLayout(ValoraConfig.quickControlTiles)
    readonly property var availableTiles: ValoraQuickControlRegistry.tileIds.filter(id => !root.layout.includes(id))
    readonly property bool grouped: width >= 600 && ValoraQuickControlRegistry.groupedRadios(layout)
    readonly property int utilities: layout.length - 2
    readonly property bool defaultOrder: layout.join() === ValoraQuickControlRegistry.defaultLayout.join()
    property string selectedId: ""
    readonly property int selection: Math.max(0, layout.indexOf(selectedId))
    property int sourceIndex: -1
    property int dropIndex: -1
    spacing: 10

    function controlTarget(group: string, key: string): Item {
        return key === "quickControlTiles" ? tiles.itemAt(root.selection) : null
    }

    function focusTile(index: int): void {
        const bounded = Math.min(layout.length - 1, Math.max(0, index))
        selectedId = layout[bounded]
        Qt.callLater(() => tiles.itemAt(root.selection)?.forceActiveFocus(Qt.TabFocusReason))
    }

    function commit(items, index: int): void {
        ValoraConfig.editGroup({ quickControlTiles: ValoraQuickControlRegistry.sanitizeLayout(items) })
        focusTile(index)
    }

    function addTile(id: string): void {
        if (!ValoraQuickControlRegistry.isKnown(id) || layout.includes(id)) return
        commit(layout.concat([id]), layout.length)
    }

    function removeAt(index: int): void {
        if (layout.length <= 1 || index < 0 || index >= layout.length) return
        const next = layout.slice()
        next.splice(index, 1)
        commit(next, index)
    }

    function move(index: int, delta: int): void {
        const target = index + delta
        if (!delta || index < 0 || index >= layout.length || target < 0 || target >= layout.length) return
        const next = layout.slice()
        next.splice(target, 0, next.splice(index, 1)[0])
        commit(next, target)
    }

    function resetLayout(): void {
        commit(ValoraQuickControlRegistry.defaultLayout, 0)
    }

    function endDrag(): void {
        sourceIndex = -1
        dropIndex = -1
    }

    function targetAt(x: real, y: real): int {
        for (let i = 0; i < tiles.count; ++i) {
            const item = tiles.itemAt(i)
            if (item && x >= item.x && y >= item.y && x < item.x + item.width && y < item.y + item.height)
                return i
        }
        return -1
    }

    ValoraSettingsSummary {
        Layout.fillWidth: true
        title: qsTr("Active tiles") + "  ·  " + root.layout.length
        detail: qsTr("Drag a tile or use the arrow keys to move it. Delete removes it.")
        icon: "dashboard_customize"
        actions: Row {
            spacing: 6
            ValoraIconButton {
                anchors.verticalCenter: parent.verticalCenter
                objectName: "reset-tiles"
                enabled: !root.defaultOrder
                icon: "restart_alt"
                Accessible.name: qsTr("Reset layout")
                onClicked: root.resetLayout()
            }
            ValoraActionButton {
                icon: "tune"
                label: qsTr("Open Control Center")
                onTriggered: ValoraState.setPrimaryOpen("controlCenter", true)
            }
        }
    }

    GridLayout {
        id: grid
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        columns: root.grouped ? 2 * root.utilities : root.width < 356 ? 1 : 2
        uniformCellWidths: true
        rowSpacing: 8
        columnSpacing: 8
        Repeater {
            id: tiles
            model: root.layout
            delegate: ValoraSurface {
                id: tile
                required property int index
                required property string modelData
                readonly property bool selected: root.selection === index
                readonly property bool destination: root.dropIndex === index
                readonly property var definition: ValoraQuickControlRegistry.definition(modelData)
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredWidth: 1
                Layout.columnSpan: root.grouped ? (index < 2 ? root.utilities : 2) : 1
                implicitHeight: Math.max(58, caption.implicitHeight + 20)
                objectName: "tile-" + modelData
                activeFocusOnTab: true
                interactive: true
                showSheen: false
                showInnerRim: false
                pressedScale: 1
                hoverScale: 1
                active: selected || destination
                hovered: gesture.containsMouse
                pressed: gesture.pressed
                idleColor: ValoraTheme.surfaceDeep
                activeColor: ValoraTheme.accentSoft
                border.width: destination || activeFocus ? 2 : 1
                border.color: active ? ValoraTheme.accent : ValoraTheme.borderFaint
                surfaceRadius: ValoraTheme.radius
                Accessible.role: Accessible.ListItem
                Accessible.name: definition.label
                Accessible.description: definition.description
                Accessible.selected: selected
                Accessible.onPressAction: root.focusTile(index)
                onActiveFocusChanged: if (activeFocus) root.selectedId = modelData
                Keys.onLeftPressed: root.move(index, -1)
                Keys.onRightPressed: root.move(index, 1)
                Keys.onUpPressed: root.move(index, -1)
                Keys.onDownPressed: root.move(index, 1)
                Keys.onDeletePressed: root.removeAt(index)
                Keys.onSpacePressed: root.focusTile(index)
                Keys.onReturnPressed: root.focusTile(index)

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 6
                    ValoraIcon {
                        text: tile.definition.icon
                        iconSize: 18
                        color: tile.active ? ValoraTheme.accent : ValoraTheme.textMuted
                    }
                    Text {
                        id: caption
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: tile.definition.label
                        color: ValoraTheme.text
                        font.family: ValoraTheme.interfaceFont
                        font.pixelSize: ValoraTheme.typeClock
                        font.weight: Font.DemiBold
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }
                    ValoraIcon {
                        text: "drag_indicator"
                        iconSize: 15
                        color: ValoraTheme.textMuted
                    }
                }
                MouseArea {
                    id: gesture
                    anchors.fill: parent
                    hoverEnabled: true
                    preventStealing: true
                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    onPressed: {
                        tile.forceActiveFocus(Qt.MouseFocusReason)
                        root.sourceIndex = tile.index
                        root.dropIndex = -1
                    }
                    onPositionChanged: mouse => {
                        if (!pressed || root.sourceIndex !== tile.index) return
                        const point = tile.mapToItem(grid, mouse.x, mouse.y)
                        root.dropIndex = root.targetAt(point.x, point.y)
                    }
                    onCanceled: root.endDrag()
                    onReleased: mouse => {
                        const point = tile.mapToItem(grid, mouse.x, mouse.y)
                        const next = root.targetAt(point.x, point.y)
                        const from = root.sourceIndex
                        root.endDrag()
                        if (next >= 0) root.move(from, next - from)
                    }
                }
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        Text {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            text: ValoraQuickControlRegistry.description(root.layout[root.selection])
            color: ValoraTheme.textMuted
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: ValoraTheme.typeClock
            wrapMode: Text.Wrap
        }
        ValoraIconButton {
            icon: "arrow_back"
            enabled: root.selection > 0
            Accessible.name: qsTr("Move earlier")
            onClicked: root.move(root.selection, -1)
        }
        ValoraIconButton {
            icon: "arrow_forward"
            enabled: root.selection < root.layout.length - 1
            Accessible.name: qsTr("Move later")
            onClicked: root.move(root.selection, 1)
        }
        ValoraIconButton {
            icon: "remove"
            enabled: root.layout.length > 1
            objectName: "remove-tile"
            Accessible.name: qsTr("Remove %1").arg(ValoraQuickControlRegistry.label(root.layout[root.selection]))
            onClicked: root.removeAt(root.selection)
        }
    }

    Flow {
        Layout.fillWidth: true
        visible: root.availableTiles.length > 0
        spacing: 8
        Repeater {
            model: root.availableTiles
            delegate: ValoraActionButton {
                required property string modelData
                objectName: "add-" + modelData
                icon: "add"
                label: ValoraQuickControlRegistry.label(modelData)
                Accessible.name: qsTr("Add %1").arg(label)
                onTriggered: root.addTile(modelData)
            }
        }
    }
}
