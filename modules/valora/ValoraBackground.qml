pragma ComponentBehavior: Bound

import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

import qs.modules.valora.config
import qs.modules.valora.services
import "ValoraPanelPlacement.js" as Placement

Variants {
    id: root
    model: Quickshell.screens

    Timer {
        interval: Math.max(1000, ValoraConfig.wallpaperChangeInterval)
        running: ValoraConfig.wallpaperChangeInterval > 0 && !ValoraWallpapers.sceneWallpaperPath
            && !ValoraState.wallpaperSelectorOpen && !ValoraState.screenLocked
        repeat: true
        onTriggered: ValoraWallpapers.autoAdvance()
    }

    PanelWindow {
        id: backgroundWindow

        required property var modelData

        readonly property HyprlandMonitor monitor: Hyprland.monitorFor(modelData)
        // Hyprland already exposes fullscreen state on the active workspace.
        // Avoid filtering every workspace and walking every toplevel whenever
        // the compositor model changes; Background is resident for the session.
        readonly property bool activeWorkspaceFullscreen: backgroundWindow.monitor?.activeWorkspace?.hasFullscreen ?? false
        readonly property bool hiddenForFullscreen: ValoraConfig.wallpaperHideWhenFullscreen
            && !ValoraState.screenLocked
            && backgroundWindow.activeWorkspaceFullscreen

        readonly property string requestedPath: {
            if (ValoraState.wallpaperSelectorOpen && ValoraWallpapers.previewPath.length > 0
                    && (ValoraWallpapers.previewScreenName.length === 0
                        || ValoraWallpapers.previewScreenName === String(modelData?.name)))
                return ValoraWallpapers.previewPath
            // Monitor overrides are optional and fall back to the existing
            // global wallpaper. A configured monitor keeps its own background
            // even when other outputs change or the global slideshow runs.
            return ValoraWallpapers.desktopPathForOutput(String(modelData?.name))
        }

        // Decode into the inactive layer. Swapping the layers preserves
        // the outgoing texture even when the image cache evicts its entry.
        property bool firstActive: true
        readonly property var activeLayer: firstActive ? firstLayer : secondLayer
        readonly property var idleLayer: firstActive ? secondLayer : firstLayer
        property string currentPath: ""
        property string previousPath: ""
        property real transitionProgress: 1.0
        property string activeTransitionType: "fade"

        readonly property bool currentIsVideo: ValoraWallpapers.isVideo(currentPath)
        readonly property bool previewingVideo: currentIsVideo
            && ValoraState.wallpaperSelectorOpen
            && ValoraWallpapers.previewPath === currentPath
            && (ValoraWallpapers.previewScreenName.length === 0
                || ValoraWallpapers.previewScreenName === String(modelData?.name))
        readonly property bool previousIsVideo: ValoraWallpapers.isVideo(previousPath)

        readonly property int transitionDuration: ValoraMotion.panelMotionEnabled
            ? Math.round(ValoraConfig.wallpaperTransitionDuration * ValoraTheme.motionScale) : 0

        function chooseTransitionType(): string {
            if (ValoraConfig.wallpaperTransitionMode === "custom")
                return ValoraConfig.wallpaperTransitionEffect
            const choices = ValoraConfig.wallpaperEffects
            return choices[Math.floor(Math.random() * choices.length)]
        }

        function switchToRequestedPath(): void {
            // Finish the current transition, then consume the latest request.
            // Rapid selections do not promote a half-visible frame to the back layer.
            if (transitionAnimation.running)
                return
            if (requestedPath === currentPath) {
                idleLayer.path = ""
                return
            }

            const video = ValoraWallpapers.isVideo(requestedPath)
            if (!video && requestedPath.length > 0) {
                if (idleLayer.path !== requestedPath)
                    idleLayer.path = requestedPath
                if (!idleLayer.ready)
                    return
            } else {
                idleLayer.path = ""
            }

            previousPath = currentPath
            currentPath = requestedPath
            firstActive = !firstActive
            activeTransitionType = chooseTransitionType()

            if (transitionDuration <= 0 || previousIsVideo || previousPath.length === 0 || currentPath.length === 0) {
                idleLayer.path = ""
                previousPath = ""
                transitionProgress = 1.0
                return
            }

            transitionProgress = 0.0
            transitionAnimation.restart()
        }

        onRequestedPathChanged: Qt.callLater(switchToRequestedPath)
        Component.onCompleted: switchToRequestedPath()

        screen: modelData
        color: "#09080d"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "quickshell:valora-background"
        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        Item {
            id: content
            width: parent.width
            height: parent.height
            transformOrigin: Item.TopLeft
            readonly property bool editing: ValoraConfig.desktopWidgetsLayout === "free" && ValoraState.desktopWidgetEditMode
                && ValoraState.desktopWidgetEditScreenName === backgroundWindow.modelData?.name
                && !ValoraState.screenLocked
            readonly property var geometry: Placement.desktopEditor(width, height,
                ValoraConfig.barVertical, ValoraConfig.barRight, ValoraConfig.barBottom,
                ValoraConfig.barHeight, ValoraConfig.dockEnabled, ValoraConfig.dockHeight)
            scale: editing ? geometry.scale : 1
            x: editing ? geometry.x : 0
            y: editing ? geometry.y : 0
            Behavior on x {
                enabled: ValoraMotion.panelTransformEnabled
                NumberAnimation { duration: ValoraMotion.panelEnterDuration; easing.type: ValoraMotion.easeEnter }
            }
            Behavior on y {
                enabled: ValoraMotion.panelTransformEnabled
                NumberAnimation { duration: ValoraMotion.panelEnterDuration; easing.type: ValoraMotion.easeEnter }
            }
            Behavior on scale {
                enabled: ValoraMotion.panelTransformEnabled
                NumberAnimation { duration: ValoraMotion.panelEnterDuration; easing.type: ValoraMotion.easeEnter }
            }
            opacity: backgroundWindow.hiddenForFullscreen ? 0 : 1
            enabled: !backgroundWindow.hiddenForFullscreen

            Behavior on opacity {
                NumberAnimation {
                    duration: 170
                    easing.type: Easing.OutCubic
                }
            }

            Rectangle {
                z: -2
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#17111d" }
                    GradientStop { position: 0.52; color: "#0d0b12" }
                    GradientStop { position: 1.0; color: "#08070c" }
                }
            }

            component WallpaperLayer: ValoraWallpaperTransitionEffect {
                id: layer
                property string path: ""
                readonly property bool foreground: backgroundWindow.activeLayer === layer
                anchors.fill: parent
                source: ValoraPaths.fileUrl(path)
                visible: path.length > 0 && (foreground || backgroundWindow.previousPath.length > 0)
                z: foreground ? 0 : -1
                effectType: foreground ? backgroundWindow.activeTransitionType : "fade"
                strength: ValoraConfig.wallpaperTransitionStrength
                progress: foreground ? backgroundWindow.transitionProgress : 1
                onFailedChanged: {
                    if (failed && !foreground && path === backgroundWindow.requestedPath)
                        ValoraWallpapers.rejectSceneWallpaper(path)
                }
                onReadyChanged: {
                    if (ready && !foreground)
                        Qt.callLater(backgroundWindow.switchToRequestedPath)
                }
            }

            WallpaperLayer { id: firstLayer }
            WallpaperLayer { id: secondLayer }

            Loader {
                id: currentVideoLoader
                anchors.fill: parent
                // Destroy the player while a fullscreen client hides the background.
                // Keeping an invisible MediaPlayer alive still decodes frames and wastes
                // GPU/CPU time in games, which defeats wallpaperHideWhenFullscreen.
                active: backgroundWindow.currentPath.length > 0
                    && backgroundWindow.currentIsVideo
                    && !backgroundWindow.hiddenForFullscreen
                opacity: backgroundWindow.transitionProgress

                sourceComponent: Item {
                    anchors.fill: parent

                    // The cached still keeps a useful background while Qt
                    // opens a video, when paused before playback, or on an
                    // unsupported codec. Release the texture after playback.
                    Image {
                        anchors.fill: parent
                        source: !videoPlayer.startedPlayback || videoPlayer.error !== MediaPlayer.NoError
                            ? ValoraWallpapers.generatedVideoPosterUrl(backgroundWindow.currentPath) : ""
                        sourceSize.width: 1920
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                    }

                    VideoOutput {
                        id: videoOutput
                        anchors.fill: parent
                        fillMode: VideoOutput.PreserveAspectCrop
                    }

                    MediaPlayer {
                        id: videoPlayer
                        source: ValoraPaths.fileUrl(backgroundWindow.currentPath)
                        videoOutput: videoOutput
                        loops: MediaPlayer.Infinite
                        property bool startedPlayback: false
                        onPositionChanged: {
                            if (position > 0 && hasVideo)
                                startedPlayback = true
                        }

                        // Wallpaper audio is never part of the desktop experience.
                        // Muting an AudioOutput still makes FFmpeg decode the audio
                        // stream, which wastes work and can spam timestamp warnings on
                        // imperfect MP4 loops. Disable the track at the player level.
                        activeAudioTrack: -1
                        onTracksChanged: activeAudioTrack = -1

                        // Keep the frame and position during short covers. Only
                        // the output behind Settings is obscured. A manual
                        // preview pause still owns playback after uncovering.
                        readonly property bool playbackPaused: ValoraState.screenLocked
                            || (ValoraSettingsRouter.covers(backgroundWindow.modelData?.name)
                                && !backgroundWindow.previewingVideo)
                            || (backgroundWindow.previewingVideo && ValoraWallpapers.videoPreviewPaused)
                        function syncPlayback(): void {
                            if (playbackPaused)
                                pause()
                            else
                                play()
                        }
                        Component.onCompleted: syncPlayback()
                        onSourceChanged: {
                            startedPlayback = false
                            Qt.callLater(syncPlayback)
                        }
                        onPlaybackPausedChanged: Qt.callLater(syncPlayback)
                    }
                }
            }

            Rectangle {
                anchors.fill: parent
                color: "#000000"
                opacity: ValoraState.screenLocked
                    ? ValoraConfig.lockWallpaperDim
                    : ValoraConfig.wallpaperDim

                Behavior on opacity {
                    NumberAnimation {
                        duration: 220
                        easing.type: Easing.OutCubic
                    }
                }
            }

            Rectangle {
                anchors.fill: parent
                opacity: 0.045
                gradient: Gradient {
                    GradientStop { position: 0.0; color: ValoraTheme.accent }
                    GradientStop { position: 0.28; color: "#00000000" }
                    GradientStop { position: 1.0; color: "#00000000" }
                }
            }
        }

        // Right-click on uncovered wallpaper opens the native desktop menu.
        // This area accepts only the secondary button; ordinary clicks still
        // pass through to normal wallpaper/desktop behavior.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.RightButton
            enabled: !ValoraState.screenLocked && !backgroundWindow.hiddenForFullscreen
            onClicked: mouse => ValoraState.openDesktopMenu(backgroundWindow.modelData, mouse.x, mouse.y)
        }

        NumberAnimation {
            id: transitionAnimation
            target: backgroundWindow
            property: "transitionProgress"
            from: 0.0
            to: 1.0
            duration: backgroundWindow.transitionDuration
            easing.type: Easing.InOutCubic
            onFinished: {
                backgroundWindow.idleLayer.path = ""
                backgroundWindow.previousPath = ""
                backgroundWindow.transitionProgress = 1.0
                Qt.callLater(backgroundWindow.switchToRequestedPath)
            }
        }
    }
}
