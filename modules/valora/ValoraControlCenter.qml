pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

import qs.modules.valora.config
import qs.modules.valora.services
import "ValoraPanelPlacement.js" as Placement

Scope {
    id: root

    // Keep the output and anchor stable during the exit animation even
    // when the global request has already been cleared.
    property var presentationRequest: null
    readonly property var focusedScreen: presentationRequest?.output
        ? Quickshell.screens.find(screen => screen.name === presentationRequest.output)
        : Quickshell.screens.find(screen => screen.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    readonly property string currentBarEdge: ValoraConfig.barVertical
        ? (ValoraConfig.barRight ? "right" : "left") : (ValoraConfig.barBottom ? "bottom" : "top")
    readonly property bool attached: !!presentationRequest?.anchor && ValoraState.barOpen
        && presentationRequest.anchor.edge === currentBarEdge
    property string section: "controls"
    readonly property bool controlsVisible: expanded || section === "controls"
    readonly property bool miniPlayer: !expanded && section === "controls" && ValoraMedia.available
    readonly property bool mediaVisible: expanded || section === "media" || miniPlayer
    readonly property bool activityVisible: expanded || section === "activity"

    function chooseSection(next: string): void {
        if (!["controls", "media", "activity"].includes(next))
            return
        section = next
        quickControls.pickerMode = ""
        panelScroll.contentY = 0
    }

    function acceptRequest(): void {
        if (!ValoraState.controlCenterOpen)
            return
        presentationRequest = ValoraState.controlCenterRequest
        expanded = false
        chooseSection(presentationRequest?.section ?? "controls")
    }

    onFocusedScreenChanged: {
        if (!focusedScreen && ValoraState.controlCenterOpen && presentationRequest?.output)
            ValoraState.setPrimaryOpen("controlCenter", false)
    }
    readonly property string profileDisplayName: String(ValoraConfig.profileDisplayName ?? "").trim()
    readonly property string systemIdentity: {
        const user = String(ValoraSystemInfo.username ?? "").trim()
        const host = String(ValoraSystemInfo.hostname ?? "").trim()
        if (user.length > 0 && host.length > 0)
            return user + " @ " + host
        return host.length > 0 ? host : user
    }
    readonly property bool privacyActive: ValoraPrivacy.recordingActive
        || ValoraPrivacy.cameraActive
        || ValoraPrivacy.microphoneActive
    // All dimensions are logical Wayland pixels. Never size a floating layer
    // beyond the currently focused output (including fractional scaling).
    readonly property int screenWidth: Math.max(1, Math.round(root.focusedScreen?.width ?? 1600))
    readonly property int screenHeight: Math.max(1, Math.round(root.focusedScreen?.height ?? 900))
    readonly property var fallbackPlacement: Placement.systemPanel(screenWidth, screenHeight,
        ValoraConfig.barVertical, ValoraConfig.barRight, ValoraConfig.barBottom, ValoraConfig.barHeight, 0)
    readonly property var placement: root.attached
        ? Placement.controlDockLimits(screenWidth, screenHeight, presentationRequest.anchor)
        : fallbackPlacement
    readonly property var dockPlacement: root.attached ? Placement.controlDockPanel(screenWidth, screenHeight,
        presentationRequest.anchor, panelWidth, panelHeight) : fallbackPlacement
    property bool expanded: false
    readonly property int panelWidth: Math.max(1, Math.min(root.placement.width,
        !root.expanded ? 428 : Math.min(1240, Math.max(820, Math.round(root.screenWidth * 0.81)))))
    // Reserve the live transport and privacy row before clamping to
    // the output. Keep both reachable in the scroller on short outputs.
    readonly property int controlsHeight: 462 + (miniPlayer ? 64 : 0) + (privacyActive ? 32 + gap : 0)
    readonly property int panelHeight: Math.max(1, Math.min(root.placement.height,
        !root.expanded ? (section === "controls" ? controlsHeight : section === "media" ? 530 : 580) : 760))
    // Give each lane at least 300 logical pixels. A 1280px output can
    // show the whole dashboard without scrolling past a full-width spacer.
    readonly property int dashboardColumns: panelWidth < 740 ? 1 : panelWidth < 980 ? 2 : 3
    readonly property bool compactPanel: root.dashboardColumns === 1
    readonly property bool shortDashboard: expanded && panelHeight < 610
    readonly property int inset: expanded && !shortDashboard ? ValoraTheme.spacingLarge : 8
    readonly property int gap: expanded ? ValoraTheme.spacing : 6
    readonly property date now: timeSource.now

    ValoraTimeSource {
        id: timeSource
        running: ValoraState.controlCenterOpen
    }

    Connections {
        target: ValoraState

        function onFocusPowerActions(): void { Qt.callLater(() => powerStrip.focusActions()) }
        function onControlCenterRequestChanged(): void {
            if (ValoraState.controlCenterOpen && ValoraState.controlCenterRequest)
                root.acceptRequest()
        }
        function onScreenLockedChanged(): void {
            if (ValoraState.screenLocked) {
                openRefresh.stop()
                closeHold.stop()
                panelWindow.heldVisible = false
                quickControls.pickerMode = ""
                panelSurface.entered = false
                ValoraFocusGrab.removeDismissable(panelWindow)
                panelWindow.hide()
            }
        }

        function onControlCenterOpenChanged(): void {
            if (ValoraState.controlCenterOpen) {
                root.acceptRequest()
                closeHold.stop()
                openRefresh.stop()
                panelScroll.contentY = 0
                const firstPresentation = !panelWindow.heldVisible
                panelWindow.heldVisible = true
                if (firstPresentation)
                    panelSurface.entered = false
                ValoraFocusGrab.addDismissable(panelWindow)
                Qt.callLater(() => {
                    if (!ValoraState.controlCenterOpen)
                        return
                    panelSurface.entered = true
                    panelSurface.forceActiveFocus()
                    openRefresh.restart()
                })
            } else if (panelWindow.heldVisible) {
                openRefresh.stop()
                quickControls.pickerMode = ""
                panelSurface.entered = false
                ValoraFocusGrab.removeDismissable(panelWindow)
                closeHold.restart()
            }
        }
    }

    Component.onDestruction: ValoraFocusGrab.removeDismissable(panelWindow)

    PanelWindow {
        id: panelWindow

        property bool heldVisible: false

        visible: heldVisible && !!root.focusedScreen && !ValoraState.screenLocked
        screen: root.focusedScreen
        exclusiveZone: 0
        exclusionMode: root.attached ? ExclusionMode.Ignore : ExclusionMode.Normal
        implicitWidth: root.panelWidth
        implicitHeight: root.panelHeight
        mask: Region {
            width: ValoraState.controlCenterOpen && !ValoraState.screenLocked ? panelWindow.width : 0
            height: ValoraState.controlCenterOpen && !ValoraState.screenLocked ? panelWindow.height : 0
        }
        color: "transparent"

        WlrLayershell.namespace: "quickshell:valora-control-center"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: ValoraState.controlCenterOpen && !ValoraState.screenLocked
            ? WlrKeyboardFocus.OnDemand
            : WlrKeyboardFocus.None

        anchors {
            top: !root.dockPlacement.bottom
            bottom: root.dockPlacement.bottom
            right: root.dockPlacement.right
            left: !root.dockPlacement.right
        }
        margins {
            top: root.dockPlacement.topMargin
            bottom: root.dockPlacement.bottomMargin
            right: root.dockPlacement.rightMargin
            left: root.dockPlacement.leftMargin
        }

        function hide(): void {
            if (ValoraState.controlCenterOpen)
                ValoraState.setPrimaryOpen("controlCenter", false)
        }

        function openSurface(surfaceId: string): void {
            ValoraState.setPrimaryOpen(surfaceId, true)
        }

        function openTransient(surfaceId: string): void {
            panelWindow.hide()
            Qt.callLater(() => ValoraState.setSurfaceOpen(surfaceId, true))
        }

        Component.onCompleted: {
            if (ValoraState.controlCenterOpen) {
                root.acceptRequest()
                heldVisible = true
                ValoraFocusGrab.addDismissable(panelWindow)
                Qt.callLater(() => {
                    if (!ValoraState.controlCenterOpen)
                        return
                    panelSurface.entered = true
                    panelSurface.forceActiveFocus()
                    openRefresh.restart()
                })
            }
        }

        Connections {
            target: ValoraFocusGrab
            function onDismissed(): void { panelWindow.hide() }
        }

        // Keep command/process work off the interaction-to-first-frame path.
        // Services already maintain cached state through their native monitors;
        // this delayed pass only repairs anything that changed while hidden.
        Timer {
            id: openRefresh
            interval: 90
            repeat: false
            onTriggered: {
                if (!ValoraState.controlCenterOpen)
                    return
                ValoraSessionWarnings.refresh()
                ValoraAudio.refresh()
                ValoraNetwork.refresh()
                ValoraBluetooth.refresh()
                ValoraEasyEffects.refresh()
                ValoraPerformance.refreshGameMode()
            }
        }

        Timer {
            id: closeHold
            interval: ValoraMotion.panelHoldDuration
            repeat: false
            onTriggered: panelWindow.heldVisible = false
        }

        ValoraPanelChrome {
            id: panelSurface
            idleColor: opaqueFallback ? Qt.alpha(matte, 1) : Qt.alpha(ValoraTheme.surface, 0.98)
            entered: false
            // The compact drawer grows back toward the actual module it
            // came from, rather than always emerging from a screen corner.
            transformOrigin: root.dockPlacement.enterX < 0 ? Item.Left
                : root.dockPlacement.enterX > 0 ? Item.Right
                : root.dockPlacement.enterY > 0 ? Item.Bottom : Item.Top
            entryOffset: Qt.point(root.dockPlacement.enterX, root.dockPlacement.enterY)
            anchors.fill: parent
            focus: ValoraState.controlCenterOpen
            enabled: ValoraState.controlCenterOpen

            // One wallpaper texture behind the entire panel. Avoid a layer
            // and blur pass per card. Matte and software paths stay solid.
            Loader {
                anchors.fill: parent
                anchors.margins: 1
                active: panelWindow.visible && !ValoraState.screenLocked && ValoraTheme.material !== "off"
                    && !panelSurface.opaqueFallback && !ValoraMotion.conserving
                    && GraphicsInfo.api !== GraphicsInfo.Software
                asynchronous: true
                sourceComponent: ValoraGlassBackdrop {
                    transientPanel: true
                    transientSand: true
                    outputName: panelWindow.screen?.name ?? ""
                    viewport: Qt.size(root.screenWidth, root.screenHeight)
                    offset: Qt.point((root.dockPlacement.right
                        ? root.screenWidth - panelWindow.width - root.dockPlacement.rightMargin
                        : root.dockPlacement.leftMargin) + 1,
                        (root.dockPlacement.bottom
                        ? root.screenHeight - panelWindow.height - root.dockPlacement.bottomMargin
                        : root.dockPlacement.topMargin) + 1)
                    paneRadius: Math.max(1, panelSurface.surfaceRadius - 1)
                    paneCorners: Qt.vector4d(Math.max(0, panelSurface.topLeftRadius - 1),
                        Math.max(0, panelSurface.topRightRadius - 1), Math.max(0, panelSurface.bottomRightRadius - 1),
                        Math.max(0, panelSurface.bottomLeftRadius - 1))
                    paneJoins: panelSurface.joinedEdges
                    opacity: ready && !fallback ? 1 : 0
                    Behavior on opacity {
                        enabled: ValoraMotion.panelMotionEnabled
                        NumberAnimation { duration: ValoraMotion.micro; easing.type: ValoraMotion.easeEnter }
                    }
                }
            }

            // A small accent marker, aligned to the invoking module, makes
            // the relationship visible without a separate capsule/backdrop.
            Rectangle {
                visible: root.attached && panelSurface.reveal > 0
                readonly property bool horizontal: !ValoraConfig.barVertical
                width: horizontal ? 30 : 3
                height: horizontal ? 3 : 30
                radius: 1.5
                color: Qt.alpha(ValoraTheme.accent, 0.8)
                x: horizontal ? Math.max(0, Math.min(parent.width - width,
                    root.dockPlacement.anchorPosition - width / 2))
                    : (root.dockPlacement.right ? parent.width - width - 1 : 1)
                y: horizontal ? (root.dockPlacement.bottom ? parent.height - height - 1 : 1)
                    : Math.max(0, Math.min(parent.height - height,
                        root.dockPlacement.anchorPosition - height / 2))
            }

            // The switcher moves between the dashboard, fixed footer and
            // scrollable footer. Only the visible placement instantiates it.
            Component {
                id: sceneSwitcherComponent
                ValoraSceneSwitcher { enabled: powerStrip.pending < 0 }
            }

            Loader {
                id: sceneDock
                active: !root.expanded && root.controlsVisible && !quickControls.pickerOpen && root.panelHeight >= 400
                visible: active
                sourceComponent: sceneSwitcherComponent
                anchors.bottom: powerStrip.top
                anchors.bottomMargin: root.gap
                anchors.horizontalCenter: parent.horizontalCenter
                width: powerStrip.width
            }

            ValoraPowerStrip {
                id: powerStrip
                anchors {
                    bottom: parent.bottom
                    horizontalCenter: parent.horizontalCenter
                    bottomMargin: root.inset
                }
                width: Math.min(540, Math.max(1, parent.width - 2 * root.inset))
                enabled: ValoraState.controlCenterOpen && !ValoraState.screenLocked
                warning: ValoraSessionWarnings.packageManagerRunning || ValoraSessionWarnings.downloadRunning
                onExecute: key => {
                    if (!enabled) return
                    panelWindow.hide()
                    switch (key) {
                    case "lock": ValoraSession.lock(); break
                    case "sleep": ValoraSession.suspend(); break
                    case "hibernate": ValoraSession.hibernate(); break
                    case "logout": ValoraSession.logout(); break
                    case "reboot": ValoraSession.reboot(); break
                    case "shutdown": ValoraSession.poweroff(); break
                    }
                }
            }

            Flickable {
                id: panelScroll
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: sceneDock.visible ? sceneDock.top : powerStrip.top
                enabled: powerStrip.pending < 0
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                contentWidth: width
                contentHeight: contentLayout.y + contentLayout.height + root.inset

                ValoraFocusReveal { boundary: panelScroll; nested: true; margin: root.gap }

                Controls.ScrollBar.vertical: Controls.ScrollBar {
                    policy: panelScroll.contentHeight > panelScroll.height
                        ? Controls.ScrollBar.AsNeeded : Controls.ScrollBar.AlwaysOff
                }

                ColumnLayout {
                    id: contentLayout
                    x: root.inset
                    y: root.inset
                    width: Math.max(1, panelScroll.width - 2 * root.inset)
                    height: Math.max(implicitHeight, panelScroll.height - 2 * root.inset)
                    spacing: root.gap

                    ValoraControlCenterHeader {
                        Layout.fillWidth: true
                        Layout.preferredHeight: implicitHeight

                        drawer: !root.expanded
                        expanded: root.expanded
                        recording: ValoraRecorder.ownedRecording
                        onCaptureRequested: {
                            if (ValoraRecorder.busy)
                                ValoraRecorder.stop()
                            else
                                panelWindow.openTransient("regionSelector")
                        }
                        onLayoutRequested: {
                            root.expanded = !root.expanded
                            panelScroll.contentY = 0
                        }
                        identityText: root.profileDisplayName.length > 0
                            ? root.profileDisplayName : String(ValoraSystemInfo.username || root.systemIdentity)
                        avatarSource: ValoraPaths.fileUrl(ValoraConfig.profileAvatarPath)
                        timeText: Qt.formatTime(root.now, ValoraConfig.barClock24Hour ? "HH:mm" : "h:mm AP")
                        dateText: root.now.toLocaleDateString(Qt.locale(ValoraLocale.language), "ddd, d MMM") + (ValoraWeather.available ? " · " + ValoraWeather.temperature : "")

                        onLauncherRequested: panelWindow.openSurface("launcher")
                        onSettingsRequested: panelWindow.openSurface("settings")
                    }

                    ValoraControlCenterSections {
                        id: sections
                        visible: !root.expanded && !quickControls.pickerOpen
                        Layout.fillWidth: true
                        Layout.preferredHeight: visible ? implicitHeight : 0
                        section: root.section
                        unread: ValoraNotifications.unread
                        onChosen: next => root.chooseSection(next)
                    }

                    GridLayout {
                        id: dashboard
                        Layout.fillWidth: true
                        Layout.fillHeight: !root.compactPanel || !root.expanded
                        // One column on compact outputs, two balanced lanes on
                        // medium displays, and a dedicated activity lane when
                        // the output can support three cards without squeezing.
                        // Resize the Wayland layer once. Only the contents
                        // settle, so the existing controls retain focus.
                        property real expansion: root.expanded ? 1 : 0
                        readonly property real travel: ValoraMotion.panelTransformEnabled
                            ? Math.sin(Math.PI * expansion) * ValoraMotion.strength : 0
                        opacity: 1 - travel * 0.14
                        transform: Translate { y: dashboard.travel * 6 }
                        Behavior on expansion {
                            enabled: dashboard.visible && ValoraMotion.panelTransformEnabled
                            NumberAnimation {
                                duration: ValoraMotion.panelEnterDuration
                                easing.type: ValoraMotion.easeEmphasized
                            }
                        }
                        columns: root.dashboardColumns
                        rowSpacing: root.gap
                        columnSpacing: ValoraTheme.spacing

                        ValoraSurface {
                            visible: root.controlsVisible
                            readonly property int padding: root.expanded ? ValoraTheme.spacing : 0
                            transparentIdle: !root.expanded
                            Layout.preferredWidth: root.compactPanel ? -1 : 430
                            Layout.fillWidth: true
                            // A Bluetooth/Wi-Fi picker needs the whole row;
                            // there is still only one live Quick Controls tree.
                            Layout.columnSpan: quickControls.pickerOpen && !root.compactPanel ? root.dashboardColumns : 1
                            Layout.fillHeight: !root.compactPanel
                            Layout.maximumHeight: !root.expanded ? quickControls.implicitHeight + 2 * padding : Infinity
                            Layout.preferredHeight: quickStack.implicitHeight + 2 * padding
                            Layout.minimumWidth: 0
                            surfaceRadius: ValoraTheme.radiusHero
                            raised: root.expanded
                            showSheen: root.expanded
                            showInnerRim: root.expanded
                            idleColor: ValoraTheme.surfaceRaised
                            idleBorderColor: ValoraTheme.borderFaint

                            ColumnLayout {
                                id: quickStack
                                anchors.fill: parent
                                anchors.margins: parent.padding
                                spacing: ValoraTheme.spacingSmall

                                RowLayout {
                                    visible: root.expanded && !root.shortDashboard && !quickControls.pickerOpen
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: visible ? 30 : 0

                                    Text {
                                        text: qsTr("Quick Controls")
                                        color: ValoraTheme.text
                                        font.pixelSize: ValoraTheme.typeClock
                                        font.weight: Font.DemiBold
                                    }

                                    Item { Layout.fillWidth: true }

                                    Text {
                                        text: ValoraScenes.autoSceneActive ? qsTr("Automatic") : qsTr("Manual")
                                        color: ValoraScenes.autoSceneActive ? ValoraTheme.accent : ValoraTheme.textFaint
                                        font.pixelSize: ValoraTheme.typeLabel
                                        font.weight: Font.Medium
                                    }
                                }

                                ValoraQuickControls {
                                    id: quickControls
                                    sceneControls: sceneSwitcherComponent
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: implicitHeight
                                    screen: panelWindow.screen
                                    tileColumns: 2
                                    drawer: !root.expanded
                                    condensed: root.shortDashboard
                                    showTileLabels: root.expanded || root.panelWidth >= 390
                                    onPickerModeChanged: panelScroll.contentY = 0
                                }

                                Item { Layout.fillHeight: true }
                            }
                        }

                        ColumnLayout {
                            visible: root.mediaVisible && !quickControls.pickerOpen
                            Layout.preferredWidth: root.compactPanel ? -1 : (visible ? 320 : 0)
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            Layout.fillHeight: !root.compactPanel
                            spacing: ValoraTheme.spacing

                            ValoraControlCenterMediaCard {
                                compact: root.miniPlayer
                                Layout.fillWidth: true
                                Layout.preferredHeight: implicitHeight

                                mediaAvailable: ValoraMedia.available
                                playing: ValoraMedia.isPlaying
                                canGoPrevious: ValoraMedia.canGoPrevious
                                canTogglePlaying: ValoraMedia.canTogglePlaying
                                canGoNext: ValoraMedia.canGoNext
                                hasDuration: ValoraMedia.length > 0
                                canSeek: ValoraMedia.canSeek
                                progress: ValoraMedia.progress
                                artUrl: ValoraMedia.artUrl
                                playerName: ValoraMedia.available ? ValoraMedia.playerName : ""
                                title: ValoraMedia.available && ValoraMedia.title.length > 0
                                    ? ValoraMedia.title : qsTr("Nothing playing")
                                subtitle: ValoraMedia.available
                                    ? (ValoraMedia.artist.length > 0 ? ValoraMedia.artist : ValoraMedia.playerName)
                                    : qsTr("Media controls")
                                elapsedText: ValoraMedia.length > 0
                                    ? ValoraMedia.formatTime(ValoraMedia.position)
                                    : "--:--"
                                totalText: ValoraMedia.length > 0
                                    ? ValoraMedia.formatTime(ValoraMedia.length)
                                    : "—"

                                onOpenRequested: ValoraState.toggleSurface("mediaOverlay")
                                onSeekRequested: ratio => ValoraMedia.seekRatio(ratio)
                                onPreviousRequested: ValoraMedia.previous()
                                onTogglePlayingRequested: ValoraMedia.togglePlaying()
                                onNextRequested: ValoraMedia.next()
                            }

                            ValoraControlCenterActionDock {
                                visible: !root.miniPlayer
                                Layout.fillWidth: true
                                Layout.preferredHeight: implicitHeight
                                Layout.fillHeight: !root.compactPanel

                                recording: ValoraRecorder.ownedRecording
                                elapsed: ValoraRecorder.elapsedText
                                onScreenshotRequested: panelWindow.openTransient("regionSelector")
                                onRecordingRequested: {
                                    if (ValoraRecorder.busy) {
                                        ValoraRecorder.stop()
                                    } else {
                                        panelWindow.hide()
                                        Qt.callLater(() => ValoraRecorder.startRegion(false))
                                    }
                                }
                                onTranslatorRequested: panelWindow.openSurface("screenTranslator")
                                onOskRequested: panelWindow.openTransient("osk")
                                onWallpaperRequested: panelWindow.openSurface("wallpaper")
                                onClipboardRequested: ValoraState.openClipboardSearch()
                            }

                        }

                        ValoraNotificationCenter {
                            visible: root.activityVisible && !quickControls.pickerOpen
                            Layout.fillWidth: true
                            Layout.columnSpan: root.dashboardColumns === 2 ? 2 : 1
                            Layout.preferredWidth: root.compactPanel ? -1 : 280
                            Layout.fillHeight: !root.compactPanel || !root.expanded
                            Layout.preferredHeight: !root.expanded ? Math.max(160, Math.min(350, root.panelHeight - 170))
                                : root.dashboardColumns === 3 ? 250 : 208
                            Layout.minimumWidth: 0
                        }
                    }

                    Loader {
                        active: !root.expanded && root.controlsVisible && !quickControls.pickerOpen && !sceneDock.active
                        visible: active
                        sourceComponent: sceneSwitcherComponent
                        Layout.fillWidth: true
                        Layout.preferredHeight: visible ? implicitHeight : 0
                    }

                    ValoraControlCenterFooter {
                        visible: root.expanded || root.privacyActive
                        Layout.fillWidth: true
                        Layout.preferredHeight: implicitHeight
                        privacyActive: root.privacyActive
                        systemIdentity: root.systemIdentity

                        onReloadRequested: ValoraSession.reloadDesktop()
                        onCloseRequested: panelWindow.hide()
                    }
                }
            }

            // Mark the boundary with the fixed power controls when there
            // is more to scroll. The fade consumes no pointer input.
            Rectangle {
                anchors.bottom: panelScroll.bottom
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.max(0, panelScroll.width - 2 * root.inset)
                height: 24
                visible: !panelScroll.atYEnd
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.alpha(panelSurface.color, 0) }
                    GradientStop { position: 1; color: panelSurface.color }
                }
            }

            Keys.onPressed: event => {
                if (event.key !== Qt.Key_Escape)
                    return
                if (powerStrip.pending >= 0) {
                    powerStrip.cancel()
                    event.accepted = true
                    return
                }
                if (quickControls.pickerOpen) {
                    quickControls.pickerMode = ""
                    event.accepted = true
                    return
                }
                panelWindow.hide()
                event.accepted = true
            }
        }
    }
}
