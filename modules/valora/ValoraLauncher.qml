import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

import qs.modules.valora.config
import qs.modules.valora.models
import qs.modules.valora.services
import "ValoraPanelPlacement.js" as Placement

Scope {
    id: root

    readonly property var focusedScreen: Quickshell.screens.find(screen => screen.name === Hyprland.focusedMonitor?.name)
        ?? Quickshell.screens[0]
    readonly property var monitor: focusedScreen ? Hyprland.monitorFor(focusedScreen) : null
    readonly property bool dockedToIsland: {
        if (!focusedScreen || !ValoraState.barOpen || ValoraState.screenLocked)
            return false
        if (monitor?.activeWorkspace?.hasFullscreen && !monitor?.lastIpcObject?.specialWorkspace?.name)
            return false
        const screens = ValoraBarModuleRegistry.selectBarScreens(
            Quickshell.screens, ValoraConfig.barScreenList, Hyprland.focusedMonitor?.name ?? "")
        const center = ValoraBarModuleRegistry.sanitizeLayout(ValoraConfig.barModuleLayout, "horizontal").center
        return screens.some(screen => screen.name === focusedScreen.name)
            && Placement.launcherCanDock(ValoraConfig.barVertical, ValoraConfig.barBottom,
                ValoraConfig.barSurfaceStyle, ValoraConfig.barStylePreset, ValoraConfig.barShowBackground, center)
    }
    readonly property real barScale: Number(ValoraConfig.style?.barScale ?? 1)
    readonly property var dockGeometry: Placement.horizontalBar(ValoraConfig.barHeight,
        barScale, ValoraConfig.barSurfaceStyle)
    readonly property bool browsing: !ValoraSearch.query.trim()
    readonly property var results: root.browsing
        ? ValoraSearch.browseResults(ValoraConfig.launcherResults)
        : ValoraSearch.results.slice(0, ValoraConfig.launcherResults)

    ValoraSelectionModel {
        id: selection
        count: root.results.length
    }

    function close(): void {
        ValoraState.setPrimaryOpen("launcher", false)
    }

    function reset(): void {
        selection.reset()
        ValoraSearch.query = ""
    }

    function setMode(prefix: string): void {
        ValoraSearch.query = prefix + ValoraSearch.body
        selection.reset()
        searchBar.focusSearch()
    }

    function executeSelected(): void {
        if (!ValoraState.launcherOpen || ValoraState.screenLocked || !selection.hasItems)
            return
        const result = root.results[selection.currentIndex]
        if (!result?.surface && typeof result?.execute !== "function")
            return
        root.close()
        if (result.surface)
            ValoraState.setSurfaceOpen(result.surface, true)
        else
            result.execute()
    }

    function consumeClipboardRequest(): void {
        if (!ValoraState.launcherOpen || !ValoraState.launcherClipboardRequested)
            return
        ValoraState.launcherClipboardRequested = false
        if (ValoraState.screenLocked)
            return
        ValoraSearch.query = ":"
        selection.reset()
        searchBar.focusSearch()
    }

    PanelWindow {
        id: panelWindow

        // Remain mapped while the visual exit plays; the registry defers
        // destroying this on-demand Scope until after the hold has elapsed.
        property bool heldVisible: false

        visible: heldVisible && !!root.focusedScreen
        screen: root.focusedScreen
        exclusionMode: root.dockedToIsland ? ExclusionMode.Ignore : ExclusionMode.Normal
        exclusiveZone: 0
        // Compositor blur follows the layer window, not the card's QML
        // bounds. Keep those bounds identical so no blur spills onto the desktop.
        implicitWidth: Math.max(1, Math.min(ValoraConfig.launcherWidth,
            (root.focusedScreen?.width ?? 1024) - 2 * ValoraTheme.panelPadding))
        readonly property int usableHeight: Math.min(690,
            Math.max(0, (root.focusedScreen?.height ?? 768) - margins.top - ValoraTheme.panelPadding))
        implicitHeight: Math.max(1, Math.min(usableHeight, launcherSurface.implicitHeight))
        color: "transparent"

        WlrLayershell.namespace: "quickshell:valora-launcher"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: ValoraState.launcherOpen
            ? WlrKeyboardFocus.Exclusive
            : WlrKeyboardFocus.None

        // With only the top edge anchored, layer-shell centers horizontally.
        anchors.top: true
        margins.top: root.dockedToIsland ? root.dockGeometry.launcherTop
            : ValoraTheme.barHeight + ValoraTheme.spacingSmall

        function present(): void {
            closeHold.stop()
            const firstPresentation = !heldVisible
            heldVisible = true
            if (firstPresentation) {
                root.reset()
                launcherSurface.entered = false
            }
            root.consumeClipboardRequest()
            ValoraFocusGrab.addDismissable(panelWindow)
            Qt.callLater(() => {
                if (!ValoraState.launcherOpen)
                    return
                launcherSurface.entered = true
                searchBar.focusSearch()
            })
        }

        function dismissVisual(): void {
            if (ValoraSearch.clipboardMode)
                ValoraSearch.query = ""
            launcherSurface.entered = false
            ValoraFocusGrab.removeDismissable(panelWindow)
            closeHold.restart()
        }

        Component.onCompleted: {
            if (ValoraState.launcherOpen)
                present()
        }

        Connections {
            target: ValoraState
            function onLauncherClipboardRequestedChanged(): void { root.consumeClipboardRequest() }
            function onLauncherOpenChanged(): void {
                if (ValoraState.launcherOpen)
                    panelWindow.present()
                else if (panelWindow.heldVisible)
                    panelWindow.dismissVisual()
            }
        }

        Timer {
            id: closeHold
            interval: ValoraMotion.panelHoldDuration
            repeat: false
            onTriggered: {
                panelWindow.heldVisible = false
                // The search service outlives this window. Drop the closed
                // query and any live action bindings once the exit has played.
                root.reset()
            }
        }

        Component.onDestruction: {
            ValoraFocusGrab.removeDismissable(panelWindow)
            if (!ValoraState.launcherOpen)
                ValoraSearch.query = ""
        }

        Connections {
            target: ValoraFocusGrab
            function onDismissed(): void { root.close() }
        }

        ValoraSurface {
            id: launcherSurface
            property bool entered: false
            Keys.onEscapePressed: root.close()
            Keys.onUpPressed: navigate(-1)
            Keys.onDownPressed: navigate(1)
            function navigate(delta: int): void {
                searchBar.focusSearch()
                selection.move(delta)
                resultsView.reveal(selection.currentIndex)
            }

            anchors.fill: parent
            readonly property int inset: ValoraTheme.panelPadding + ValoraTheme.spacingTiny
            readonly property int bodyBudget: Math.max(0, panelWindow.usableHeight - 2 * inset
                - searchBar.implicitHeight - modeBar.implicitHeight - footer.implicitHeight - 3 * content.spacing)

            implicitHeight: content.implicitHeight + 2 * inset
            surfaceRadius: ValoraTheme.radiusLarge
            raised: true
            showSheen: false
            idleBorderColor: ValoraTheme.borderStrong
            clip: true
            opacity: entered ? 1 : 0

            // Animate inside the tight layer bounds instead of translating
            // the card outside the compositor's blur area.
            transformOrigin: Item.Top
            scale: entered || !ValoraMotion.panelTransformEnabled ? 1 : 0.965
            Behavior on scale {
                enabled: ValoraMotion.panelTransformEnabled
                NumberAnimation {
                    duration: launcherSurface.entered
                        ? ValoraMotion.panelEnterDuration : ValoraMotion.panelExitDuration
                    easing.type: launcherSurface.entered ? ValoraMotion.easeEnter : ValoraMotion.easeExit
                }
            }

            Behavior on opacity {
                enabled: ValoraMotion.panelMotionEnabled
                NumberAnimation {
                    duration: launcherSurface.entered
                        ? ValoraMotion.panelEnterDuration : ValoraMotion.panelExitDuration
                    easing.type: launcherSurface.entered ? ValoraMotion.easeEnter : ValoraMotion.easeExit
                }
            }

            ColumnLayout {
                id: content
                transform: Translate {
                    y: launcherSurface.entered || !ValoraMotion.panelTransformEnabled ? 0 : -10
                    Behavior on y {
                        enabled: ValoraMotion.panelTransformEnabled
                        NumberAnimation { duration: ValoraMotion.panelEnterDuration; easing.type: Easing.OutCubic }
                    }
                }

                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    margins: launcherSurface.inset
                }
                spacing: ValoraTheme.spacingSmall

                ValoraLauncherSearchBar {
                    id: searchBar

                    Layout.fillWidth: true
                    Layout.preferredHeight: implicitHeight
                    queryText: ValoraSearch.query

                    onQueryEdited: text => {
                        if (ValoraSearch.query !== text)
                            ValoraSearch.query = text
                        selection.reset()
                    }
                    onClearRequested: root.reset()
                    onSettingsRequested: {
                        root.close()
                        ValoraState.setPrimaryOpen("settings", true)
                    }
                    onEscapeRequested: root.close()
                    onSelectionMoveRequested: delta => launcherSurface.navigate(delta)
                    onSubmitRequested: root.executeSelected()
                }

                ValoraLauncherModeBar {
                    id: modeBar

                    Layout.fillWidth: true
                    currentMode: ValoraSearch.mode
                    onModeRequested: prefix => root.setMode(prefix)
                }

                ValoraLauncherResultsView {
                    id: resultsView

                    Layout.fillWidth: true
                    viewportBudget: launcherSurface.bodyBudget
                    Layout.preferredHeight: Math.min(fittedHeight, viewportBudget)
                    results: root.results
                    hint: ValoraSearch.hint
                    mode: ValoraSearch.mode
                    browsing: root.browsing
                    selectedIndex: selection.currentIndex
                    onSelectionHovered: index => selection.select(index)
                    onActivateRequested: index => {
                        selection.select(index)
                        root.executeSelected()
                    }
                }

                ValoraLauncherFooter {
                    id: footer
                    resultCount: root.results.length
                    selectedIndex: selection.currentIndex
                    mode: ValoraSearch.mode

                    Layout.fillWidth: true
                    Layout.preferredHeight: implicitHeight
                }
            }
        }
    }
}
