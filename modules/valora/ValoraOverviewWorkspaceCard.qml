pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Wayland
import qs.modules.valora.services

ValoraSurface {
    id: root

    required property int workspaceId
    objectName: "overviewWorkspace-" + workspaceId
    property var workspaceObject: null
    property int cardIndex: -1
    property bool activeWorkspace: false
    property bool selected: false
    property string shortcutLabel: ""
    property bool presented: false
    property bool revealed: false
    property bool previewEnabled: false
    property bool overviewDragging: false
    property Item dragCanvas: null
    property int windowPage: 0
    readonly property int contentInset: width < 200 ? 9 : 12
    readonly property int pagerHeight: width < 160 ? 22 : 26
    readonly property int rowGap: Math.max(0, ValoraTheme.spacingSmall - 1)
    // Keep the existing 4-row density. A short card reserves room for the
    // pager before choosing its row capacity, rather than clipping a row or
    // growing the entire grid when the workspace contains many windows.
    function rowsFit(withPager: bool): int {
        const available = height - 2 * contentInset - 36 - 1 - (withPager ? 18 + pagerHeight : 12)
        return Math.max(1, Math.min(4, Math.floor((available + rowGap) / (34 + rowGap))))
    }
    readonly property int pageSize: windows.length <= rowsFit(false) ? rowsFit(false) : rowsFit(true)
    readonly property int windowPageCount: Math.max(1, Math.ceil(windows.length / pageSize))
    readonly property int firstWindowIndex: Math.min(windowPage, windowPageCount - 1) * pageSize
    readonly property var pageWindows: windows.slice(firstWindowIndex, firstWindowIndex + pageSize)
    readonly property bool pageOverflow: windowPageCount > 1
    onWindowPageCountChanged: windowPage = Math.max(0, Math.min(windowPageCount - 1, windowPage))
    onWorkspaceIdChanged: windowPage = 0

    function stepWindowPage(delta: int): void {
        if (!root.presented || root.overviewDragging || !root.pageOverflow)
            return
        const next = Math.max(0, Math.min(root.windowPageCount - 1, root.windowPage + delta))
        if (next === root.windowPage)
            return
        // The focused row may be destroyed on the next page. Return focus to
        // the same card first, so Tab enters the new rows and Enter still opens
        // the selected workspace. Do not select or recapture another card.
        root.forceActiveFocus(Qt.ShortcutFocusReason)
        root.windowPage = next
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown) {
            root.stepWindowPage(event.key === Qt.Key_PageUp ? -1 : 1)
            event.accepted = true
        }
    }
    readonly property var previewWindow: root.focusedWindow
        ?? root.windows.find(window => Boolean(window?.wayland)) ?? null

    onPresentedChanged: {
        if (presented)
            Qt.callLater(() => { if (root.presented) root.revealed = true })
        else {
            revealed = false
            windowPage = 0
        }
    }
    Component.onCompleted: {
        if (presented)
            Qt.callLater(() => { if (root.presented) root.revealed = true })
    }
    readonly property var windows: root.workspaceObject?.toplevels?.values ?? []
    readonly property bool urgent: root.windows.some(toplevel => Boolean(toplevel?.urgent))
    readonly property var focusedWindow: root.windows.find(toplevel => Boolean(toplevel?.activated)) ?? null
    readonly property string focusedTitle: String(root.focusedWindow?.title ?? "")
    // Named Hyprland workspaces are shown without changing the normal
    // numeric workspace layout or requiring another settings database.
    readonly property string workspaceName: {
        const name = String(root.workspaceObject?.name ?? "").trim()
        return name.length > 0 && name !== String(root.workspaceId) ? name : ""
    }

    signal hoveredIndex(int index)
    signal focusedIndex(int index)
    signal workspaceActivated(int workspaceId)
    signal windowActivated(var toplevel)
    signal windowDropped(var toplevel, int workspaceId)
    signal windowDragStarted(var toplevel, real x, real y)
    signal windowDragMoved(real x, real y)
    signal windowDragFinished()
    signal windowDragCanceled()

    Layout.fillWidth: true
    Layout.fillHeight: true
    Layout.minimumWidth: 0
    Layout.preferredWidth: 1
    Layout.preferredHeight: 102 + Math.min(4, root.windows.length) * 42
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Workspace %1").arg(workspaceId) + " · " + qsTr("%1 windows").arg(windows.length)
    Accessible.onPressAction: workspaceActivated(workspaceId)
    opacity: root.revealed ? 1 : 0
    transform: Translate {
        y: root.revealed || !ValoraMotion.transformMotionEnabled
            || ValoraPerformance.gameModeActive ? 0 : 12
        Behavior on y {
            enabled: ValoraMotion.transformMotionEnabled && !ValoraPerformance.gameModeActive
            NumberAnimation { duration: ValoraMotion.standard; easing.type: ValoraMotion.easeEmphasized }
        }
    }
    Behavior on opacity {
        enabled: ValoraMotion.enabled && !ValoraPerformance.gameModeActive
        SequentialAnimation {
            PauseAnimation {
                duration: root.revealed ? Math.min(4, Math.max(0, root.cardIndex)) * ValoraMotion.staggerStep : 0
            }
            NumberAnimation { duration: ValoraMotion.standard; easing.type: ValoraMotion.easeStandard }
        }
    }
    surfaceRadius: ValoraTheme.radiusLarge
    raised: false
    active: root.activeWorkspace || root.selected || root.urgent
    hovered: workspaceMouse.containsMouse || activeFocus
    pressed: workspaceMouse.pressed
    interactive: true
    showSheen: false
    showInnerRim: root.activeWorkspace || root.urgent
    hoverScale: 1
    pressedScale: 1
    activeFocusOnTab: true
    idleColor: ValoraTheme.surfaceDeep
    hoverColor: ValoraTheme.surfaceRaised
    pressedColor: ValoraTheme.surfacePressed
    activeColor: root.urgent
        ? Qt.rgba(ValoraTheme.critical.r, ValoraTheme.critical.g, ValoraTheme.critical.b, 0.06)
        : root.activeWorkspace
            ? Qt.rgba(ValoraTheme.accent.r, ValoraTheme.accent.g, ValoraTheme.accent.b, 0.08)
            : ValoraTheme.surfaceRaised
    idleBorderColor: ValoraTheme.borderFaint
    hoverBorderColor: ValoraTheme.borderStrong
    pressedBorderColor: ValoraTheme.borderStrong
    activeBorderColor: root.urgent
        ? ValoraTheme.critical
        : root.selected ? ValoraTheme.accent : ValoraTheme.accentBorder
    showStateRail: root.activeWorkspace || root.urgent || root.selected
    stateRailColor: root.urgent ? ValoraTheme.critical : ValoraTheme.accent
    stateRailOpacity: root.urgent || root.activeWorkspace ? 1 : 0.46
    stateRailWidth: 3
    stateRailLength: Math.max(30, height - 2 * ValoraTheme.panelPadding)

    ColumnLayout {
        z: 1
        anchors.fill: parent
        anchors.margins: root.contentInset
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredHeight: 36
            spacing: ValoraTheme.spacingSmall + 2

            Text {
                text: String(root.workspaceId).padStart(2, "0")
                color: root.urgent ? ValoraTheme.critical
                    : root.activeWorkspace || root.selected ? ValoraTheme.accent : ValoraTheme.text
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: root.width < 190 ? 18 : 23
                font.weight: Font.Medium
                font.letterSpacing: -0.7

                Behavior on color { ColorAnimation { duration: ValoraMotion.micro } }
            }

            Rectangle {
                width: 1
                height: 28
                color: ValoraTheme.borderFaint
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: Math.max(1, ValoraTheme.spacingTiny - 2)

                Text {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    textFormat: Text.PlainText
                    text: root.workspaceName.length > 0
                        ? root.workspaceName
                        : root.focusedTitle.length > 0
                            ? root.focusedTitle
                            : (root.activeWorkspace ? qsTr("Active") : root.windows.length ? qsTr("Workspace %1").arg(root.workspaceId) : qsTr("Empty workspace"))
                    color: root.workspaceName.length > 0 || root.focusedTitle.length > 0 || root.selected
                        ? ValoraTheme.text : ValoraTheme.textFaint
                    font.pixelSize: ValoraTheme.typeClock
                    font.family: ValoraTheme.interfaceFont
                    font.weight: root.workspaceName.length > 0 || root.focusedTitle.length > 0 ? Font.DemiBold : Font.Normal
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    elide: Text.ElideRight
                    text: qsTr("%1 windows").arg(root.windows.length)
                    color: root.urgent ? ValoraTheme.critical : ValoraTheme.textFaint
                    font.pixelSize: ValoraTheme.typeLabel
                    font.weight: Font.Medium
                }
            }

            ValoraIcon {
                visible: root.urgent
                // Keep a missing-symbol font's fallback word from inflating
                // the card's minimum width and moving pager hit targets out.
                Layout.preferredWidth: 15
                Layout.minimumWidth: 15
                Layout.maximumWidth: 15
                Layout.preferredHeight: 15
                clip: true
                text: "priority_high"
                iconSize: 15
                fill: 1
                color: ValoraTheme.critical
            }

            ValoraSurface {
                visible: root.shortcutLabel.length > 0 && root.width >= 182 && root.shortcutLabel !== String(root.workspaceId)
                implicitWidth: 24
                implicitHeight: 24
                surfaceRadius: ValoraTheme.radiusTiny
                transparentIdle: !root.selected
                active: root.selected
                showSheen: false
                showInnerRim: false
                idleBorderColor: ValoraTheme.borderFaint
                activeBorderColor: ValoraTheme.accentBorder

                Text {
                    anchors.centerIn: parent
                    text: root.shortcutLabel
                    color: root.selected ? ValoraTheme.accent : ValoraTheme.textFaint
                    font.pixelSize: ValoraTheme.typeLabel
                    font.weight: Font.DemiBold
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: root.urgent ? ValoraTheme.critical : ValoraTheme.borderFaint
            opacity: root.urgent ? 0.38 : 1

            Behavior on color { ColorAnimation { duration: ValoraMotion.micro } }
        }

        Item {
            id: windowViewport
            objectName: "overviewWindowViewport"
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.fillHeight: true
            clip: true

            // Only the selected card captures a single frame. No streaming,
            // CPU polling or GPU buffers remain in hidden/unselected cards.
            Loader {
                id: previewLoader
                objectName: "overviewPreviewLoader"
                anchors.fill: parent
                active: root.previewEnabled && !!root.previewWindow?.wayland
                sourceComponent: ScreencopyView {
                    anchors.fill: parent
                    captureSource: root.previewWindow?.wayland ?? null
                    live: false
                    paintCursor: false
                    opacity: hasContent ? 0.30 : 0
                    Behavior on opacity {
                        enabled: ValoraMotion.enabled && !ValoraPerformance.gameModeActive
                        NumberAnimation { duration: ValoraMotion.standard }
                    }
                }
            }

            ColumnLayout {
                anchors.fill: parent
                spacing: root.rowGap

                Repeater {
                    model: root.pageWindows

                    delegate: ValoraOverviewWindowRow {
                        required property var modelData
                        required property int index
                        objectName: "overviewWindowRow-" + (root.firstWindowIndex + index)
                        toplevel: modelData
                        dragCanvas: root.dragCanvas
                        onWindowDragStarted: (toplevel, x, y) => root.windowDragStarted(toplevel, x, y)
                        onWindowDragMoved: (x, y) => root.windowDragMoved(x, y)
                        onWindowDragFinished: root.windowDragFinished()
                        onWindowDragCanceled: root.windowDragCanceled()
                        onHoveredChanged: {
                            if (hovered)
                                root.hoveredIndex(root.cardIndex)
                        }
                        onActiveFocusChanged: if (activeFocus) root.focusedIndex(root.cardIndex)
                        onActivated: toplevel => root.windowActivated(toplevel)
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: root.windows.length === 0

                    ValoraIcon {
                        anchors.centerIn: parent
                        visible: parent.height >= 22
                        text: "crop_square"
                        iconSize: 21
                        symbolWeight: 320
                        color: ValoraTheme.textFaint
                    }
                }

                Item { Layout.fillHeight: root.windows.length > 0 }
            }
        }

        Item {
            objectName: "overviewPager"
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredHeight: root.pagerHeight
            visible: root.pageOverflow

            // Inactive arrows and the page counter must not click through to
            // the workspace activation area behind the card.
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton }

            RowLayout {
                anchors.fill: parent
                z: 1
                spacing: 4
                ValoraIconButton {
                    objectName: "overviewPreviousPage"
                    buttonSize: root.pagerHeight
                    iconSize: 14
                    icon: "chevron_left"
                    transparentIdle: true
                    showInnerRim: false
                    showSheen: false
                    enabled: root.windowPage > 0 && !root.overviewDragging
                    Accessible.name: qsTr("Previous windows")
                    onActiveFocusChanged: if (activeFocus) root.focusedIndex(root.cardIndex)
                    onClicked: root.stepWindowPage(-1)
                }
                Text {
                    objectName: "overviewPageRange"
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: (root.firstWindowIndex + 1) + "–" + Math.min(root.windows.length, root.firstWindowIndex + root.pageSize) + "/" + root.windows.length
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    color: ValoraTheme.textMuted
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: ValoraTheme.typeLabel
                    font.weight: Font.DemiBold
                    Accessible.role: Accessible.StaticText
                    Accessible.name: qsTr("Windows %1–%2 of %3").arg(root.firstWindowIndex + 1)
                        .arg(Math.min(root.windows.length, root.firstWindowIndex + root.pageSize)).arg(root.windows.length)
                }
                ValoraIconButton {
                    objectName: "overviewNextPage"
                    buttonSize: root.pagerHeight
                    iconSize: 14
                    icon: "chevron_right"
                    transparentIdle: true
                    showInnerRim: false
                    showSheen: false
                    enabled: root.windowPage + 1 < root.windowPageCount && !root.overviewDragging
                    Accessible.name: qsTr("Next windows")
                    onActiveFocusChanged: if (activeFocus) root.focusedIndex(root.cardIndex)
                    onClicked: root.stepWindowPage(1)
                }
            }
        }
    }

    // Accept drops on the whole workspace card, even when it is empty.
    // Moving is delegated to Overview, which validates the exact window
    // address and target id before dispatching anything to Hyprland.
    DropArea {
        id: dropZone
        anchors.fill: parent
        z: 3
        keys: ["valora-overview-window"]
        onDropped: drop => {
            const dragged = drop.source
            if (dragged?.toplevel && dragged.originWorkspaceId !== root.workspaceId) {
                root.windowDropped(dragged.toplevel, root.workspaceId)
                drop.accept(Qt.MoveAction)
            }
        }
    }

    Rectangle {
        z: 2
        anchors.fill: parent
        radius: root.surfaceRadius
        color: "transparent"
        border.width: 2
        border.color: ValoraTheme.accent
        visible: dropZone.containsDrag
            && dropZone.drag.source?.originWorkspaceId !== root.workspaceId
        opacity: 0.8
    }

    MouseArea {
        id: workspaceMouse
        anchors.fill: parent
        z: 0
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton
        onPressed: root.forceActiveFocus()
        onEntered: root.hoveredIndex(root.cardIndex)
        onClicked: root.workspaceActivated(root.workspaceId)
    }
}
