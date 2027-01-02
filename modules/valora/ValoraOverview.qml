pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

import qs.modules.valora.config
import qs.modules.valora.services

Scope {
    id: root

    property int selectedIndex: 0
    property var draggedWindow: null
    property bool dragging: false

    readonly property var focusedScreen: Quickshell.screens.find(screen => screen.name === Hyprland.focusedMonitor?.name)
        ?? Quickshell.screens[0]
    ValoraOverviewGroup { id: group }
    readonly property int activeWorkspaceId: group.activeWorkspaceId
    readonly property int workspaceCount: group.workspaceCount
    readonly property int columns: group.columns
    readonly property int groupStart: group.groupStart
    readonly property var workspaceIds: group.workspaceIds

    function syncSelection(): void {
        root.selectedIndex = Math.max(0, Math.min(root.workspaceCount - 1, root.activeWorkspaceId - root.groupStart))
    }

    function open(): void {
        root.syncSelection()
        ValoraState.setPrimaryOpen("overview", true)
    }

    function close(): void {
        ValoraState.setPrimaryOpen("overview", false)
    }

    function toggle(): void {
        ValoraState.togglePrimary("overview")
    }

    function activateWorkspace(workspaceId: int): void {
        root.close()
        const workspace = group.workspaceForId(workspaceId)
        if (workspace) {
            workspace.activate()
            return
        }

        if (Hyprland.usingLua)
            Hyprland.dispatch(`hl.dsp.focus({ workspace = "${workspaceId}" })`)
        else
            Hyprland.dispatch("workspace " + workspaceId)
    }

    function activateWindow(toplevel): void {
        if (!toplevel?.wayland)
            return
        root.close()
        toplevel.wayland.activate()
    }

    // Target a validated compositor address, never an implicitly focused window.
    function moveWindowToWorkspace(toplevel, workspaceId: int): void {
        if (!toplevel || workspaceId < 1 || workspaceId > 100)
            return
        if (Number(toplevel?.workspace?.id ?? 0) === workspaceId)
            return
        const address = String(toplevel?.address ?? "").replace(/^0x/i, "")
        if (!/^[0-9a-fA-F]+$/.test(address))
            return
        const selector = "address:0x" + address
        if (Hyprland.usingLua)
            Hyprland.dispatch('hl.dsp.window.move({ window = "' + selector
                + '", workspace = "' + workspaceId + '", follow = false })')
        else
            Hyprland.dispatch("movetoworkspacesilent " + workspaceId + "," + selector)
    }

    function beginWindowDrag(toplevel, x: real, y: real): void {
        if (!ValoraState.overviewOpen || !toplevel?.wayland || !toplevel?.address)
            return
        root.draggedWindow = toplevel
        dragProxy.toplevel = toplevel
        dragProxy.originWorkspaceId = Number(toplevel?.workspace?.id ?? 0)
        dragProxy.x = x - dragProxy.width / 2
        dragProxy.y = y - dragProxy.height / 2
        root.dragging = true
    }

    function moveWindowDrag(x: real, y: real): void {
        if (!root.dragging)
            return
        dragProxy.x = x - dragProxy.width / 2
        dragProxy.y = y - dragProxy.height / 2
    }

    function finishWindowDrag(): void {
        if (!root.dragging)
            return
        dragProxy.Drag.drop()
        root.dragging = false
        root.draggedWindow = null
        dragProxy.toplevel = null
    }

    function cancelWindowDrag(): void {
        if (root.dragging)
            dragProxy.Drag.cancel()
        root.dragging = false
        root.draggedWindow = null
        dragProxy.toplevel = null
    }

    function activateSelected(): void {
        const index = Math.max(0, Math.min(root.selectedIndex, root.workspaceIds.length - 1))
        root.activateWorkspace(root.workspaceIds[index])
    }

    function activatePosition(position: int): void {
        const index = position === 0 ? 9 : position - 1
        if (index < 0 || index >= root.workspaceIds.length)
            return
        root.selectedIndex = index
        root.activateWorkspace(root.workspaceIds[index])
    }

    function shortcutLabel(index: int): string {
        if (index >= 0 && index < 9)
            return String(index + 1)
        return index === 9 ? "0" : ""
    }

    function moveSelection(dx: int, dy: int): void {
        const row = Math.floor(root.selectedIndex / root.columns)
        const column = root.selectedIndex % root.columns
        const rows = Math.ceil(root.workspaceCount / root.columns)
        const nextRow = Math.max(0, Math.min(rows - 1, row + dy))
        const nextColumn = Math.max(0, Math.min(root.columns - 1, column + dx))
        root.selectedIndex = Math.min(root.workspaceCount - 1, nextRow * root.columns + nextColumn)
        cards.itemAt(root.selectedIndex)?.forceActiveFocus(Qt.ShortcutFocusReason)
        viewport.revealSelected()
    }

    Component.onCompleted: {
        if (ValoraState.overviewOpen)
            root.syncSelection()
    }

    Connections {
        target: ValoraState
        function onOverviewOpenChanged(): void {
            if (ValoraState.overviewOpen) {
                root.syncSelection()
                panelWindow.present()
            } else {
                root.cancelWindowDrag()
                panelWindow.dismissVisual()
            }
        }
    }

    PanelWindow {
        id: panelWindow

        property bool presented: false

        visible: presented && !!root.focusedScreen
        screen: root.focusedScreen
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        exclusiveZone: 0
        WlrLayershell.namespace: "quickshell:valora-overview"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: ValoraState.overviewOpen
            ? WlrKeyboardFocus.Exclusive
            : WlrKeyboardFocus.None

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        function present(): void {
            closeTimer.stop()
            if (!presented)
                overviewPanel.entered = false
            presented = true
            Qt.callLater(() => {
                if (!ValoraState.overviewOpen)
                    return
                overviewPanel.entered = true
                overviewPanel.forceActiveFocus()
                Qt.callLater(viewport.revealSelected)
            })
        }

        function dismissVisual(): void {
            overviewPanel.entered = false
            closeTimer.restart()
        }

        Component.onCompleted: {
            if (ValoraState.overviewOpen)
                present()
        }

        Timer {
            id: closeTimer
            interval: Math.max(1, ValoraMotion.standard)
            repeat: false
            onTriggered: panelWindow.presented = false
        }

        Rectangle {
            anchors.fill: parent
            color: ValoraTheme.dark
                ? Qt.rgba(0.005, 0.008, 0.018, 0.72)
                : Qt.rgba(0.14, 0.13, 0.12, 0.24)
            opacity: overviewPanel.entered ? 1 : 0

            Behavior on opacity {
                enabled: ValoraMotion.enabled && !ValoraPerformance.gameModeActive
                NumberAnimation {
                    duration: overviewPanel.entered
                        ? ValoraMotion.standard : Math.round(ValoraMotion.standard * 0.68)
                    easing.type: overviewPanel.entered ? ValoraMotion.easeEnter : ValoraMotion.easeExit
                }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.close()
            }
        }

        ValoraSurface {
            id: overviewPanel
            objectName: "overviewPanel"
            property bool entered: false

            readonly property bool compact: parent.height < 670 || parent.width < 850
            width: Math.min(parent.width - (compact ? 32 : 80), 1200)
            height: Math.min(parent.height - (compact ? 36 : 92), 760)
            anchors.centerIn: parent
            surfaceRadius: ValoraTheme.radiusHero
            raised: true
            showSheen: true
            idleBorderColor: ValoraTheme.borderStrong
            clip: true
            opacity: entered ? 1 : 0

            transform: Translate {
                y: overviewPanel.entered || !ValoraMotion.transformMotionEnabled
                    || ValoraPerformance.gameModeActive ? 0 : 12
                Behavior on y {
                    enabled: ValoraMotion.transformMotionEnabled && !ValoraPerformance.gameModeActive
                    NumberAnimation { duration: ValoraMotion.standard; easing.type: ValoraMotion.easeEmphasized }
                }
            }

            Behavior on opacity {
                enabled: ValoraMotion.enabled && !ValoraPerformance.gameModeActive
                NumberAnimation {
                    duration: overviewPanel.entered
                        ? ValoraMotion.standard : Math.round(ValoraMotion.standard * 0.68)
                    easing.type: overviewPanel.entered ? ValoraMotion.easeEnter : ValoraMotion.easeExit
                }
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
            }

            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape) {
                    root.close()
                    event.accepted = true
                } else if (root.dragging) {
                    // The drag owns the interaction until release or Escape.
                    event.accepted = true
                } else if (event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown) {
                    cards.itemAt(root.selectedIndex)?.stepWindowPage(event.key === Qt.Key_PageUp ? -1 : 1)
                    event.accepted = true
                } else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
                    root.activatePosition(event.key - Qt.Key_0)
                    event.accepted = true
                } else if (event.key === Qt.Key_0) {
                    root.activatePosition(0)
                    event.accepted = true
                } else if (event.key === Qt.Key_Left) {
                    root.moveSelection(-1, 0)
                    event.accepted = true
                } else if (event.key === Qt.Key_Right) {
                    root.moveSelection(1, 0)
                    event.accepted = true
                } else if (event.key === Qt.Key_Up) {
                    root.moveSelection(0, -1)
                    event.accepted = true
                } else if (event.key === Qt.Key_Down) {
                    root.moveSelection(0, 1)
                    event.accepted = true
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                    root.activateSelected()
                    event.accepted = true
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: overviewPanel.compact ? 14 : ValoraTheme.panelPadding + ValoraTheme.spacingSmall
                spacing: overviewPanel.compact ? 9 : ValoraTheme.spacingLarge

                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: overviewPanel.compact ? 44 : 52
                    Layout.minimumWidth: 0
                    spacing: ValoraTheme.spacing + 2

                    ValoraSurface {
                        Layout.preferredWidth: 38
                        Layout.preferredHeight: 38
                        surfaceRadius: ValoraTheme.radiusLarge
                        active: true
                        raised: false
                        showSheen: false
                        showInnerRim: false

                        ValoraIcon {
                            anchors.centerIn: parent
                            text: "view_cozy"
                            iconSize: 19
                            fill: 1
                            symbolWeight: 550
                            grade: 30
                            color: ValoraTheme.accent
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Math.max(1, ValoraTheme.spacingTiny - 2)

                        Text {
                            text: qsTr("Spaces")
                            color: ValoraTheme.text
                            font.pixelSize: 18
                            font.weight: Font.DemiBold
                            font.letterSpacing: -0.25
                        }

                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: qsTr("Workspaces and open windows")
                            color: ValoraTheme.textFaint
                            font.pixelSize: ValoraTheme.typeLabel
                        }
                    }

                    ValoraSurface {
                        visible: overviewPanel.width >= 580
                        implicitWidth: currentWorkspaceRow.implicitWidth + ValoraTheme.spacingLarge
                        implicitHeight: 30
                        surfaceRadius: ValoraTheme.radiusSmall
                        active: true
                        showSheen: false
                        showInnerRim: false

                        Row {
                            id: currentWorkspaceRow
                            anchors.centerIn: parent
                            spacing: ValoraTheme.spacingSmall

                            Rectangle {
                                width: 6
                                height: 6
                                radius: 3
                                anchors.verticalCenter: parent.verticalCenter
                                color: ValoraTheme.accent
                            }

                            Text {
                                text: qsTr("Workspace %1").arg(root.activeWorkspaceId)
                                color: ValoraTheme.textMuted
                                font.pixelSize: ValoraTheme.typeLabel
                                font.weight: Font.DemiBold
                            }
                        }
                    }

                    ValoraSurface {
                        implicitWidth: groupText.implicitWidth + ValoraTheme.spacingLarge
                        implicitHeight: 30
                        surfaceRadius: ValoraTheme.radiusSmall
                        transparentIdle: true
                        showSheen: false
                        showInnerRim: false

                        Text {
                            id: groupText
                            anchors.centerIn: parent
                            text: qsTr("%1–%2").arg(root.groupStart).arg(root.groupStart + root.workspaceCount - 1)
                            color: ValoraTheme.textFaint
                            font.pixelSize: ValoraTheme.typeLabel
                            font.weight: Font.Medium
                        }
                    }

                    ValoraIconButton {
                        buttonSize: 32
                        iconSize: 16
                        icon: "close"
                        transparentIdle: true
                        showSheen: false
                        hoverScale: 1
                        pressedScale: 1
                        onClicked: root.close()
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: ValoraTheme.borderFaint
                }

                Flickable {
                    id: viewport
                    objectName: "overviewViewport"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 0
                    clip: true
                    contentWidth: width
                    contentHeight: board.height
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                    // A long single-column arrangement can extend past the output.
                    // Keep the keyboard target visible without moving the pointer.
                    property bool positioning: false
                    function revealSelected(): void {
                        const card = cards.itemAt(root.selectedIndex)
                        if (!card || !overviewPanel.entered || height <= 0)
                            return
                        cancelFlick()
                        const top = card.y
                        const bottom = top + card.height
                        positioning = true
                        if (top < contentY || card.height >= height)
                            contentY = top
                        else if (bottom > contentY + height)
                            contentY = bottom - height
                        Qt.callLater(() => viewport.positioning = false)
                    }
                    onHeightChanged: Qt.callLater(revealSelected)

                    Timer {
                        // Scroll a stationary drag at the upper and lower edges.
                        readonly property real pointerY: root.dragging
                            ? dragProxy.y + dragProxy.height / 2 - viewport.y - viewport.parent.y : 0
                        readonly property int direction: pointerY < 28 ? -1 : pointerY > viewport.height - 28 ? 1 : 0
                        running: root.dragging && direction !== 0
                            && (direction < 0 ? !viewport.atYBeginning : !viewport.atYEnd)
                        repeat: true
                        interval: 32
                        onTriggered: viewport.contentY = Math.max(0, Math.min(viewport.contentHeight - viewport.height,
                            viewport.contentY + direction * 13))
                    }

                    GridLayout {
                        id: board
                        width: Math.max(0, viewport.width - (viewport.contentHeight > viewport.height ? 12 : 0))
                        height: Math.max(viewport.height, implicitHeight)
                        columns: root.columns
                        columnSpacing: ValoraTheme.spacing + 1
                        rowSpacing: ValoraTheme.spacing + 1

                        Repeater {
                            id: cards
                            model: root.workspaceIds

                            delegate: ValoraOverviewWorkspaceCard {
                                required property var modelData
                                required property int index

                                workspaceId: Number(modelData)
                                workspaceObject: group.workspaceForId(workspaceId)
                                cardIndex: index
                                shortcutLabel: root.shortcutLabel(index)
                                activeWorkspace: workspaceId === root.activeWorkspaceId
                                selected: index === root.selectedIndex
                                presented: overviewPanel.entered
                                previewEnabled: ValoraState.overviewOpen
                                    && index === root.selectedIndex && !ValoraPerformance.gameModeActive
                                    && y + height > viewport.contentY && y < viewport.contentY + viewport.height
                                dragCanvas: overviewPanel
                                overviewDragging: root.dragging
                                onFocusedIndex: focusedIndex => {
                                    if (!root.dragging) {
                                        root.selectedIndex = focusedIndex
                                        viewport.revealSelected()
                                    }
                                }
                                onActiveFocusChanged: if (activeFocus) {
                                    root.selectedIndex = index
                                    viewport.revealSelected()
                                }
                                onHoveredIndex: hoveredIndex => {
                                    if (!root.dragging && !viewport.positioning)
                                        root.selectedIndex = hoveredIndex
                                }
                                onWorkspaceActivated: workspaceId => root.activateWorkspace(workspaceId)
                                onWindowActivated: toplevel => root.activateWindow(toplevel)
                                onWindowDropped: (toplevel, workspaceId) => root.moveWindowToWorkspace(toplevel, workspaceId)
                                onWindowDragStarted: (toplevel, x, y) => root.beginWindowDrag(toplevel, x, y)
                                onWindowDragMoved: (x, y) => root.moveWindowDrag(x, y)
                                onWindowDragFinished: root.finishWindowDrag()
                                onWindowDragCanceled: root.cancelWindowDrag()
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: ValoraTheme.borderFaint
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30
                    spacing: ValoraTheme.spacing

                    ValoraIcon {
                        text: "keyboard"
                        iconSize: 14
                        color: ValoraTheme.textFaint
                    }

                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: qsTr("PgUp/PgDn windows · Arrows navigate · 1–9/0 opens · Enter opens · Esc closes")
                        color: ValoraTheme.textFaint
                        font.pixelSize: ValoraTheme.typeLabel
                    }

                    ValoraIcon {
                        visible: overviewPanel.width > 800
                        text: "drag_indicator"
                        iconSize: 14
                        color: ValoraTheme.textFaint
                    }

                    Text {
                        visible: overviewPanel.width > 800
                        text: qsTr("Drag windows to move")
                        color: ValoraTheme.textFaint
                        font.pixelSize: ValoraTheme.typeLabel
                    }
                }
            }

        // One drag proxy outside the grid: moving it does not relayout cards.
        ValoraSurface {
            id: dragProxy
            objectName: "overviewDragProxy"
            property var toplevel: null
            property int originWorkspaceId: 0
            z: 500
            visible: root.dragging
            width: 164
            height: 34
            surfaceRadius: ValoraTheme.radiusSmall
            raised: true
            active: true
            showSheen: false
            opacity: 0.94

            Drag.active: root.dragging
            Drag.source: dragProxy
            Drag.keys: ["valora-overview-window"]
            Drag.hotSpot.x: width / 2
            Drag.hotSpot.y: height / 2
            Drag.supportedActions: Qt.MoveAction

            Text {
                anchors.centerIn: parent
                width: parent.width - 18
                textFormat: Text.PlainText
                text: String(dragProxy.toplevel?.title ?? "")
                font.pixelSize: ValoraTheme.typeClock
                font.weight: Font.DemiBold
                color: ValoraTheme.text
                elide: Text.ElideRight
                horizontalAlignment: Text.AlignHCenter
            }
        }
        }
    }
}
