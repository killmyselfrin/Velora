pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.modules.valora.config

Item {
    id: root

    property string orientation: ValoraConfig.barVertical ? "vertical" : "horizontal"

    readonly property bool vertical: orientation === "vertical"
    readonly property var zones: ["left", "center", "right"]
    property string outputName: ""
    readonly property var customLayout: outputName ? ValoraConfig.barOutputLayouts[outputName]?.[orientation] : null
    readonly property var sourceLayout: customLayout ?? (vertical
        ? ValoraConfig.barVerticalModuleLayout
        : ValoraConfig.barModuleLayout)
    property bool previewOnly: false
    property var draft: null
    readonly property var layout: ValoraBarModuleRegistry.sanitizeLayout(draft ?? sourceLayout, orientation)
    onSourceLayoutChanged: draft = null
    onOrientationChanged: cancelScope()
    onOutputNameChanged: cancelScope()

    function cancelScope(): void {
        draft = null
        dragInfo = null
        dropZone = ""
        dropIndex = -1
    }

    function applyDraft(): void {
        if (draft) persist(draft)
        draft = null
        previewOnly = false
    }

    readonly property bool sideBySide: width >= 632
    readonly property int rowHeight: sideBySide ? 44 : 52
    readonly property int moduleCount: layout.left.length + layout.center.length + layout.right.length
    readonly property int rowGap: 6
    readonly property int pitch: rowHeight + rowGap
    readonly property string availableZone: "__available__"
    readonly property var availableModules: ValoraBarModuleRegistry.moduleIds.filter(id => {
        if (!ValoraBarModuleRegistry.supports(id, root.orientation))
            return false
        return ValoraBarModuleRegistry.isRepeatable(id) || !root.containsModule(id)
    })

    property var dragInfo: null
    property string dropZone: ""
    property int dropIndex: -1
    readonly property bool dragging: dragInfo?.area?.drag.active === true

    implicitHeight: editorColumn.implicitHeight

    function zoneLabel(zone: string): string {
        if (root.vertical) {
            if (zone === "left") return qsTr("Top")
            if (zone === "center") return qsTr("Middle")
            if (zone === "right") return qsTr("Bottom")
        } else {
            if (zone === "left") return qsTr("Left")
            if (zone === "center") return qsTr("Center")
            if (zone === "right") return qsTr("Right")
        }
        return zone
    }

    function zoneIcon(zone: string): string {
        if (root.vertical) {
            if (zone === "left") return "vertical_align_top"
            if (zone === "center") return "vertical_align_center"
            if (zone === "right") return "vertical_align_bottom"
        } else {
            if (zone === "left") return "align_horizontal_left"
            if (zone === "center") return "align_horizontal_center"
            if (zone === "right") return "align_horizontal_right"
        }
        return "drag_handle"
    }

    function zoneItems(zone: string): var {
        return root.layout[zone] ?? []
    }

    function mutableLayout(): var {
        return {
            left: root.layout.left.slice(),
            center: root.layout.center.slice(),
            right: root.layout.right.slice()
        }
    }

    function commit(next): void {
        const sanitized = ValoraBarModuleRegistry.sanitizeLayout(next, root.orientation)
        if (previewOnly) draft = sanitized
        else persist(sanitized)
    }

    function persist(sanitized: var): void {
        if (outputName) {
            ValoraConfig.setOutputModules(outputName, orientation, sanitized)
            return
        }
        ValoraConfig.editGroup(root.vertical
            ? { barKeepLayout: true, barVerticalModuleLayout: sanitized }
            : { barKeepLayout: true, barModuleLayout: sanitized })
    }

    function containsModule(id: string): bool {
        for (let z = 0; z < root.zones.length; ++z) {
            if (root.zoneItems(root.zones[z]).includes(id))
                return true
        }
        return false
    }

    function removeAt(zone: string, index: int): void {
        const next = root.mutableLayout()
        if (root.moduleCount <= 1 || !next[zone] || index < 0 || index >= next[zone].length)
            return
        next[zone].splice(index, 1)
        root.commit(next)
    }

    function addModule(id: string, zone: string, index: int): void {
        if (!ValoraBarModuleRegistry.supports(id, root.orientation))
            return
        if (!ValoraBarModuleRegistry.isRepeatable(id) && root.containsModule(id))
            return

        const next = root.mutableLayout()
        const target = root.zones.includes(zone) ? zone : ValoraBarModuleRegistry.preferredZone(id)
        if (next[target].length >= 16) return
        const at = index < 0 ? next[target].length : Math.max(0, Math.min(index, next[target].length))
        next[target].splice(at, 0, id)
        root.commit(next)
    }

    function moveModule(sourceZone: string, sourceIndex: int, id: string, targetZone: string, targetIndex: int): void {
        if (sourceZone === root.availableZone) {
            root.addModule(id, targetZone, targetIndex)
            return
        }

        const next = root.mutableLayout()
        if (!next[sourceZone] || !next[targetZone])
            return
        if (sourceIndex < 0 || sourceIndex >= next[sourceZone].length || next[sourceZone][sourceIndex] !== id)
            return
        if (sourceZone !== targetZone && next[targetZone].length >= 16) return
        next[sourceZone].splice(sourceIndex, 1)
        const at = Math.max(0, Math.min(targetIndex, next[targetZone].length))
        if (sourceZone === targetZone && sourceIndex === at) return
        next[targetZone].splice(at, 0, id)
        root.commit(next)
    }

    function moveByKey(zone: string, index: int, step: int, across: int): void {
        const targetNumber = root.zones.indexOf(zone) + across
        const target = root.zones[targetNumber]
        if (!target || (target !== zone && root.zoneItems(target).length >= 16)) return
        const destination = across ? root.zoneItems(target).length : index + step
        if (destination < 0 || (!across && destination >= root.zoneItems(zone).length)) return
        root.moveModule(zone, index, root.zoneItems(zone)[index], target, destination)
        Qt.callLater(() => zoneCards.itemAt(targetNumber)?.focusModule(destination))
    }

    // Keep the real row in its layout. Moving a row or chip itself used to
    // leave it displaced after a cancelled drag or a drop outside a zone.
    function arm(area: Item, mouse, zone: string, index: int, id: string): void {
        const origin = area.mapToItem(root, mouse.x, mouse.y)
        dragPreview.x = origin.x - dragPreview.width / 2
        dragPreview.y = origin.y - dragPreview.height / 2
        root.dragInfo = { area, zone, index, id }
    }

    function release(): void {
        if (!root.dragInfo) return
        if (root.dragging)
            dragPreview.Drag.drop()
        else if (root.dragInfo.zone === root.availableZone)
            root.addModule(root.dragInfo.id, ValoraBarModuleRegistry.preferredZone(root.dragInfo.id), -1)
        root.endDrag()
    }

    function indexFromPosition(position: real, count: int): int {
        return Math.max(0, Math.min(Math.round(position / root.pitch), count))
    }

    function commitDrop(targetZone: string): void {
        if (root.dragInfo && root.dropIndex >= 0 && targetZone === root.dropZone) {
            const { zone, index, id } = root.dragInfo
            // The insertion line is measured before removing the source.
            const before = zone === targetZone && index < root.dropIndex
            root.moveModule(zone, index, id, targetZone, root.dropIndex - (before ? 1 : 0))
        }
        root.endDrag()
    }

    function endDrag(): void {
        root.dragInfo = null
        root.dropZone = ""
        root.dropIndex = -1
    }

    function resetLayout(): void {
        root.commit(ValoraBarModuleRegistry.defaultLayoutFor(root.orientation))
    }

    ValoraSurface {
        id: dragPreview
        z: 300
        width: Math.min(196, root.width)
        height: 40
        visible: root.dragging
        showInnerRim: false
        showSheen: false
        idleColor: Qt.alpha(ValoraTheme.surfaceRaised, 0.96)
        idleBorderColor: ValoraTheme.accent
        Drag.active: root.dragging
        Drag.hotSpot.x: width / 2
        Drag.hotSpot.y: height / 2
        Text {
            anchors.centerIn: parent
            width: parent.width - 22
            text: ValoraBarModuleRegistry.label(root.dragInfo?.id ?? "")
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: ValoraTheme.typeBody
            horizontalAlignment: Text.AlignHCenter
            color: ValoraTheme.text
            elide: Text.ElideRight
        }
    }

    ColumnLayout {
        id: editorColumn
        width: parent.width
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                    text: qsTr("Module layout")
                    color: ValoraTheme.text
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }

                Text {
                    Layout.fillWidth: true
                    text: qsTr("Drag a module or focus it and use the arrow keys to move it.")
                    color: ValoraTheme.textMuted
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: ValoraTheme.typeLabel
                    wrapMode: Text.WordWrap
                }
            }

            ValoraActionButton {
                icon: "link"
                visible: !!root.customLayout && !root.previewOnly
                label: qsTr("Use shared layout")
                onTriggered: ValoraConfig.setOutputModules(root.outputName, root.orientation, null)
            }
            ValoraIconButton {
                buttonSize: 32
                iconSize: 15
                icon: "restart_alt"
                Accessible.name: qsTr("Reset module layout")
                transparentIdle: true
                showSheen: false
                onClicked: root.resetLayout()
            }
        }

        GridLayout {
            Layout.fillWidth: true
            columns: root.sideBySide ? 3 : 1
            columnSpacing: ValoraTheme.spacingSmall
            rowSpacing: ValoraTheme.spacingSmall
            Repeater {
                id: zoneCards
                model: root.zones

                delegate: ValoraSurface {
                    id: zoneCard
                    required property var modelData
                    required property int index

                    readonly property string zoneId: String(modelData)
                    readonly property var items: root.zoneItems(zoneId)
                    readonly property bool dropActive: root.dragging && root.dropZone === zoneId

                    function focusModule(index: int): void {
                        entries.itemAt(index)?.forceActiveFocus(Qt.TabFocusReason)
                    }

                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.minimumWidth: 0
                    Layout.alignment: Qt.AlignTop
                    implicitHeight: zoneColumn.implicitHeight + 20
                    surfaceRadius: ValoraTheme.radiusLarge
                    raised: false
                    showSheen: false
                    border.color: dropActive ? ValoraTheme.accentBorder : ValoraTheme.borderFaint
                    idleColor: dropActive ? ValoraTheme.accentSoft : ValoraTheme.surface

                    ColumnLayout {
                        id: zoneColumn
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: parent.top
                            margins: 10
                        }
                        spacing: 7

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            ValoraIcon {
                                text: root.zoneIcon(zoneCard.zoneId)
                                iconSize: 16
                                color: zoneCard.dropActive ? ValoraTheme.accent : ValoraTheme.textMuted
                            }

                            Text {
                                Layout.fillWidth: true
                                text: root.zoneLabel(zoneCard.zoneId)
                                color: ValoraTheme.text
                                font.family: ValoraTheme.interfaceFont
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                            }

                            Text {
                                text: String(zoneCard.items.length)
                                color: ValoraTheme.textMuted
                                font.family: ValoraTheme.interfaceFont
                                font.pixelSize: ValoraTheme.typeLabel
                            }
                        }

                        DropArea {
                            id: zoneDrop
                            Layout.fillWidth: true
                            implicitHeight: Math.max(rows.implicitHeight, root.rowHeight)

                            readonly property int liveCount: zoneCard.items.length

                            function updateDrop(yPos): void {
                                root.dropZone = zoneCard.zoneId
                                root.dropIndex = root.indexFromPosition(yPos, zoneDrop.liveCount)
                            }

                            onEntered: drag => zoneDrop.updateDrop(drag.y)
                            onPositionChanged: drag => zoneDrop.updateDrop(drag.y)
                            onExited: {
                                if (root.dropZone === zoneCard.zoneId) {
                                    root.dropZone = ""
                                    root.dropIndex = -1
                                }
                            }
                            onDropped: drop => {
                                drop.acceptProposedAction()
                                root.commitDrop(zoneCard.zoneId)
                            }

                            Rectangle {
                                visible: zoneDrop.liveCount === 0
                                anchors.fill: parent
                                radius: 10
                                color: zoneCard.dropActive ? ValoraTheme.accentSoft : "transparent"
                                border.width: 1
                                border.color: zoneCard.dropActive ? ValoraTheme.accentBorder : ValoraTheme.borderFaint

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 6

                                    ValoraIcon {
                                        text: zoneCard.dropActive ? "download" : "drag_handle"
                                        iconSize: 15
                                        color: zoneCard.dropActive ? ValoraTheme.accent : ValoraTheme.textFaint
                                    }

                                    Text {
                                        text: zoneCard.dropActive ? qsTr("Release to drop") : qsTr("Drop modules here")
                                        color: zoneCard.dropActive ? ValoraTheme.accent : ValoraTheme.textFaint
                                        font.family: ValoraTheme.interfaceFont
                                        font.pixelSize: ValoraTheme.typeLabel
                                    }
                                }
                            }

                            Column {
                                id: rows
                                width: parent.width
                                spacing: root.rowGap

                                Repeater {
                                    id: entries
                                    model: zoneCard.items

                                    delegate: ModuleRow {
                                        required property var modelData
                                        required property int index

                                        moduleId: String(modelData)
                                        zone: zoneCard.zoneId
                                        rowIndex: index
                                    }
                                }

                            }

                            Rectangle {
                                visible: zoneCard.dropActive && root.dropIndex >= 0 && zoneDrop.liveCount > 0
                                x: 7
                                width: parent.width - 14
                                height: 3
                                radius: 2
                                color: ValoraTheme.accent
                                y: Math.min(root.dropIndex, zoneDrop.liveCount) * root.pitch - root.rowGap / 2 - height / 2
                                z: 100

                                Behavior on y {
                                    NumberAnimation {
                                        duration: ValoraMotion.micro
                                        easing.type: ValoraMotion.easeStandard
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        ValoraSurface {
            Layout.fillWidth: true
            implicitHeight: availableColumn.implicitHeight + 20
            surfaceRadius: ValoraTheme.radiusLarge
            raised: false
            showSheen: false
            border.color: ValoraTheme.borderFaint

            ColumnLayout {
                id: availableColumn
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    margins: 10
                }
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 7

                    ValoraIcon {
                        text: "add_box"
                        iconSize: 16
                        color: ValoraTheme.accent
                    }

                    Text {
                        Layout.fillWidth: true
                        text: qsTr("Available modules")
                        color: ValoraTheme.text
                        font.family: ValoraTheme.interfaceFont
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }

                    Text {
                        text: qsTr("drag or click to add")
                        color: ValoraTheme.textMuted
                        font.family: ValoraTheme.interfaceFont
                        font.pixelSize: ValoraTheme.typeLabel
                    }
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: root.availableModules

                        delegate: AvailableChip {
                            required property var modelData
                            moduleId: String(modelData)
                        }
                    }
                }
            }
        }
    }

    component ModuleRow: ValoraSurface {
        id: row

        required property string moduleId
        required property string zone
        required property int rowIndex

        readonly property bool beingDragged: root.dragging
            && root.dragInfo.zone === row.zone
            && root.dragInfo.index === row.rowIndex

        objectName: "module-" + zone + "-" + rowIndex
        width: parent ? parent.width : implicitWidth
        height: root.rowHeight
        activeFocusOnTab: true
        Accessible.role: Accessible.ListItem
        Accessible.name: ValoraBarModuleRegistry.label(moduleId)
        Accessible.description: root.zoneLabel(zone) + " · " + ValoraBarModuleRegistry.description(moduleId)
        Keys.onUpPressed: root.moveByKey(zone, rowIndex, -1, 0)
        Keys.onDownPressed: root.moveByKey(zone, rowIndex, 1, 0)
        Keys.onLeftPressed: root.moveByKey(zone, rowIndex, 0, -1)
        Keys.onRightPressed: root.moveByKey(zone, rowIndex, 0, 1)
        Keys.onDeletePressed: root.removeAt(zone, rowIndex)
        border.color: activeFocus ? ValoraTheme.accent : ValoraTheme.borderFaint
        showInnerRim: false
        surfaceRadius: ValoraTheme.radiusSmall
        raised: false
        interactive: true
        hovered: dragMouse.containsMouse || activeFocus
        pressed: dragMouse.pressed
        active: beingDragged
        showSheen: false
        ValoraHint {
            visible: (row.activeFocus || dragMouse.containsMouse) && root.sideBySide && !root.dragging
            text: row.Accessible.name + " · " + ValoraBarModuleRegistry.description(row.moduleId)
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 9
            anchors.rightMargin: 7
            spacing: 8

            ValoraIcon {
                visible: !root.sideBySide || row.width > 224
                text: "drag_indicator"
                iconSize: 16
                color: ValoraTheme.textMuted
            }

            ValoraIcon {
                text: ValoraBarModuleRegistry.definition(row.moduleId)?.icon ?? "widgets"
                iconSize: 16
                color: ValoraTheme.accent
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                Text {
                    Layout.fillWidth: true
                    text: ValoraBarModuleRegistry.label(row.moduleId)
                    color: ValoraTheme.text
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    visible: !root.sideBySide
                    text: ValoraBarModuleRegistry.description(row.moduleId)
                    color: ValoraTheme.textMuted
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: ValoraTheme.typeLabel
                    elide: Text.ElideRight
                }
            }

            ValoraIconButton {
                buttonSize: 28
                iconSize: 13
                icon: "close"
                enabled: root.moduleCount > 1
                Accessible.name: qsTr("Remove %1").arg(ValoraBarModuleRegistry.label(row.moduleId))
                transparentIdle: true
                showSheen: false
                onClicked: root.removeAt(row.zone, row.rowIndex)
            }
        }

        MouseArea {
            id: dragMouse
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                bottom: parent.bottom
                rightMargin: 38
            }
            hoverEnabled: true
            cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            drag.target: dragPreview
            drag.axis: Drag.XAndYAxis
            onPressed: mouse => {
                row.forceActiveFocus(Qt.MouseFocusReason)
                root.arm(dragMouse, mouse, row.zone, row.rowIndex, row.moduleId)
            }
            onReleased: root.release()
            onCanceled: root.endDrag()
        }
    }

    component AvailableChip: ValoraSurface {
        id: chip

        required property string moduleId

        readonly property bool beingDragged: root.dragging
            && root.dragInfo.zone === root.availableZone
            && root.dragInfo.id === chip.moduleId

        implicitWidth: chipRow.implicitWidth + 18
        implicitHeight: 34
        surfaceRadius: ValoraTheme.radiusSmall
        raised: false
        interactive: true
        hovered: chipMouse.containsMouse || activeFocus
        pressed: chipMouse.pressed
        active: beingDragged
        showSheen: false
        objectName: "add-" + moduleId
        activeFocusOnTab: true
        border.color: activeFocus ? ValoraTheme.accent : ValoraTheme.borderFaint
        Accessible.role: Accessible.Button
        Accessible.name: qsTr("Add %1").arg(ValoraBarModuleRegistry.label(moduleId))
        Accessible.description: ValoraBarModuleRegistry.description(moduleId)
        Accessible.onPressAction: add()
        Keys.onSpacePressed: add()
        Keys.onReturnPressed: add()
        Keys.onEnterPressed: add()
        function add(): void {
            root.addModule(moduleId, ValoraBarModuleRegistry.preferredZone(moduleId), -1)
        }

        RowLayout {
            id: chipRow
            anchors.centerIn: parent
            spacing: 6

            ValoraIcon {
                text: ValoraBarModuleRegistry.definition(chip.moduleId)?.icon ?? "widgets"
                iconSize: 14
                color: ValoraTheme.accent
            }

            Text {
                text: ValoraBarModuleRegistry.label(chip.moduleId)
                color: ValoraTheme.textMuted
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeLabel
                font.weight: Font.Medium
            }
        }

        MouseArea {
            id: chipMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            drag.target: dragPreview
            drag.axis: Drag.XAndYAxis
            onPressed: mouse => root.arm(chipMouse, mouse, root.availableZone, -1, chip.moduleId)
            onReleased: root.release()
            onCanceled: root.endDrag()
        }
    }
}
