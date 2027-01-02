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
    readonly property real islandWidth: ValoraState.launcherIslandWidths[focusedScreen?.name ?? ""] ?? 0
    readonly property real launcherPanelWidth: Placement.launcherPanelWidth(ValoraConfig.launcherWidth,
        focusedScreen?.width ?? 1024, ValoraTheme.panelPadding)
    readonly property real launcherPanelRadius: Math.max(0, Math.min(ValoraTheme.radiusHero + ValoraTheme.radiusSmall,
        launcherPanelWidth / 2))
    readonly property bool dockedToIsland: {
        if (!focusedScreen || !ValoraState.barOpen || ValoraState.screenLocked
                || !Placement.launcherCanJoin(islandWidth, launcherPanelWidth, launcherPanelRadius))
            return false
        if (monitor?.activeWorkspace?.hasFullscreen && !monitor?.lastIpcObject?.specialWorkspace?.name)
            return false
        const screens = ValoraBarModuleRegistry.selectBarScreens(
            Quickshell.screens, ValoraConfig.barScreenList, Hyprland.focusedMonitor?.name ?? "")
        const layout = ValoraConfig.barOutputLayouts[focusedScreen.name]?.horizontal ?? ValoraConfig.barModuleLayout
        const center = ValoraBarModuleRegistry.sanitizeLayoutForBar(layout, "horizontal",
            ValoraContext.privacyActive, ValoraConfig.contextIslandEnabled).center
        return screens.some(screen => screen.name === focusedScreen.name)
            && Placement.launcherCanDock(ValoraConfig.barVertical, ValoraConfig.barBottom,
                ValoraConfig.barSurfaceStyle, ValoraConfig.barStylePreset, ValoraConfig.barShowBackground, center)
    }
    readonly property real barScale: Number(ValoraConfig.style?.barScale ?? 1)
    readonly property var dockGeometry: Placement.horizontalBar(ValoraConfig.barHeight,
        barScale, ValoraConfig.barSurfaceStyle)
    readonly property real launcherFlare: Placement.launcherFlare(dockGeometry,
        ValoraState.launcherReveal, islandWidth, launcherPanelWidth, launcherPanelRadius)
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
        // Setting exclusiveZone selects Normal; apply the dynamic mode
        // afterwards so a joined layer really ignores the bar's reservation.
        exclusiveZone: 0
        exclusionMode: root.dockedToIsland ? ExclusionMode.Ignore : ExclusionMode.Normal
        // Compositor blur follows the layer window, not the card's QML
        // bounds. Keep those bounds identical so no blur spills onto the desktop.
        implicitWidth: root.launcherPanelWidth
        readonly property int usableHeight: Math.min(690,
            Math.max(0, (root.focusedScreen?.height ?? 768) - (root.dockedToIsland ? root.dockGeometry.launcherTop : margins.top) - ValoraTheme.panelPadding))
        implicitHeight: Math.max(1, Math.min(usableHeight, launcherSurface.implicitHeight))
        color: "transparent"
        mask: Region {
            width: ValoraState.launcherOpen ? panelWindow.width : 0
            height: ValoraState.launcherOpen ? panelWindow.height : 0
        }

        WlrLayershell.namespace: "quickshell:valora-launcher"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: ValoraState.launcherOpen
            ? WlrKeyboardFocus.Exclusive
            : WlrKeyboardFocus.None

        // With only the top edge anchored, layer-shell centers horizontally.
        anchors.top: true
        margins.top: root.dockedToIsland ? Placement.launcherAttachmentTop(root.dockGeometry, ValoraState.launcherReveal)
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
            searchBar.focusSearch()
            if (!firstPresentation || !ValoraMotion.panelMotionEnabled)
                launcherSurface.entered = true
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

        ValoraPanelChrome {
            id: launcherSurface
            entered: false
            enabled: ValoraState.launcherOpen
            // Wayland grants focus after the layer has a buffer. Present the
            // input first, without competing with icon decoding or a second
            // animation on the bar. Pointer-only seats use the first frame.
            property bool rowsReady: false
            function showRows(): void {
                if (ValoraState.launcherOpen) rowsReady = true
            }
            onRevealChanged: if (reveal >= 1) Qt.callLater(launcherSurface.showRows)
            Connections {
                target: ValoraState.launcherOpen && !launcherSurface.entered
                    ? launcherSurface.Window.window : null
                function onFrameSwapped(): void {
                    if (ValoraState.launcherOpen)
                        launcherSurface.entered = true
                }
            }
            Binding {
                target: ValoraState
                property: "launcherReveal"
                value: !root.dockedToIsland || !panelWindow.heldVisible ? 0
                    : ValoraMotion.panelTransformEnabled ? launcherSurface.reveal
                    : launcherSurface.entered ? 1 : 0
            }

            Keys.onEscapePressed: root.close()
            Keys.onUpPressed: navigate(-1)
            Keys.onDownPressed: navigate(1)
            Keys.onPressed: event => {
                if (event.modifiers !== Qt.ControlModifier) return
                const index = event.key - Qt.Key_1
                if (index < 0 || index >= modeBar.modes.length) return
                if (!event.isAutoRepeat) modeBar.choose(index, false)
                event.accepted = true
            }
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
            transformOrigin: Item.Top
            entryOffset: Qt.point(0, root.dockedToIsland ? 0 : -12)
            // While attached the layer itself follows the shared seam. Do not
            // translate or shrink the QML card out of its compositor bounds.
            lockSurfaceGeometry: root.dockedToIsland
            // Both owners retain their unrelated perimeter. The actual
            // island width and the very same flare open only the shared seam.
            connectedMaterial: root.dockedToIsland
            connectionEdge: root.dockedToIsland ? "top" : ""
            connectionCenter: Placement.launcherConnectionCenter(root.focusedScreen?.width ?? 1024,
                root.islandWidth, panelWindow.width)
            connectionSpan: root.islandWidth + 2 * root.launcherFlare
            connectionAmount: root.dockedToIsland ? Placement.launcherExtension(root.dockGeometry, ValoraState.launcherReveal)
                / root.dockGeometry.launcherStretch : 0
            showSheen: !root.dockedToIsland && !opaqueFallback && ValoraTheme.sheenEnabled

            // The connected pod does not need another texture or a second
            // video decoder. Fade this real wallpaper coating into the
            // shared palette at the join; the rest of the search sheet
            // uses the same optical material as Control Center.
            Loader {
                anchors.fill: parent
                anchors.margins: root.dockedToIsland ? 0 : 1
                active: root.dockedToIsland && panelWindow.visible && !ValoraState.screenLocked && ValoraTheme.material !== "off"
                    && !launcherSurface.opaqueFallback && !ValoraMotion.conserving
                    && GraphicsInfo.api !== GraphicsInfo.Software
                asynchronous: true
                sourceComponent: ValoraGlassBackdrop {
                    transientPanel: true
                    outputName: panelWindow.screen?.name ?? ""
                    viewport: Qt.size(root.focusedScreen?.width ?? 1024, root.focusedScreen?.height ?? 768)
                    offset: Qt.point(Placement.centeredStart(viewport.width, panelWindow.width)
                        + (root.dockedToIsland ? 0 : 1),
                        panelWindow.margins.top + (root.dockedToIsland ? 0 : 1))
                    paneRadius: launcherSurface.surfaceRadius
                    paneCorners: launcherSurface.opticalRadii(root.dockedToIsland ? 0 : 1)
                    paneJoins: launcherSurface.joinedEdges
                    coatingJoins: Qt.vector4d(root.dockedToIsland ? 1 : 0, 0, 0, 0)
                    opacity: ready && !fallback ? 1 : 0
                    Behavior on opacity {
                        enabled: ValoraMotion.panelMotionEnabled
                        NumberAnimation { duration: ValoraMotion.micro; easing.type: ValoraMotion.easeEnter }
                    }
                }
            }

            ColumnLayout {
                id: content
                transform: Translate { y: -8 * launcherSurface.retreat }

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
                    onInputFocused: {
                        if (!ValoraState.launcherOpen) return
                        launcherSurface.entered = true
                        Qt.callLater(launcherSurface.showRows)
                    }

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
                    modes: ValoraSearch.modes
                    currentIndex: ValoraSearch.modeIndex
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
                    populate: launcherSurface.rowsReady || !ValoraMotion.panelMotionEnabled
                    arrival: launcherSurface.reveal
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
