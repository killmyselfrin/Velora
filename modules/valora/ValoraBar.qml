pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import QtQml
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

import qs.modules.valora.config
import qs.modules.valora.services
import "ValoraPanelPlacement.js" as Placement

Scope {
    id: root

    readonly property var focusedScreen: Quickshell.screens.find(screen => screen.name === Hyprland.focusedMonitor?.name)
        ?? Quickshell.screens[0]
    readonly property bool showDateConfigured: ValoraConfig.barShowDate

    readonly property alias panels: windows.instances
    Variants {
        id: windows
        model: ValoraBarModuleRegistry.selectBarScreens(
            Quickshell.screens,
            ValoraConfig.barScreenList,
            Hyprland.focusedMonitor?.name ?? ""
        )

        PanelWindow {
            id: barWindow
            required property ShellScreen modelData
            readonly property var activeLayout: ValoraBarModuleRegistry.sanitizeLayoutForBar(
                ValoraConfig.barOutputLayouts[modelData?.name]?.horizontal ?? ValoraConfig.barModuleLayout,
                "horizontal", ValoraContext.privacyActive, ValoraConfig.contextIslandEnabled)
            readonly property bool contextConfigured: activeLayout.left.includes("context")
                || activeLayout.center.includes("context") || activeLayout.right.includes("context")
            readonly property Item panelContent: barContent

            screen: modelData
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            implicitHeight: dockGeometry.baseHeight + (canDockLauncher ? dockGeometry.launcherStretch : 0)

            readonly property bool superShow: ValoraState.superDown
            readonly property bool autoHide: ValoraConfig.barAutoHide
            readonly property bool contextAttention: barWindow.contextConfigured
                && (ValoraContext.mode === "event"
                    || ValoraContext.mode === "notification"
                    || ValoraContext.mode === "recording"
                    || ValoraContext.mode === "privacy")
            readonly property bool normalReveal: !autoHide || hoverRegion.containsMouse || superShow || contextAttention
                || controlCenterAttached
            readonly property bool controlCenterAttached: ValoraState.controlCenterOpen && !!ValoraState.controlCenterRequest?.output
                && ValoraState.controlCenterRequest?.output === barWindow.screen?.name
            function syncControlCenterGrab(): void {
                if (controlCenterAttached)
                    ValoraFocusGrab.addPersistent(barWindow)
                else
                    ValoraFocusGrab.removePersistent(barWindow)
            }
            onControlCenterAttachedChanged: syncControlCenterGrab()
            Component.onCompleted: syncControlCenterGrab()
            Component.onDestruction: ValoraFocusGrab.removePersistent(barWindow)
            readonly property bool mustShow: normalReveal || launcherDockActive
            readonly property var hyprMonitor: Hyprland.monitorFor(barWindow.screen)
            readonly property bool monitorHasFullscreen: hyprMonitor?.activeWorkspace?.hasFullscreen ?? false
            readonly property bool monitorHasSpecialOpen: (hyprMonitor?.lastIpcObject?.specialWorkspace?.name ?? "") !== ""
            readonly property bool effectiveFullscreen: monitorHasFullscreen && !monitorHasSpecialOpen
            readonly property bool fullscreenSuppressed: effectiveFullscreen && !superShow
            readonly property bool contentShown: !fullscreenSuppressed && mustShow
            readonly property bool liveContent: visible && contentShown
                && !ValoraSettingsRouter.covers(modelData?.name)
            readonly property real podScale: Number(ValoraTheme.styleValue("barScale", 1.0))
            readonly property var dockGeometry: Placement.horizontalBar(ValoraConfig.barHeight, podScale, surfaceStyle)
            readonly property int podHeight: dockGeometry.podHeight
            readonly property bool canDockLauncher: Placement.launcherCanDock(ValoraConfig.barVertical,
                ValoraConfig.barBottom, surfaceStyle, ValoraConfig.barStylePreset,
                ValoraConfig.barShowBackground, barWindow.activeLayout.center)
                // Use the independent width budget, not the content whose
                // mode changes to Search after docking.
                && Placement.launcherCanJoin(centerWidthLimit, launcherPanelWidth, launcherPanelRadius)
            readonly property real launcherPanelWidth: Placement.launcherPanelWidth(ValoraConfig.launcherWidth,
                screen?.width ?? width, ValoraTheme.panelPadding)
            readonly property real launcherPanelRadius: Math.max(0, Math.min(ValoraTheme.radiusHero + ValoraTheme.radiusSmall,
                launcherPanelWidth / 2))
            readonly property bool launcherDockActive: canDockLauncher
                && (ValoraState.launcherOpen || ValoraState.launcherReveal > 0)
                && barWindow.screen?.name === root.focusedScreen?.name && !effectiveFullscreen
            readonly property string surfaceStyle: ValoraConfig.barSurfaceStyle
            readonly property string groupStyle: ValoraConfig.barGroupStyle
            readonly property bool nocturnePreset: ValoraConfig.barStylePreset === "nocturne"
            readonly property bool cinematicPreset: ValoraConfig.barStylePreset === "cinematic"
            readonly property bool haloPreset: ValoraConfig.barStylePreset === "halo" || ValoraConfig.barStylePreset === "orbit"
            readonly property bool compactPreset: ValoraConfig.barStylePreset === "compact"
            readonly property bool islandsPreset: ValoraConfig.barStylePreset === "islands"
            readonly property bool panelPreset: surfaceStyle === "panel"
            // Geometry is independent of the look: all presets use the same
            // collision-proof zones, while Halo/Cinematic/Float have their
            // own maximum content widths for an intentional silhouette.
            readonly property real contentWidthLimit: ValoraConfig.barStylePreset === "mosaic" ? barWindow.width
                : ValoraConfig.barStylePreset === "orbit" ? 1040 : haloPreset ? 1240
                : nocturnePreset ? 1600 : cinematicPreset ? 1360
                : compactPreset ? 1200
                : islandsPreset ? 1320
                : panelPreset || surfaceStyle === "hug" ? barWindow.width
                : 1400
            readonly property bool compactWidth: barContent.width < 960
            readonly property bool narrowWidth: barContent.width < 770
            readonly property bool ultraNarrow: barContent.width < 590
            readonly property string moduleDensity: ultraNarrow ? "icon"
                : (haloPreset || compactPreset || compactWidth) ? "compact" : "full"
            readonly property bool clockCompact: compactPreset || narrowWidth
            readonly property real centerWidthLimit: Math.max(48,
                Math.min(barContent.width * (ultraNarrow ? 0.36 : narrowWidth ? 0.38 : 0.39),
                    haloPreset ? 405 : compactPreset ? 320 : 460))
            readonly property int edgeMargin: Math.max(0, Math.round(ValoraConfig.barEdgeMargin * ValoraTheme.densityScale))
            readonly property int effectiveEdgeMargin: surfaceStyle === "hug" || surfaceStyle === "panel" ? 0 : edgeMargin
            readonly property int outerGap: dockGeometry.outerGap
            readonly property int podRadius: Math.max(0, Math.min(Math.round(ValoraConfig.barRadius), Math.floor(podHeight / 2)))
            readonly property int effectiveRadius: surfaceStyle === "hug" ? Math.min(10, podRadius) : podRadius
            readonly property int moduleSpacing: Math.max(0, Math.round(ValoraConfig.barModuleSpacing))
            readonly property int effectiveModuleSpacing: narrowWidth ? Math.min(3, moduleSpacing)
                : groupStyle === "segmented" && ValoraConfig.barStylePreset !== "mosaic" ? 1 : moduleSpacing
            readonly property int horizontalPadding: Math.max(2, Math.round(ValoraConfig.barHorizontalPadding))
            readonly property int effectivePadding: ultraNarrow ? 3
                : narrowWidth ? Math.min(6, horizontalPadding) : horizontalPadding
            readonly property int zoneDividerInset: Math.max(6, ValoraTheme.spacingSmall + 2)
            readonly property int zoneDividerHeight: Math.max(12, ValoraTheme.spacingLarge - 1)
            readonly property bool zoneBackgroundVisible: ValoraConfig.barShowBackground
                && !haloPreset
                && surfaceStyle !== "panel"
                && groupStyle === "pills"
            readonly property bool surfaceMotionAllowed: ValoraMotion.transformMotionEnabled
                && !ValoraPerformance.gameModeActive
            readonly property bool chromaticFlowEnabled: barFlow.enabled
            ValoraBarFlow {
                id: barFlow
                onScreen: barWindow.liveContent
            }

            // Keep the layer-shell surface alive across fullscreen transitions.
            // Hiding/recreating the window itself could leave the bar missing
            // after games changed fullscreen state. A zero-sized input mask makes
            // the resident transparent surface fully click-through while hidden.
            visible: ValoraState.barOpen && !ValoraState.screenLocked
            mask: Region {
                width: barWindow.fullscreenSuppressed ? 0 : barWindow.width
                height: barWindow.fullscreenSuppressed ? 0 : barWindow.dockGeometry.baseHeight
            }
            exclusiveZone: fullscreenSuppressed
                ? 0
                : (autoHide && (!normalReveal || !ValoraConfig.barAutoHidePushWindows))
                    ? 0
                    : dockGeometry.baseHeight

            WlrLayershell.namespace: "quickshell:valora-bar"
            WlrLayershell.layer: (monitorHasFullscreen && (monitorHasSpecialOpen || superShow))
                ? WlrLayer.Overlay
                : WlrLayer.Top

            anchors {
                top: !ValoraConfig.barBottom
                bottom: ValoraConfig.barBottom
                left: true
                right: true
            }

            MouseArea {
                id: hoverRegion
                width: parent.width
                height: barWindow.dockGeometry.baseHeight
                hoverEnabled: true
                acceptedButtons: Qt.NoButton
            }

            Item {
                id: barContent
                readonly property bool radioActive: ValoraState.radioPanelOpen
                    && ValoraState.radioPanelOutput === barWindow.screen?.name
                property real radioShift: radioActive ? Math.min(42, width * 0.035) : 0
                Behavior on radioShift {
                    enabled: barWindow.surfaceMotionAllowed
                    NumberAnimation { duration: 320; easing.type: Easing.OutCubic }
                }
                width: Math.min(parent.width, barWindow.contentWidthLimit)
                anchors.horizontalCenter: parent.horizontalCenter
                height: barWindow.dockGeometry.baseHeight
                // Side zones reserve the complete center footprint plus a
                // real gap. The footprint does not depend on either side's
                // implicit width, so custom layouts cannot create loops.
                readonly property real zoneGap: barWindow.ultraNarrow ? 3
                    : barWindow.narrowWidth ? 5 : barWindow.haloPreset ? 12 : 10
                readonly property real sideInset: barWindow.effectiveEdgeMargin
                    + (barWindow.haloPreset ? 10 : 0)
                readonly property real sideIslandLimit: Math.max(0,
                    (width - centerIsland.width) / 2
                    - sideInset - zoneGap)
                y: {
                    if (barWindow.contentShown)
                        return ValoraConfig.barBottom
                            ? barWindow.height - height - barWindow.outerGap
                            : barWindow.outerGap
                    return ValoraConfig.barBottom ? barWindow.height + 2 : -height - 4
                }

                Behavior on y {
                    // A hidden bar must reach the shared logical edge before
                    // the attached search is mapped; don't leave an airborne
                    // pane while an independent auto-hide slide is running.
                    enabled: barWindow.surfaceMotionAllowed && !barWindow.launcherDockActive
                    NumberAnimation {
                        duration: ValoraMotion.standard
                        easing.type: ValoraMotion.easeEmphasized
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    visible: ValoraConfig.barStylePreset === "mosaic" && ValoraConfig.barShowBackground
                        && barWindow.surfaceStyle === "hug" && !barWindow.chromaticFlowEnabled
                    color: ValoraTheme.background
                    opacity: ValoraConfig.barOpacity
                }

                ValoraSurface {
                    id: panelSurface
                    // Halo is one continuous glass surface. Keep the same
                    // native modules and their click targets in three zones;
                    // the previous island/panel presets remain unchanged.
                    visible: ValoraConfig.barShowBackground
                        && (barWindow.surfaceStyle === "panel" || barWindow.haloPreset)
                    anchors {
                        left: parent.left
                        right: parent.right
                        leftMargin: barWindow.haloPreset ? barWindow.effectiveEdgeMargin : 0
                        rightMargin: barWindow.haloPreset ? barWindow.effectiveEdgeMargin : 0
                        verticalCenter: parent.verticalCenter
                    }
                    height: barWindow.podHeight
                    surfaceRadius: barWindow.effectiveRadius
                    materialOpacity: ValoraConfig.barOpacity
                    raised: ValoraConfig.barShadow
                    showSheen: barWindow.haloPreset && !barWindow.chromaticFlowEnabled
                    showInnerRim: barWindow.haloPreset && !barWindow.chromaticFlowEnabled
                    clip: true
                    // A dark muted glass base prevents a red wallpaper from
                    // turning the entire bar into an opaque saturated strip.
                    idleColor: barWindow.chromaticFlowEnabled
                        ? "transparent"
                        : barWindow.haloPreset
                            ? ValoraTheme.backgroundElevated
                            : (ValoraConfig.barShadow ? ValoraTheme.surfaceRaised : ValoraTheme.surface)
                    border.color: barWindow.haloPreset
                        ? ValoraTheme.borderStrong : ValoraTheme.border

                    ValoraBarChromaticWash {
                        visible: barWindow.chromaticFlowEnabled && parent.visible
                            && (!barWindow.panelPreset || parent === panelSurface)
                            && (!barWindow.haloPreset || parent === panelSurface)
                        flow: barFlow
                    }

                    Rectangle {
                        // One restrained highlight, not an animated GPU glow.
                        visible: barWindow.haloPreset && !barWindow.chromaticFlowEnabled
                        anchors.top: parent.top
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.topMargin: 1
                        width: parent.width * 0.32
                        height: 1
                        radius: 1
                        color: ValoraTheme.accent
                        opacity: 0.28
                    }
                }

                // Fine separators are painted only when the three zones
                // have comfortable spacing. No artificial icons, polling or
                // hit-target overlays are added.
                Rectangle {
                    visible: barWindow.haloPreset && barContent.width >= 1100
                        && centerIsland.visible && leftIsland.visible
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: centerIsland.left
                    anchors.rightMargin: barWindow.zoneDividerInset
                    width: 1
                    height: barWindow.zoneDividerHeight
                    radius: 1
                    color: ValoraTheme.borderStrong
                    opacity: 0.52
                }

                Rectangle {
                    visible: barWindow.haloPreset && barContent.width >= 1100
                        && centerIsland.visible && rightIsland.visible
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: centerIsland.right
                    anchors.leftMargin: barWindow.zoneDividerInset
                    width: 1
                    height: barWindow.zoneDividerHeight
                    radius: 1
                    color: ValoraTheme.borderStrong
                    opacity: 0.52
                }

                ValoraSurface {
                    id: leftIsland
                    visible: barWindow.activeLayout.left.length > 0
                    anchors {
                        left: parent.left
                        leftMargin: barContent.sideInset
                        verticalCenter: parent.verticalCenter
                    }
                    width: visible
                        ? Math.min(barContent.sideIslandLimit, Math.max(0, leftRow.implicitWidth + barWindow.effectivePadding * 2))
                        : 0
                    height: visible ? barWindow.podHeight : 0
                    clip: true
                    surfaceRadius: barWindow.effectiveRadius
                    materialOpacity: ValoraConfig.barOpacity
                    raised: !barWindow.chromaticFlowEnabled
                        && !barWindow.haloPreset && ValoraConfig.barShadow
                    transparentIdle: barWindow.chromaticFlowEnabled
                        || barWindow.haloPreset || !barWindow.zoneBackgroundVisible
                    showSheen: !barWindow.chromaticFlowEnabled
                        && barWindow.cinematicPreset && ValoraConfig.barShowBackground
                    showInnerRim: !barWindow.chromaticFlowEnabled && !barWindow.nocturnePreset
                    border.color: barWindow.zoneBackgroundVisible ? ValoraTheme.border : "transparent"
                    // The two wings soften towards the centre of the screen.
                    topLeftRadius: barWindow.nocturnePreset ? 9 : radius
                    bottomLeftRadius: topLeftRadius
                    topRightRadius: barWindow.nocturnePreset ? height / 2 : radius
                    bottomRightRadius: topRightRadius

                    ValoraBarChromaticWash {
                        visible: barWindow.chromaticFlowEnabled && parent.visible
                            && (!barWindow.panelPreset || parent === panelSurface)
                            && (!barWindow.haloPreset || parent === panelSurface)
                        flow: barFlow
                    }

                    // One quiet accent line per floating pod, never an extra
                    // bar/process or an independently positioned widget.
                    Rectangle {
                        visible: barWindow.cinematicPreset && ValoraConfig.barShowBackground
                            && !barWindow.chromaticFlowEnabled
                        anchors.top: parent.top
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: parent.width * 0.22
                        height: 2
                        radius: 1
                        color: ValoraTheme.accent
                        opacity: 0.36
                    }

                    ValoraBarViewport {
                        anchors.fill: parent
                        anchors.leftMargin: barWindow.effectivePadding
                        anchors.rightMargin: barWindow.effectivePadding
                        naturalWidth: leftRow.implicitWidth

                        RowLayout {
                            id: leftRow
                            anchors.fill: parent
                            spacing: barWindow.effectiveModuleSpacing

                            Repeater {
                                model: barWindow.activeLayout.left

                                delegate: ValoraBarModule {
                                    required property var modelData

                                    moduleId: String(modelData)
                                    screen: barWindow.screen
                                    parentWindow: barWindow
                                    hostActive: barWindow.liveContent
                                    showDate: root.showDateConfigured
                                    densityMode: barWindow.moduleDensity
                                    compactClock: barWindow.clockCompact
                                    compactWorkspaces: barWindow.compactWidth
                                    minimalWorkspaces: barWindow.ultraNarrow
                                    canShow: !(barWindow.narrowWidth && moduleId === "tray")
                                        && !(barWindow.ultraNarrow
                                            && (moduleId === "launcher" || moduleId === "system"))
                                    groupStyle: barWindow.groupStyle
                                    showBackground: ValoraConfig.barShowBackground
                                    zoneBackgroundVisible: barWindow.zoneBackgroundVisible
                                    Layout.alignment: Qt.AlignVCenter
                                }
                            }
                        }
                    }
                }

                // Concave shoulders grow into the launcher without enlarging
                // the input mask or moving any module in the bar.
                Loader {
                    active: centerIsland.attachment > 0 && centerIsland.launcherFlare > 0.5 && barWindow.liveContent
                    x: centerIsland.x
                    width: centerIsland.width
                    height: centerIsland.launcherExtension
                    y: centerIsland.y + centerIsland.height - height
                    sourceComponent: Item {
                        id: joint
                        readonly property real flare: centerIsland.launcherFlare
                        Repeater {
                            model: 2
                            delegate: Shape {
                                required property int index
                                x: index ? joint.width : 0
                                width: joint.flare
                                height: joint.height
                                transform: Scale { xScale: index ? 1 : -1 }
                                preferredRendererType: Shape.CurveRenderer
                                ShapePath {
                                    strokeWidth: -1
                                    fillColor: centerIsland.color
                                    startX: 0
                                    startY: 0
                                    PathQuad { x: joint.flare; y: joint.height; controlX: 0; controlY: joint.height }
                                    PathLine { x: 0; y: joint.height }
                                    PathLine { x: 0; y: 0 }
                                }
                                // Only the exterior curve carries a rim:
                                // no vertical line through the joined fill.
                                ShapePath {
                                    strokeWidth: 1
                                    strokeColor: centerIsland.border.color
                                    fillColor: "transparent"
                                    capStyle: ShapePath.FlatCap
                                    startX: 0
                                    startY: 0
                                    PathQuad { x: joint.flare; y: joint.height; controlX: 0; controlY: joint.height }
                                }
                            }
                        }
                    }
                }

                ValoraSurface {
                    id: centerIsland
                    visible: barWindow.activeLayout.center.length > 0
                    // Use the physical layer's integer center, including
                    // odd width budgets in custom horizontal presets.
                    x: Placement.centeredStart(barWindow.width, width) - parent.x
                    // The compositor centers layer windows at logical integer
                    // coordinates. Match the shared attachment line exactly,
                    // including odd pod heights and partial extensions.
                    y: barWindow.launcherDockActive
                        ? Math.floor((parent.height - barWindow.podHeight) / 2)
                        : (parent.height - barWindow.podHeight) / 2
                    readonly property real launcherExtension: barWindow.launcherDockActive
                        ? Placement.launcherExtension(barWindow.dockGeometry, ValoraState.launcherReveal) : 0
                    readonly property real attachment: launcherExtension / barWindow.dockGeometry.launcherStretch
                    readonly property real launcherFlare: Placement.launcherFlare(barWindow.dockGeometry,
                        ValoraState.launcherReveal, width, barWindow.launcherPanelWidth, barWindow.launcherPanelRadius)
                    joinBottom: attachment
                    connectionEdge: "bottom"
                    connectionSpan: width
                    connectionAmount: attachment
                    readonly property bool ownsBackdrop: barWindow.zoneBackgroundVisible || launcherExtension > 0

                    // The size refers to the actual pod, not a configured
                    // guess or another output's current title.
                    property string publishedOutput: ""
                    function publishIslandWidth(): void {
                        const output = barWindow.screen?.name ?? ""
                        if (publishedOutput !== output) {
                            ValoraState.setLauncherIslandWidth(publishedOutput, 0)
                            publishedOutput = output
                        }
                        ValoraState.setLauncherIslandWidth(output, barWindow.canDockLauncher && visible ? width : 0)
                    }
                    onWidthChanged: publishIslandWidth()
                    onVisibleChanged: publishIslandWidth()
                    Component.onCompleted: publishIslandWidth()
                    Component.onDestruction: ValoraState.setLauncherIslandWidth(publishedOutput, 0)
                    Connections {
                        target: barWindow
                        function onCanDockLauncherChanged(): void { centerIsland.publishIslandWidth() }
                    }

                    width: visible
                        ? Math.floor(Math.min(barWindow.centerWidthLimit, Math.max(0, centerRow.implicitWidth + barWindow.effectivePadding * 2)))
                        : 0
                    height: visible ? barWindow.podHeight + launcherExtension : 0
                    clip: true
                    surfaceRadius: barWindow.effectiveRadius
                    materialOpacity: ValoraConfig.barOpacity + (1 - ValoraConfig.barOpacity) * attachment
                    // The connector and the launcher use the same material
                    // rather than joining a raised pod to a darker panel.
                    idleColor: attachment > 0
                        ? (ValoraPerformance.gameModeActive ? Qt.alpha(ValoraTheme.background, 1) : ValoraTheme.surface)
                        : raised ? ValoraTheme.surfaceRaised : transparentIdle ? "transparent" : ValoraTheme.surface
                    raised: !barWindow.chromaticFlowEnabled
                        && !barWindow.haloPreset && ValoraConfig.barShadow
                    transparentIdle: (barWindow.chromaticFlowEnabled && attachment === 0)
                        || barWindow.haloPreset || !ownsBackdrop
                    showSheen: !barWindow.chromaticFlowEnabled
                        && barWindow.cinematicPreset && ValoraConfig.barShowBackground
                    showInnerRim: attachment === 0 && !barWindow.chromaticFlowEnabled && !barWindow.nocturnePreset
                    border.color: ownsBackdrop
                        ? (attachment > 0 ? ValoraTheme.border
                            : barWindow.cinematicPreset || barWindow.nocturnePreset ? ValoraTheme.accentBorder : ValoraTheme.border)
                        : "transparent"

                    ValoraBarChromaticWash {
                        visible: centerIsland.attachment < 1 && barWindow.chromaticFlowEnabled && parent.visible
                            && (!barWindow.panelPreset || parent === panelSurface)
                            && (!barWindow.haloPreset || parent === panelSurface)
                        flow: barFlow
                    }

                    // One quiet accent line per floating pod, never an extra
                    // bar/process or an independently positioned widget.
                    Rectangle {
                        visible: barWindow.cinematicPreset && ValoraConfig.barShowBackground
                            && !barWindow.chromaticFlowEnabled
                        anchors.top: parent.top
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: parent.width * 0.38
                        height: 2
                        radius: 1
                        color: ValoraTheme.accent
                        opacity: 0.85
                    }

                    // This strip is reserved by the launcher handoff. Only the
                    // owning output follows its mode. Keep the clock and the
                    // recording and privacy indicators in their normal slots.
                    Loader {
                        active: centerIsland.launcherExtension > 0 && barWindow.liveContent
                        anchors.bottom: parent.bottom
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.max(0, Math.min(164, parent.width - 26))
                        height: centerIsland.launcherExtension
                        sourceComponent: Item {
                            readonly property real step: width / ValoraSearch.modes.length
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width
                                height: 2
                                radius: 1
                                color: ValoraTheme.border
                            }
                            ValoraSelectionHighlight {
                                stretchAxis: Qt.Horizontal
                                motionAllowed: barWindow.surfaceMotionAllowed
                                destination: Qt.rect(parent.step * ValoraSearch.modeIndex,
                                    Math.round((parent.height - 3) / 2), parent.step, 3)
                            }
                        }
                    }

                    RowLayout {
                        id: centerRow
                        anchors {
                            fill: parent
                            leftMargin: barWindow.effectivePadding
                            rightMargin: barWindow.effectivePadding
                            bottomMargin: centerIsland.launcherExtension
                        }
                        spacing: barWindow.effectiveModuleSpacing

                        Repeater {
                            model: barWindow.activeLayout.center

                            delegate: ValoraBarModule {
                                required property var modelData

                                moduleId: String(modelData)
                                screen: barWindow.screen
                                parentWindow: barWindow
                                hostActive: barWindow.liveContent
                                showDate: root.showDateConfigured
                                densityMode: barWindow.moduleDensity
                                compactClock: barWindow.clockCompact
                                compactWorkspaces: barWindow.compactWidth
                                minimalWorkspaces: barWindow.ultraNarrow
                                canShow: !(barWindow.narrowWidth && moduleId === "tray")
                                    && !(barWindow.ultraNarrow
                                        && (moduleId === "launcher" || moduleId === "system"))
                                groupStyle: barWindow.groupStyle
                                showBackground: ValoraConfig.barShowBackground
                                zoneBackgroundVisible: centerIsland.ownsBackdrop
                                Layout.alignment: Qt.AlignVCenter
                            }
                        }
                    }
                }

                ValoraSurface {
                    id: rightIsland
                    visible: barWindow.activeLayout.right.length > 0
                    anchors {
                        right: parent.right
                        rightMargin: barContent.sideInset + Math.min(barContent.radioShift, Math.max(0, barContent.sideIslandLimit - rightIsland.width))
                        verticalCenter: parent.verticalCenter
                    }
                    width: visible
                        ? Math.min(barContent.sideIslandLimit, Math.max(0, rightRow.implicitWidth + barWindow.effectivePadding * 2))
                        : 0
                    height: visible ? barWindow.podHeight : 0
                    clip: true
                    surfaceRadius: barWindow.effectiveRadius
                    materialOpacity: ValoraConfig.barOpacity
                    raised: !barWindow.chromaticFlowEnabled
                        && !barWindow.haloPreset && ValoraConfig.barShadow
                    transparentIdle: barWindow.chromaticFlowEnabled
                        || barWindow.haloPreset || !barWindow.zoneBackgroundVisible
                    showSheen: !barWindow.chromaticFlowEnabled
                        && barWindow.cinematicPreset && ValoraConfig.barShowBackground
                    showInnerRim: !barWindow.chromaticFlowEnabled && !barWindow.nocturnePreset
                    border.color: barWindow.zoneBackgroundVisible ? ValoraTheme.border : "transparent"
                    // The two wings soften towards the centre of the screen.
                    topLeftRadius: barWindow.nocturnePreset ? height / 2 : radius
                    bottomLeftRadius: topLeftRadius
                    topRightRadius: barWindow.nocturnePreset ? 9 : radius
                    bottomRightRadius: topRightRadius

                    ValoraBarChromaticWash {
                        visible: barWindow.chromaticFlowEnabled && parent.visible
                            && (!barWindow.panelPreset || parent === panelSurface)
                            && (!barWindow.haloPreset || parent === panelSurface)
                        flow: barFlow
                    }

                    // One quiet accent line per floating pod, never an extra
                    // bar/process or an independently positioned widget.
                    Rectangle {
                        visible: barWindow.cinematicPreset && ValoraConfig.barShowBackground
                            && !barWindow.chromaticFlowEnabled
                        anchors.top: parent.top
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: parent.width * 0.22
                        height: 2
                        radius: 1
                        color: ValoraTheme.accent
                        opacity: 0.36
                    }

                    ValoraBarViewport {
                        anchors.fill: parent
                        anchors.leftMargin: barWindow.effectivePadding
                        anchors.rightMargin: barWindow.effectivePadding
                        naturalWidth: rightRow.implicitWidth
                        alignRight: true

                        RowLayout {
                            id: rightRow
                            anchors.fill: parent
                            spacing: barWindow.effectiveModuleSpacing

                            Repeater {
                                model: barWindow.activeLayout.right

                                delegate: ValoraBarModule {
                                    required property var modelData

                                    moduleId: String(modelData)
                                    screen: barWindow.screen
                                    parentWindow: barWindow
                                    hostActive: barWindow.liveContent
                                    showDate: root.showDateConfigured
                                    densityMode: barWindow.moduleDensity
                                    compactClock: barWindow.clockCompact
                                    compactWorkspaces: barWindow.compactWidth
                                    minimalWorkspaces: barWindow.ultraNarrow
                                    canShow: !(barWindow.narrowWidth && moduleId === "tray")
                                        && !(barWindow.ultraNarrow
                                            && (moduleId === "launcher" || moduleId === "system"))
                                    groupStyle: barWindow.groupStyle
                                    showBackground: ValoraConfig.barShowBackground
                                    zoneBackgroundVisible: barWindow.zoneBackgroundVisible
                                    Layout.alignment: Qt.AlignVCenter
                                }
                            }
                        }
                    }
                }
                Loader {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: barWindow.podHeight
                    z: 50
                    active: ValoraConfig.barWinter && (ValoraConfig.barSnow || ValoraConfig.barLights)
                        && barWindow.liveContent && !ValoraPerformance.gameModeActive
                    sourceComponent: ValoraBarWinter {
                        spans: panelSurface.visible
                            ? [[panelSurface.x + panelSurface.radius, panelSurface.x + panelSurface.width - panelSurface.radius]]
                            : ValoraConfig.barStylePreset === "mosaic" && ValoraConfig.barShowBackground
                                ? [[1, width - 1]]
                                : [leftIsland, centerIsland, rightIsland].filter(zone => zone.visible)
                                    .map(zone => [zone.x + zone.radius, zone.x + zone.width - zone.radius])
                    }
                }
            }
        }
    }
}
