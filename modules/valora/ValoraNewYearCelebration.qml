pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.modules.valora.config
import qs.modules.valora.services

Scope {
    id: root
    readonly property var targetScreen: Quickshell.screens.find(
        screen => screen.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]

    PanelWindow {
        id: window
        visible: ValoraSeasonalEvents.celebrationVisible && !ValoraSeasonalEvents.presentationBlocked
            && !!root.targetScreen
        screen: root.targetScreen
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "quickshell:valora-new-year"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        Loader {
            anchors.fill: parent
            active: window.visible
            focus: true
            sourceComponent: ValoraNewYearScene {
                year: ValoraSeasonalEvents.activeYear
                readonly property string path: ValoraConfig.wallpaperPathForScreen(root.targetScreen?.name ?? "")
                    || ValoraPaths.defaultWallpaperPath
                picture: ValoraWallpapers.isVideo(path)
                    ? ValoraWallpapers.generatedVideoPosterUrl(path) : ValoraPaths.fileUrl(path)
                onPresented: if (window.visible) ValoraSeasonalEvents.acknowledgePresentation()
                onClosed: ValoraSeasonalEvents.dismissCelebration()
            }
        }
    }
}
