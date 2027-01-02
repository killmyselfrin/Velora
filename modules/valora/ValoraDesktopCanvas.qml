pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

import qs.modules.valora.config
import qs.modules.valora.services
import "ValoraPanelPlacement.js" as Placement

Variants {
    id: root
    model: Quickshell.screens

    component WidgetRegion: Region {
        required property rect bounds
        x: Math.floor(bounds.x)
        y: Math.floor(bounds.y)
        width: bounds.width > 0 ? Math.ceil(bounds.x + bounds.width) - x : 0
        height: bounds.height > 0 ? Math.ceil(bounds.y + bounds.height) - y : 0
    }

    PanelWindow {
        id: desktopWindow
        required property var modelData
        readonly property HyprlandMonitor monitor: Hyprland.monitorFor(modelData)
        // Use the advertised per-workspace fullscreen property (the bar,
        // dock and wallpaper use the same state) rather than scanning windows.
        readonly property bool fullscreenActive: desktopWindow.monitor?.activeWorkspace?.hasFullscreen ?? false
        // Scene policy is temporary, never changes saved widget visibility
        // or layout. An explicit edit action still reveals the canvas.
        readonly property bool sceneWidgetsHidden: ValoraScenes.activePolicy?.widgetPolicy === "hide"
        readonly property bool editingHere: ValoraState.desktopWidgetEditMode
            && ValoraState.desktopWidgetEditScreenName === String(modelData?.name)
        readonly property bool canvasVisible: ValoraConfig.desktopWidgetsEnabled
            && (!sceneWidgetsHidden || editingHere)
            && !ValoraState.screenLocked
            && !ValoraState.wallpaperSelectorOpen
            && !ValoraState.calendarOpen
            && !ValoraState.launcherOpen
            && !(ValoraConfig.wallpaperHideWhenFullscreen && fullscreenActive)
        // A disappearing ShellScreen becomes null before the destruction
        // signal. Retain the identity that owns any unfinished gesture.
        property string editOutput: ""
        readonly property bool editInputEnabled: desktopWidgets.acceptsInput && desktopWidgets.desktopEditActive && !fullscreenActive
            && ValoraState.desktopWidgetEditMode
            && ValoraState.desktopWidgetEditScreenName === String(modelData?.name)

        onFullscreenActiveChanged: {
            if (fullscreenActive && ValoraState.desktopWidgetEditMode
                    && ValoraState.desktopWidgetEditScreenName === String(modelData?.name))
                ValoraState.desktopWidgetEditMode = false
        }

        Component.onDestruction: {
            if (ValoraState.desktopWidgetEditMode
                    && ValoraState.desktopWidgetEditScreenName === editOutput)
                ValoraState.desktopWidgetEditMode = false
        }
        onEditInputEnabledChanged: {
            if (editInputEnabled) {
                editOutput = String(modelData?.name ?? "")
                Qt.callLater(() => {
                    if (!desktopWindow.editInputEnabled)
                        return
                    desktopWidgets.forceActiveFocus()
                })
            } else if (editOutput && ValoraState.desktopWidgetEditMode
                    && ValoraState.desktopWidgetEditScreenName === editOutput) {
                ValoraState.desktopWidgetEditMode = false
                editOutput = ""
            }
        }

        Connections {
            target: ValoraState
            function onScreenLockedChanged(): void {
                if (ValoraState.screenLocked)
                    ValoraState.desktopWidgetEditMode = false
            }
        }

        screen: modelData
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "quickshell:valora-desktop-widgets"
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.keyboardFocus: desktopWindow.editInputEnabled ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        anchors { top: true; bottom: true; left: true; right: true }

        // Keep unoccupied wallpaper click-through. Only existing widget
        // faces receive pointer events (right-click for context actions).
        mask: Region {
            // While editing, the whole desktop accepts drag operations.
            // Leaving edit mode restores the exact original widget-only mask.
            Region {
                x: 0
                y: 0
                width: desktopWindow.editInputEnabled ? desktopWindow.width : 0
                height: desktopWindow.editInputEnabled ? desktopWindow.height : 0
            }
            WidgetRegion { bounds: desktopWidgets.primaryHitRect }
            WidgetRegion { bounds: desktopWidgets.secondaryHitRect }
            WidgetRegion { bounds: desktopWidgets.freeHitRect("clock") }
            WidgetRegion { bounds: desktopWidgets.freeHitRect("context") }
            WidgetRegion { bounds: desktopWidgets.freeHitRect("system") }
            WidgetRegion { bounds: desktopWidgets.freeHitRect("vela") }
            WidgetRegion { bounds: desktopWidgets.freeHitRect("calendar") }
            WidgetRegion { bounds: desktopWidgets.freeHitRect("weather") }
            WidgetRegion { bounds: desktopWidgets.freeHitRect("timer") }
        }

        ValoraDesktopWidgets {
            id: desktopWidgets
            anchors.fill: parent
            screen: desktopWindow.modelData
            shown: desktopWindow.canvasVisible
            // Keep the configured widget state, but stop flight clocks when
            // the wallpaper is behind fullscreen content or primary overlays.
            ambientMotionAllowed: desktopWindow.canvasVisible && !desktopWindow.fullscreenActive
                && !ValoraState.controlCenterOpen && !ValoraState.radioPanelOpen
                && !ValoraState.overlayOpen && !ValoraState.sessionOpen
                && !ValoraState.screenTranslatorOpen && !ValoraState.taskManagerOpen
            sideClearance: {
                if (!ValoraConfig.barVertical || !ValoraState.barOpen)
                    return 0
                const screens = ValoraBarModuleRegistry.selectBarScreens(
                    Quickshell.screens, ValoraConfig.barScreenList, Hyprland.focusedMonitor?.name ?? "")
                if (!screens.some(s => s.name === desktopWindow.modelData?.name))
                    return 0
                const bar = Placement.verticalBar(ValoraConfig.barHeight, ValoraConfig.barSurfaceStyle, ValoraConfig.barEdgeMargin)
                return bar.thickness + bar.gap + 12
            }
        }
    }
}
