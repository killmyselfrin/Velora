pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import qs.modules.valora.config
import qs.modules.valora.services
import "ValoraPanelPlacement.js" as Placement

Scope {
    id: root
    readonly property var focusedScreen: Quickshell.screens.find(screen => screen.name === Hyprland.focusedMonitor?.name)
        ?? Quickshell.screens[0]

    function toggle(): void {
        if (!ValoraState.screenLocked) ValoraState.togglePrimary("calendar")
    }
    function dismiss(): void {
        ValoraState.setPrimaryOpen("calendar", false)
    }

    CompositorGlobalShortcut {
        name: "calendarToggle"
        description: "Toggle Valora calendar"
        onPressed: root.toggle()
    }
    IpcHandler {
        target: "calendar"
        function toggle(): void { root.toggle() }
        function close(): void { root.dismiss() }
    }

    readonly property bool requested: ValoraState.calendarOpen && !ValoraState.screenLocked
    property bool held: false

    onRequestedChanged: {
        if (requested) {
            finishClose.stop()
            held = true
        } else if (held && ValoraMotion.panelMotionEnabled && !ValoraState.screenLocked) {
            finishClose.restart()
        } else {
            held = false
        }
    }

    Timer {
        id: finishClose
        interval: ValoraMotion.panelHoldDuration
        onTriggered: root.held = false
    }

    LazyLoader {
        active: !ValoraState.screenLocked && (root.requested || root.held)
        PanelWindow {
            id: panel
            screen: root.focusedScreen
            onScreenChanged: ValoraFocusGrab.remapLoadedPanel(panel, "calendar")
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.namespace: "quickshell:valora-calendar"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: root.requested ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            mask: Region {
                width: root.requested ? panel.width : 0
                height: root.requested ? panel.height : 0
            }
            readonly property var side: Placement.verticalBar(ValoraConfig.barHeight,
                ValoraConfig.barSurfaceStyle, ValoraConfig.barEdgeMargin)
            readonly property var space: Placement.systemPanel(width, height, ValoraConfig.barVertical,
                ValoraConfig.barRight, ValoraConfig.barBottom, ValoraConfig.barHeight,
                ValoraConfig.barVertical ? side.thickness + side.gap : ValoraConfig.barHeight + 12)

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onClicked: root.dismiss()
            }
            ValoraPanelChrome {
                id: card
                property bool mapped: false
                width: Math.min(panel.space.width, board.implicitWidth)
                height: Math.min(panel.space.height, board.implicitHeight)
                x: Math.round(panel.space.leftMargin + (panel.space.width - width) / 2)
                y: panel.space.bottom ? panel.height - panel.space.bottomMargin - height : panel.space.topMargin
                entered: mapped && root.requested
                enabled: root.requested
                entryOffset: Qt.point(panel.space.enterX, panel.space.enterY)
                transformOrigin: panel.space.bottom ? Item.Bottom : Item.Top
                Component.onCompleted: Qt.callLater(() => card.mapped = true)
                MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
                ValoraDayBoard {
                    id: board
                    anchors.fill: parent
                    focus: root.requested
                    Keys.onEscapePressed: root.dismiss()
                    onSettingsRequested: {
                        root.dismiss()
                        ValoraSettingsRouter.request("weather", "")
                    }
                }
            }
        }
    }
}
