import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

import qs.modules.valora.config
import qs.modules.valora.services

Scope {
    id: root

    readonly property var focusedScreen: Quickshell.screens.find(screen => screen.name === Hyprland.focusedMonitor?.name)
        ?? Quickshell.screens[0] ?? null

    PanelWindow {
        id: window
        visible: root.focusedScreen !== null && ValoraStartupState.introVisible && !ValoraState.screenLocked
        screen: root.focusedScreen
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "quickshell:valora-intro"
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
            sourceComponent: ValoraIntroScene {
                shown: window.visible
                animate: ValoraMotion.panelTransformEnabled
                enhancedMotion: ValoraTools.has("QtQuick/Timeline") && ValoraTools.has("QtQuick/Particles")
                readonly property string wallpaperPath: ValoraConfig.wallpaperPathForScreen(root.focusedScreen?.name ?? "")
                    || ValoraPaths.defaultWallpaperPath
                // Match the desktop crop with a bounded still, never an
                // independent video player or live capture of the user's screen.
                picture: ValoraWallpapers.isVideo(wallpaperPath)
                    ? ValoraWallpapers.generatedVideoPosterUrl(wallpaperPath) : ValoraPaths.fileUrl(wallpaperPath)
                onDismissed: if (window.visible && !ValoraState.screenLocked) ValoraStartupState.finishIntro()
            }
        }
    }
}
