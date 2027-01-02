pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.modules.valora.config

// Edit the actual desktop at a reduced scale. Keep the catalog and its
// controls outside the canvas transform, with no second shell or write path.
Item {
    id: root

    // This QML file is loaded only while the on-desktop editor is active.
    property bool editing: true
    property string monitorName: ""
    property var initial: ({})
    readonly property int gridStep: 32
    property bool gridVisible: false
    property Item canvas: null
    property var geometry: ({ stacked: false, panelX: 0, panelY: 0, panelWidth: 0, panelHeight: 0 })
    readonly property alias catalogPanel: panel
    readonly property alias catalogView: catalog
    readonly property bool compact: geometry.stacked
    readonly property bool compactControls: compact || panel.height < 210
    readonly property bool condensedHeader: panel.height < 145
    // Keep every toolbar action inside the visible panel even with a sidebar
    // on a short output. Narrow stacked panels combine Done with the toolbar.
    readonly property int actionSize: compactControls
        ? Math.max(24, Math.min(34, Math.floor((panel.width - 18 - (condensedHeader ? 24 : 20))
            / (condensedHeader ? 7 : 6)))) : 34

    // Only this loader owns the history. Leave the persisted layout and
    // Settings' existing single-control undo format unchanged.
    property var past: []
    property var future: []
    readonly property bool busy: selectedItem?.editingInteraction ?? false
    onMonitorNameChanged: clearHistory()

    function clearHistory(): void {
        past = []
        future = []
    }

    function snapshot(field: string): string {
        const value = field.startsWith("drop:") ? {
            layout: ValoraConfig.desktopWidgetFreeLayouts[monitorName] ?? null,
            enabled: Boolean(ValoraConfig[field.slice(5)])
        } : field === "layout" ? ValoraConfig.desktopWidgetFreeLayouts[monitorName] : ValoraConfig[field]
        return JSON.stringify(value ?? null)
    }

    function capture(field: string, operation: var): void {
        const before = snapshot(field)
        const widget = currentId
        operation()
        const after = snapshot(field)
        if (before === after) return
        past = past.slice(-31).concat([{ field, before, after, widget, nextWidget: currentId }])
        future = []
    }

    function step(redo: bool): void {
        const stack = redo ? future : past
        if (!editing || !monitorName || busy || !stack.length) return
        const action = stack[stack.length - 1]
        // A config reload, another editor or hotplug must never be undone
        // using a snapshot from this session.
        if (snapshot(action.field) !== (redo ? action.before : action.after)) {
            clearHistory()
            return
        }
        const value = JSON.parse(redo ? action.after : action.before)
        if (action.field === "layout" || action.field.startsWith("drop:")) {
            const drop = action.field.startsWith("drop:")
            const layout = drop ? value.layout : value
            const layouts = Object.assign({}, ValoraConfig.desktopWidgetFreeLayouts)
            if (layout === null) delete layouts[monitorName]
            else layouts[monitorName] = layout
            ValoraConfig.desktopWidgetFreeLayouts = layouts
            if (drop) ValoraConfig[action.field.slice(5)] = value.enabled
        } else {
            ValoraConfig[action.field] = value
        }
        ValoraState.desktopWidgetEditWidgetId = redo ? action.nextWidget : action.widget
        past = redo ? past.concat([action]) : past.slice(0, -1)
        future = redo ? future.slice(0, -1) : future.concat([action])
    }

    function place(x: real, y: real, size: real): void {
        capture("layout", () => ValoraConfig.setDesktopWidgetPlacement(
            monitorName, currentId, x, y, size, root.initial))
    }

    function toggleWidget(widget: var, enabled: bool): void {
        if (!widget) return
        capture(widget.key, () => {
            ValoraConfig[widget.key] = enabled
            ValoraState.desktopWidgetEditWidgetId = enabled ? widget.id : ""
        })
    }

    // The catalog drag grip drops onto the actual full-size canvas. A single
    // history entry owns both activation and position, including hidden faces.
    property var draggedWidget: null
    property point dragPoint: Qt.point(0, 0)
    function dropWidget(widget: var, point: point): void {
        if (!widget || !canvas || busy) return
        const local = canvas.mapFromItem(root, point.x, point.y)
        if (local.x < 0 || local.y < 0 || local.x > canvas.width || local.y > canvas.height) return
        capture("drop:" + widget.key, () => {
            ValoraConfig[widget.key] = true
            ValoraState.desktopWidgetEditWidgetId = widget.id
            const p = ValoraConfig.desktopWidgetPlacement(monitorName, widget.id, root.initial)
            const item = selectedItem
            const zoom = (p?.size ?? 1) * ValoraConfig.desktopWidgetsScale
            const w = item?.width ?? widget.freeWidth
            const h = item?.height > 0 ? item.height : widget.freeHeight
            const spanX = Math.max(1, canvas.width - w * zoom)
            const spanY = Math.max(1, canvas.height - h * zoom)
            const placeX = Math.max(0, Math.min(spanX, local.x - w * zoom / 2))
            const placeY = Math.max(0, Math.min(spanY, local.y - h * zoom / 2))
            const snapX = gridVisible ? Math.min(spanX, Math.round(placeX / gridStep) * gridStep) : placeX
            const snapY = gridVisible ? Math.min(spanY, Math.round(placeY / gridStep) * gridStep) : placeY
            ValoraConfig.setDesktopWidgetPlacement(monitorName, widget.id, snapX / spanX, snapY / spanY, p?.size ?? 1, root.initial)
        })
    }

    function handleKey(event: var): void {
        if (event.matches(StandardKey.Undo) || event.matches(StandardKey.Redo)
                || (event.modifiers === Qt.ControlModifier && event.key === Qt.Key_Y)) {
            step(!event.matches(StandardKey.Undo))
            event.accepted = true
            return
        }
        if (busy || !selectedItem || !placement || (event.modifiers & ~Qt.ShiftModifier))
            return
        const dx = Number(event.key === Qt.Key_Right) - Number(event.key === Qt.Key_Left)
        const dy = Number(event.key === Qt.Key_Down) - Number(event.key === Qt.Key_Up)
        if (!dx && !dy) return
        const n = gridVisible ? gridStep : (event.modifiers & Qt.ShiftModifier) ? 10 : 1
        place(placement.x + dx * n / Math.max(1, selectedItem.travelX),
              placement.y + dy * n / Math.max(1, selectedItem.travelY), placement.size)
        event.accepted = true
    }

    signal doneRequested()

    visible: editing

    property Item selectedItem: null
    readonly property string currentId: ValoraState.desktopWidgetEditWidgetId
    readonly property var definition: ValoraDesktopWidgetRegistry.definition(currentId)
    readonly property bool canStyle: ["clock", "context", "system"].includes(currentId)
    readonly property var placement: ValoraConfig.desktopWidgetPlacement(monitorName, currentId, root.initial)
    readonly property bool hasSelection: !!selectedItem && !!definition && !!placement
        && Boolean(ValoraConfig[definition.key])

    function resizeBy(delta) {
        const p = placement
        if (p) place(p.x, p.y, p.size + delta)
    }

    function cycleStyle(): void {
        const styles = ValoraDesktopWidgetRegistry.faceStyles.map(face => face.key)
        const i = styles.indexOf(ValoraConfig.desktopWidgetStyle(currentId))
        capture("desktopWidgetStyles", () => ValoraConfig.setDesktopWidgetStyle(currentId, styles[(i + 1) % styles.length]))
    }

    function resetSelected(): void {
        const p = initial?.[currentId]
        if (p) place(p.x, p.y, p.size)
    }

    // Use the *same current transform*, not the final animation target.
    // The grid and alignment lines thus stay on the actual desktop.
    Item {
        id: guides
        x: root.canvas?.x ?? 0
        y: root.canvas?.y ?? 0
        width: root.canvas?.width ?? root.width
        height: root.canvas?.height ?? root.height
        scale: root.canvas?.scale ?? 1
        transformOrigin: Item.TopLeft
        Repeater {
            model: !root.gridVisible ? 0 : Math.max(0, Math.ceil(guides.width / root.gridStep) - 1)
            delegate: Rectangle {
                required property int index
                x: (index + 1) * root.gridStep
                width: 1
                height: parent.height
                color: ValoraTheme.accent
                opacity: 0.22
            }
        }
        Repeater {
            model: !root.gridVisible ? 0 : Math.max(0, Math.ceil(guides.height / root.gridStep) - 1)
            delegate: Rectangle {
                required property int index
                y: (index + 1) * root.gridStep
                width: parent.width
                height: 1
                color: ValoraTheme.accent
                opacity: 0.22
            }
        }
        Rectangle {
            visible: root.busy && (root.selectedItem?.centeredX ?? false)
            x: Math.floor(parent.width / 2)
            width: 1; height: parent.height
            color: ValoraTheme.accent
        }
        Rectangle {
            visible: root.busy && (root.selectedItem?.centeredY ?? false)
            y: Math.floor(parent.height / 2)
            width: parent.width; height: 1
            color: ValoraTheme.accent
        }
        // An open, quiet frame distinguishes the real desk from the editor.
        Rectangle {
            anchors.fill: parent
            color: "transparent"
            border.width: 2
            border.color: ValoraTheme.borderStrong
            radius: 3
        }
    }

    Rectangle {
        id: panel
        objectName: "desktopWidgetCatalog"
        x: root.geometry.panelX
        y: root.geometry.panelY
        width: root.geometry.panelWidth
        height: root.geometry.panelHeight
        color: ValoraTheme.background
        radius: 18
        border.color: ValoraTheme.borderStrong
        clip: true
        property real reveal: 0
        opacity: reveal
        Component.onCompleted: reveal = 1
        Behavior on reveal {
            enabled: ValoraMotion.panelMotionEnabled
            NumberAnimation { duration: ValoraMotion.panelEnterDuration; easing.type: ValoraMotion.easeEnter }
        }
        // Consume blank panel clicks rather than passing them to a widget.
        MouseArea { anchors.fill: parent }

        RowLayout {
            id: header
            visible: !root.condensedHeader
            anchors { top: parent.top; left: parent.left; right: parent.right; margins: 10 }
            height: 36
            spacing: 7
            ValoraIcon { text: "widgets"; iconSize: 20; color: ValoraTheme.accent }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Text {
                    Layout.fillWidth: true
                    text: qsTr("Widgets")
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: 17
                    font.weight: Font.DemiBold
                    color: ValoraTheme.text
                    elide: Text.ElideRight
                }
                Text {
                    Layout.fillWidth: true
                    text: root.monitorName
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: 11
                    color: ValoraTheme.textMuted
                    elide: Text.ElideRight
                }
            }
            Action { icon: "check"; label: qsTr("Done"); emphasized: true; showLabel: panel.width > 270; onTriggered: root.doneRequested() }
        }

        ListView {
            id: catalog
            objectName: "desktopWidgetCatalogList"
            anchors { top: header.visible ? header.bottom : parent.top; left: parent.left; right: parent.right; margins: 9 }
            height: Math.max(0, footer.y - y - 9)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            orientation: root.compact ? ListView.Horizontal : ListView.Vertical
            spacing: 7
            cacheBuffer: 0
            model: ValoraDesktopWidgetRegistry.definitions()
            delegate: Rectangle {
                id: card
                required property var modelData
                readonly property bool selected: root.currentId === modelData.id
                readonly property bool present: Boolean(ValoraConfig[modelData.key])
                width: root.compact ? 142 : catalog.width
                height: Math.max(1, root.compact ? catalog.height : Math.min(110, catalog.height))
                radius: 12
                color: selected ? ValoraTheme.accentSoft : hover.containsMouse ? ValoraTheme.surfaceHover : ValoraTheme.surfaceRaised
                border.color: selected || activeFocus ? ValoraTheme.accent : ValoraTheme.borderFaint
                activeFocusOnTab: true
                Accessible.role: Accessible.Button
                Accessible.name: modelData.title
                Accessible.description: modelData.detail
                function selectWidget(): void {
                    if (!root.busy) root.toggleWidget(modelData, true)
                }
                function reveal(): void {
                    if (activeFocus) catalog.positionViewAtIndex(index, ListView.Contain)
                }
                required property int index
                onActiveFocusChanged: reveal()
                Accessible.onPressAction: selectWidget()
                Keys.onReturnPressed: selectWidget()
                Keys.onSpacePressed: selectWidget()

                Item {
                    id: miniature
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 6 }
                    height: Math.max(0, parent.height - 34)
                    clip: true
                    // Retain only visible catalog faces. They share actual widget
                    // components and palette; no write, click or background scan.
                    Loader {
                        id: previewLoader
                        anchors.fill: parent
                        active: miniature.height >= 25 && (root.compact
                            ? card.x + card.width > catalog.contentX && card.x < catalog.contentX + catalog.width
                            : card.y + card.height > catalog.contentY && card.y < catalog.contentY + catalog.height)
                        sourceComponent: Item {
                            ValoraDesktopWidgetHost {
                                id: face
                                widgetId: card.modelData.id
                                preview: true
                                enabled: false
                                reserveSpace: true
                                compact: true
                                width: card.modelData.freeWidth
                                height: implicitHeight
                                scale: Math.min(miniature.width / Math.max(1, width), miniature.height / Math.max(1, height), 1)
                                anchors.centerIn: parent
                            }
                            ValoraIcon {
                                anchors.centerIn: parent
                                visible: face.height <= 0
                                text: card.modelData.icon
                                iconSize: 24
                                color: ValoraTheme.textMuted
                            }
                        }
                    }
                    ValoraIcon {
                        anchors.centerIn: parent
                        visible: !previewLoader.active
                        text: card.modelData.icon
                        iconSize: 22
                        color: ValoraTheme.textMuted
                    }
                }
                RowLayout {
                    anchors { bottom: parent.bottom; left: parent.left; right: parent.right; margins: 8 }
                    height: 22
                    spacing: 6
                    Text {
                        Layout.fillWidth: true
                        text: card.modelData.title
                        font.family: ValoraTheme.interfaceFont
                        font.pixelSize: 12
                        color: ValoraTheme.text
                        elide: Text.ElideRight
                    }
                    ValoraIcon { text: card.present ? "check_circle" : "add_circle"; iconSize: 18; color: card.present ? ValoraTheme.accent : ValoraTheme.textMuted }
                }
                MouseArea {
                    id: hover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: card.selectWidget()
                }
                Rectangle {
                    anchors { right: parent.right; top: parent.top; margins: 6 }
                    width: 28; height: 28; radius: 8
                    color: ValoraTheme.surfaceDeep
                    ValoraIcon { anchors.centerIn: parent; text: "drag_indicator"; iconSize: 17; color: ValoraTheme.textMuted }
                    MouseArea {
                        anchors.fill: parent
                        preventStealing: true
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        onPressed: mouse => {
                            root.draggedWidget = card.modelData
                            root.dragPoint = mapToItem(root, mouse.x, mouse.y)
                        }
                        onPositionChanged: mouse => {
                            if (pressed) root.dragPoint = mapToItem(root, mouse.x, mouse.y)
                        }
                        onReleased: mouse => {
                            const point = mapToItem(root, mouse.x, mouse.y)
                            root.dropWidget(card.modelData, point)
                            root.draggedWidget = null
                        }
                        onCanceled: root.draggedWidget = null
                    }
                }
            }
        }

        ColumnLayout {
            id: footer
            objectName: "desktopWidgetCatalogFooter"
            anchors { bottom: parent.bottom; left: parent.left; right: parent.right; margins: 9 }
            spacing: 3
            enabled: !root.busy
            // Dock the inspector with the catalog, rather than over a widget.
            RowLayout {
                Layout.fillWidth: true
                visible: root.hasSelection && !root.compactControls
                spacing: 3
                Action { icon: "remove"; label: qsTr("Smaller"); enabled: root.placement?.size > 0.65; onTriggered: root.resizeBy(-0.05) }
                Text {
                    Layout.fillWidth: true
                    text: Math.round((root.placement?.size ?? 1) * 100) + "%"
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: 12
                    color: ValoraTheme.text
                    horizontalAlignment: Text.AlignHCenter
                }
                Action { icon: "add"; label: qsTr("Larger"); enabled: root.placement?.size < 1.4; onTriggered: root.resizeBy(0.05) }
                Action {
                    visible: root.canStyle
                    icon: "palette"; label: qsTr("Style")
                    onTriggered: root.cycleStyle()
                }
                Action {
                    icon: "restart_alt"; label: qsTr("Reset")
                    onTriggered: root.resetSelected()
                }
                Action { icon: "visibility_off"; label: qsTr("Hide"); onTriggered: root.toggleWidget(root.definition, false) }
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 4
                Action { icon: "undo"; label: qsTr("Undo"); enabled: root.past.length > 0 && !root.busy; onTriggered: root.step(false) }
                Action { icon: "redo"; label: qsTr("Redo"); enabled: root.future.length > 0 && !root.busy; onTriggered: root.step(true) }
                Action { icon: "grid_on"; label: qsTr("Grid"); emphasized: root.gridVisible; onTriggered: root.gridVisible = !root.gridVisible }
                Item { Layout.fillWidth: true }
                Action {
                    visible: root.compactControls && root.hasSelection && root.canStyle
                    icon: "palette"; label: qsTr("Style")
                    onTriggered: root.cycleStyle()
                }
                Action {
                    visible: root.compactControls && root.hasSelection
                    icon: "restart_alt"; label: qsTr("Reset")
                    onTriggered: root.resetSelected()
                }
                Action {
                    visible: root.compactControls && root.hasSelection
                    icon: "visibility_off"; label: qsTr("Hide")
                    onTriggered: root.toggleWidget(root.definition, false)
                }
                Action {
                    visible: root.condensedHeader
                    icon: "check"; label: qsTr("Done"); emphasized: true
                    onTriggered: root.doneRequested()
                }
                Text {
                    visible: !root.compactControls
                    text: qsTr("Live preview")
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: 11
                    color: ValoraTheme.textMuted
                }
            }
        }
    }

    Rectangle {
        z: 2
        visible: root.draggedWidget !== null
        x: root.dragPoint.x + 12
        y: root.dragPoint.y + 12
        width: dragLabel.implicitWidth + 24
        height: 34
        color: ValoraTheme.background
        radius: 10
        border.color: ValoraTheme.accent
        Text {
            id: dragLabel
            anchors.centerIn: parent
            text: root.draggedWidget?.title ?? ""
            font.family: ValoraTheme.interfaceFont
            color: ValoraTheme.text
            font.pixelSize: 12
        }
    }

    component Action: Rectangle {
        id: action
        objectName: "desktopWidgetCatalogAction"
        required property string icon
        required property string label
        property bool showLabel: false
        property bool emphasized: false
        signal triggered()
        implicitHeight: root.actionSize
        implicitWidth: showLabel ? line.implicitWidth + 24 : root.actionSize
        height: implicitHeight
        width: implicitWidth
        radius: 11
        opacity: enabled ? 1 : 0.36
        activeFocusOnTab: true
        Accessible.name: label
        Accessible.role: Accessible.Button
        Accessible.onPressAction: triggered()
        Keys.onSpacePressed: triggered()
        Keys.onReturnPressed: triggered()
        color: emphasized ? ValoraTheme.accent : hit.containsMouse || activeFocus ? ValoraTheme.surfaceHover : "transparent"
        Row {
            id: line
            anchors.centerIn: parent
            spacing: 6
            ValoraIcon {
                text: action.icon
                iconSize: 17
                color: action.emphasized ? ValoraTheme.onAccent : ValoraTheme.textMuted
            }
            Text {
                visible: action.showLabel
                text: action.label
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: 13
                color: action.emphasized ? ValoraTheme.onAccent : ValoraTheme.text
            }
        }
        MouseArea {
            id: hit
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: action.triggered()
        }
        Rectangle {
            visible: !action.showLabel && hit.containsMouse
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.top
            anchors.bottomMargin: 10
            width: caption.implicitWidth + 18
            height: 28
            color: ValoraTheme.background
            radius: 9
            Text { id: caption; anchors.centerIn: parent; text: action.label; color: ValoraTheme.text; font.family: ValoraTheme.interfaceFont; font.pixelSize: 12 }
        }
    }
}
