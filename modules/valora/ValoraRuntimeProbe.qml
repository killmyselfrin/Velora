pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

import qs.modules.valora.config
import qs.modules.valora.services

Scope {
    id: root

    required property var horizontalHost
    required property var verticalHost

    // Sample the live delegates only when a client asks. The configured
    // orientation alone cannot tell whether a layer survived a hotplug.
    function panelSnapshot(): var {
        const selected = ValoraBarModuleRegistry.selectBarScreens(
            Quickshell.screens, ValoraConfig.barScreenList, Hyprland.focusedMonitor?.name ?? "")
        const expected = selected.map(screen => screen.name)
        const visible = ValoraState.barOpen && !ValoraState.screenLocked
        const panels = []
        for (const host of [root.horizontalHost, root.verticalHost]) {
            if (!host) continue
            for (const panel of host.panels) {
                const item = panel.panelContent
                const inView = panel.visible && item?.visible && item.width > 0 && item.height > 0
                    && item.x < panel.width && item.y < panel.height
                    && item.x + item.width > 0 && item.y + item.height > 0
                panels.push({
                    name: panel.screen?.name ?? "",
                    vertical: host === root.verticalHost,
                    visible: panel.visible,
                    width: panel.width,
                    height: panel.height,
                    contentShown: panel.contentShown,
                    inView: Boolean(inView),
                    fullscreenSuppressed: panel.fullscreenSuppressed
                })
            }
        }
        const ready = expected.length > 0 && panels.length === expected.length
            && expected.every(name => panels.some(p => p.name === name && p.vertical === ValoraConfig.barVertical
                && p.visible === visible && (!visible || (p.width > 0 && p.height > 0 && (!p.contentShown || p.inView)))))
        return {
            open: ValoraState.barOpen,
            vertical: ValoraConfig.barVertical,
            autoHide: ValoraConfig.barAutoHide,
            showOnSuper: ValoraConfig.barShowOnSuper,
            ready, expected, panels
        }
    }

    function monitorSnapshot(): var {
        return Quickshell.screens.map(screen => {
            const monitor = Hyprland.monitorFor(screen)
            const specialName = String(monitor?.lastIpcObject?.specialWorkspace?.name ?? "")
            return {
                name: String(screen.name ?? ""),
                width: Number(screen.width ?? 0),
                height: Number(screen.height ?? 0),
                workspace: Number(monitor?.activeWorkspace?.id ?? 0),
                fullscreen: Boolean(monitor?.activeWorkspace?.hasFullscreen ?? false),
                specialWorkspace: specialName
            }
        })
    }

    function phase4Snapshot(): var {
        return {
            ready: ValoraConfig.ready,
            primaryOpen: ValoraSurfaceRegistry.primarySurfaceIds.some(name => ValoraState.primaryOpen(name)),
            restartBlocker: ValoraUpdater.restartBlocker,
            monitors: root.monitorSnapshot(),
            focusedMonitor: String(Hyprland.focusedMonitor?.name ?? ""),
            scenes: {
                ready: ValoraScenes.ready,
                selected: ValoraScenes.selectedSceneId,
                active: ValoraScenes.activeSceneId,
                source: ValoraScenes.activationSource,
                activeAppId: ValoraScenes.activeAppId,
                autoSwitch: ValoraScenes.autoSwitchEnabled,
                autoScene: ValoraScenes.autoSceneActive,
                autoSourceAppId: ValoraScenes.autoSourceAppId,
                activeRule: ValoraScenes.activeRule,
                manualOverride: ValoraScenes.manualOverride,
                policy: ValoraScenes.reportPolicy
            },
            bar: root.panelSnapshot(),
            controlCenter: {
                open: ValoraState.controlCenterOpen,
                dnd: ValoraNotifications.silent
            },
            quickControls: {
                wifi: {
                    enabled: ValoraNetwork.wifiEnabled,
                    connected: ValoraNetwork.wifiConnected,
                    busy: ValoraNetwork.wifiBusy,
                    error: ValoraNetwork.wifiToggleError
                },
                bluetooth: {
                    available: ValoraBluetooth.available,
                    enabled: ValoraBluetooth.enabled,
                    connected: ValoraBluetooth.connected,
                    busy: ValoraBluetooth.busy,
                    error: ValoraBluetooth.lastError
                },
                easyEffects: {
                    available: ValoraEasyEffects.available,
                    active: ValoraEasyEffects.active,
                    busy: ValoraEasyEffects.busy,
                    error: ValoraEasyEffects.lastError
                },
                keepAwake: ValoraIdle.inhibit
            },
            performance: {
                gameMode: ValoraPerformance.gameModeActive,
                busy: ValoraPerformance.busy,
                error: ValoraPerformance.lastError || ValoraPerformance.probeError
            },
            context: {
                mode: ValoraContext.mode,
                title: ValoraContext.title,
                detail: ValoraContext.detail,
                tone: ValoraContext.eventTone,
                progress: ValoraContext.eventProgress,
                scene: ValoraContext.sceneId,
                sceneAutomatic: ValoraContext.sceneAutomatic,
                sceneSourceAppId: ValoraContext.sceneSourceAppId,
                sceneRulePattern: ValoraContext.sceneRulePattern,
                sceneRuleMatch: ValoraContext.sceneRuleMatch
            },
            lock: {
                locked: ValoraState.screenLocked
            },
            settings: {
                open: ValoraState.settingsOpen
            },
            tasks: {
                open: ValoraState.taskManagerOpen,
                busy: ValoraProcesses.busy,
                processCount: ValoraProcesses.processes.length,
                generation: ValoraProcesses.generation
            },
            media: {
                available: ValoraMedia.available,
                playing: ValoraMedia.isPlaying,
                title: ValoraMedia.title,
                artist: ValoraMedia.artist,
                player: ValoraMedia.playerName
            },
            lyrics: {
                loading: ValoraLyrics.loading,
                available: ValoraLyrics.available,
                synced: ValoraLyrics.syncedAvailable,
                status: ValoraLyrics.debugStatus,
                error: ValoraLyrics.errorText
            },
            chrome: {
                frameEnabled: ValoraConfig.frameEnabled,
                roundingMode: ValoraConfig.screenRoundingMode,
                hotCornersEnabled: ValoraConfig.hotCornersEnabled,
                overlayOpen: ValoraState.overlayOpen,
                oskOpen: ValoraState.oskOpen,
                dropShelfOpen: ValoraDropShelf.open
            },
            capture: {
                regionSelectorOpen: ValoraState.regionSelectorOpen,
                screenTranslatorOpen: ValoraState.screenTranslatorOpen,
                translationReady: !ValoraScreenTranslation.busy && !ValoraScreenTranslation.awaitingResult
                    && !ValoraScreenTranslation.errorText && ValoraScreenTranslation.translatedText.length > 0,
                recorder: {
                    available: ValoraRecorder.available,
                    recording: ValoraRecorder.recording,
                    owned: ValoraRecorder.ownedRecording,
                    mode: ValoraRecorder.captureMode,
                    sound: ValoraRecorder.captureSound,
                    elapsed: ValoraRecorder.elapsedSeconds,
                    error: ValoraRecorder.lastError
                }
            }
        }
    }

    IpcHandler {
        target: "runtime"

        function phase4(): string {
            return JSON.stringify(root.phase4Snapshot())
        }

        function monitors(): string {
            return JSON.stringify(root.monitorSnapshot())
        }

        function ready(): string {
            return ValoraConfig.ready ? "ready" : "loading"
        }
    }
}
