import QtQuick
import qs.modules.valora.services
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

import qs.modules.valora.config

Scope {
    id: root

    readonly property var focusedScreen: Quickshell.screens.find(screen => screen.name === Hyprland.focusedMonitor?.name)
        ?? Quickshell.screens[0]

    Component.onDestruction: {
        ValoraDialogs.close("settings")
        ValoraFocusGrab.removeDismissable(panelWindow)
    }

    PanelWindow {
        id: panelWindow

        property bool presented: false
        // Take focus once on a keyboard/IPC open. Return it to the compositor
        // as soon as our surface is active so native file pickers can focus.
        readonly property bool acceptsKeys: visible && ValoraState.settingsOpen
            && !ValoraState.screenLocked && !ValoraState.authenticating
            && !ValoraSeasonalEvents.celebrationVisible && !ValoraFocusGrab.dismissSuppressed
            && !ValoraDialogs.active
        property bool claimFocus: false
        onAcceptsKeysChanged: claimFocus = acceptsKeys && !workspace.Window.active

        visible: presented && !!root.focusedScreen
        screen: root.focusedScreen
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        mask: Region {
            width: ValoraState.settingsOpen && !ValoraDialogs.active ? panelWindow.width : 0
            height: ValoraState.settingsOpen && !ValoraDialogs.active ? panelWindow.height : 0
        }
        WlrLayershell.namespace: "quickshell:valora-settings"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: !acceptsKeys ? WlrKeyboardFocus.None
            : claimFocus ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        function present(): void {
            closeTimer.stop()
            panelWindow.presented = !ValoraState.screenLocked
        }

        function dismissVisual(): void {
            ValoraDialogs.close("settings")
            closeTimer.restart()
        }

        function hide(): void {
            settingsSearch.clear()
            if (ValoraState.settingsOpen)
                ValoraState.setPrimaryOpen("settings", false)
            else
                panelWindow.dismissVisual()
        }

        Component.onCompleted: {
            if (ValoraState.settingsOpen)
                panelWindow.present()
        }

        Connections {
            target: ValoraState

            function onScreenLockedChanged(): void {
                if (!ValoraState.screenLocked) return
                panelWindow.hide()
                panelWindow.presented = false
            }

            function onSettingsOpenChanged(): void {
                if (ValoraState.settingsOpen) {
                    panelWindow.present()
                } else if (panelWindow.presented) {
                    settingsSearch.clear()
                    panelWindow.dismissVisual()
                }
            }
        }

        Timer {
            id: closeTimer
            interval: ValoraMotion.panelHoldDuration
            repeat: false
            onTriggered: panelWindow.presented = false
        }

        onVisibleChanged: {
            if (visible)
                ValoraFocusGrab.addDismissable(panelWindow)
            else
                ValoraFocusGrab.removeDismissable(panelWindow)
        }

        Connections {
            target: ValoraFocusGrab
            function onDismissed(): void { panelWindow.hide() }
        }

        Binding {
            target: ValoraSettingsRouter
            property: "coveredOutputName"
            value: panelWindow.screen?.name ?? ""
            when: panelWindow.visible && transition.visible && transition.mode !== "off"
                && transition.distance >= 0.96
        }

        ValoraSettingsDepth {
            id: transition
            visible: !ValoraDialogs.active
            anchors.fill: parent
            output: panelWindow.screen
            opened: panelWindow.visible && ValoraState.settingsOpen && !ValoraState.screenLocked
            contentReady: contentLoader.status === Loader.Error || contentLoader.item?.pageReady === true
        }

        MouseArea {
            anchors.fill: parent
            onClicked: panelWindow.hide()
        }

        Loader {
            id: openingVisual
            anchors.fill: parent
            z: 110
            active: transition.opened && transition.started && transition.reveal < 1
                && (transition.motion || !transition.contentReady)
            sourceComponent: ValoraSettingsOpening {
                travel: transition.distance
                progress: transition.reveal
                moving: transition.motion
                mark: contentLoader.item?.homeMark ?? null
                leftPanel: railPanel
                rightPanel: mainPanel
            }
        }

        Item {
            id: workspace
            visible: !ValoraDialogs.active
            readonly property real progress: transition.reveal
            readonly property bool compact: width < 900
            readonly property int rail: contentLoader.item?.railWidth ?? (compact ? 58 : 244)
            readonly property int gutter: compact ? 8 : 12
            readonly property int mainOffset: rail + gutter
            readonly property real split: transition.motion ? (1 - progress) * 16 : 0
            width: Math.max(1, Math.min(parent.width - (parent.width < 700 ? 20 : parent.width < 900 ? 32 : 84), 1160))
            height: Math.max(1, Math.min(parent.height - (parent.height < 500 ? 24 : parent.height < 630 ? 44 : 84), 810))
            property real dx: 0
            property real dy: 0
            readonly property real roomX: (parent.width - width) / 2
            readonly property real roomY: (parent.height - height) / 2
            x: roomX + Math.max(-roomX, Math.min(roomX, dx))
            y: roomY + Math.max(-roomY, Math.min(roomY, dy))
            focus: ValoraState.settingsOpen
            Window.onActiveChanged: {
                if (Window.active)
                    Qt.callLater(() => panelWindow.claimFocus = false)
            }
            readonly property real arrival: transition.motion && transition.opened ? progress : 1
            opacity: transition.opened ? Math.min(1, progress * 1.65) : progress
            scale: transition.motion ? 0.955 + progress * 0.045 : 1
            transform: Translate { y: workspace.split }

            // Do not activate controls behind the loading mark.
            MouseArea {
                anchors.fill: parent
                z: 100
                visible: workspace.progress < 0.45
                acceptedButtons: Qt.AllButtons
            }

            ValoraSurface {
                id: railPanel
                x: -workspace.split
                width: workspace.rail
                height: workspace.height
                surfaceRadius: ValoraTheme.radiusHero + ValoraTheme.radiusSmall
                idleColor: Qt.alpha(ValoraTheme.surfaceDeep, 1)
                idleBorderColor: ValoraTheme.border
                showInnerRim: false
                MouseArea { anchors.fill: parent }
            }

            ValoraSurface {
                id: mainPanel
                x: workspace.mainOffset + workspace.split
                width: Math.max(1, workspace.width - workspace.mainOffset)
                height: workspace.height
                surfaceRadius: railPanel.surfaceRadius
                idleColor: Qt.alpha(ValoraTheme.background, 0.98)
                idleBorderColor: ValoraTheme.border
                showInnerRim: false
                MouseArea { anchors.fill: parent }

                Loader {
                    id: wallpaperBackdrop
                    anchors.fill: parent
                    anchors.margins: 1
                    active: panelWindow.presented && ValoraConfig.style.frostedWallpaper === true && !ValoraPerformance.gameModeActive
                    sourceComponent: ValoraGlassBackdrop {
                        outputName: panelWindow.screen?.name ?? ""
                        offset: Qt.point(workspace.x + mainPanel.x + 1, workspace.y + 1)
                        viewport: Qt.size(panelWindow.width, panelWindow.height)
                        paneRadius: Math.max(1, mainPanel.surfaceRadius - 1)
                        paneCorners: Qt.vector4d(Math.max(0, mainPanel.topLeftRadius - 1),
                            Math.max(0, mainPanel.topRightRadius - 1), Math.max(0, mainPanel.bottomRightRadius - 1),
                            Math.max(0, mainPanel.bottomLeftRadius - 1))
                        paneJoins: mainPanel.joinedEdges
                    }
                }
                Rectangle {
                    anchors.fill: wallpaperBackdrop
                    visible: wallpaperBackdrop.item?.ready === true
                    color: Qt.alpha(ValoraTheme.background, 0.26)
                    radius: mainPanel.surfaceRadius - 1
                }
            }

            Loader {
                id: contentLoader
                anchors.fill: parent
                anchors.topMargin: 52
                anchors.bottomMargin: 7
                active: panelWindow.presented
                asynchronous: transition.deferLoading
                sourceComponent: ValoraSettingsContentV3 {
                    opening: transition.motion && !transition.revealed
                    deferLoading: transition.deferLoading
                    flyingHome: openingVisual.active && transition.motion
                    arrival: workspace.arrival
                    gap: workspace.gutter
                    split: workspace.split
                    outputName: panelWindow.screen?.name ?? ""
                    wallpaperPreviewUrl: transition.picture
                    wallpaperTitle: ValoraWallpapers.displayName(transition.path, "")
                    onCurrentPageInfoChanged: if (currentPageInfo?.key === "home") ValoraWallpapers.load()
                }
            }

            Text {
                visible: contentLoader.status === Loader.Error
                anchors.centerIn: mainPanel
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: 14
                color: ValoraTheme.error
                text: qsTr("Could not load settings.")
            }

            Text {
                visible: !workspace.compact
                anchors.left: railPanel.left
                anchors.leftMargin: 21
                y: 17
                width: workspace.rail - 63
                text: qsTr("Settings")
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: 16
                font.weight: Font.DemiBold
                color: ValoraTheme.text
                elide: Text.ElideRight
            }

            ValoraIcon {
                x: railPanel.x + (workspace.compact ? (workspace.rail - width) / 2 : workspace.rail - width - 18)
                y: (52 - height) / 2
                text: "drag_indicator"
                rotation: 90
                iconSize: 18
                color: titleDrag.containsMouse ? ValoraTheme.accent : ValoraTheme.textMuted
            }

            MouseArea {
                id: titleDrag
                width: Math.max(0, settingsSearch.x - 6)
                height: 52
                hoverEnabled: true
                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                property point start
                onPressed: mouse => start = Qt.point(mouse.x, mouse.y)
                onPositionChanged: mouse => {
                    if (!pressed) return
                    workspace.dx = Math.max(-workspace.roomX, Math.min(workspace.roomX, workspace.x - workspace.roomX + mouse.x - start.x))
                    workspace.dy = Math.max(-workspace.roomY, Math.min(workspace.roomY, workspace.y - workspace.roomY + mouse.y - start.y))
                }
                onDoubleClicked: { workspace.dx = 0; workspace.dy = 0 }
            }

            ValoraIconButton {
                z: 50
                anchors { top: parent.top; right: mainPanel.right; topMargin: 12; rightMargin: 50 }
                buttonSize: 32
                iconSize: 16
                icon: "undo"
                Accessible.name: qsTr("Undo last control change")
                transparentIdle: true
                enabled: ValoraConfig.lastControlEdit !== null
                onClicked: ValoraConfig.undoControlEdit()
            }

            ValoraSettingsSearch {
                id: settingsSearch
                // The workspace is a plain Item so it can reclaim focus on
                // Esc. A focus scope would forward it to the same input.
                onDismissed: workspace.forceActiveFocus()
                visible: true
                z: 50
                width: Math.max(72, mainPanel.width - (workspace.compact ? 104 : 114))
                maximumResultsHeight: Math.max(120, workspace.height - 110)
                height: 36
                anchors {
                    top: parent.top
                    right: mainPanel.right
                    topMargin: 10
                    rightMargin: workspace.compact ? 90 : 92
                }
            }

            Connections {
                target: ValoraSettingsRouter
                function onPageRequested(): void {
                    if (settingsSearch.active)
                        settingsSearch.dismiss()
                }
            }

            ValoraIconButton {
                z: 50
                anchors {
                    top: parent.top
                    right: mainPanel.right
                    topMargin: 12
                    rightMargin: 14
                }
                buttonSize: 32
                iconSize: 17
                icon: "close"
                Accessible.name: qsTr("Close")
                transparentIdle: true
                showSheen: false
                onClicked: panelWindow.hide()
            }

            Keys.onPressed: event => {
                if ((event.modifiers & Qt.ControlModifier) && (event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown)) {
                    contentLoader.item?.stepPage(event.key === Qt.Key_PageDown ? 1 : -1)
                    event.accepted = true
                } else if (settingsSearch.visible && (event.modifiers & Qt.ControlModifier)
                        && (event.key === Qt.Key_F || event.key === Qt.Key_K)) {
                    settingsSearch.focusSearch()
                    event.accepted = true
                } else if (event.key === Qt.Key_Escape) {
                    if (settingsSearch.visible && settingsSearch.query.length > 0) {
                        settingsSearch.clear()
                        workspace.forceActiveFocus()
                    } else if (ValoraMonitorManager.pending) {
                        ValoraMonitorManager.revertTemporary()
                    } else {
                        panelWindow.hide()
                    }
                    event.accepted = true
                } else if (workspace.activeFocus && panelWindow.acceptsKeys
                        && event.text.trim().length > 0
                        && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
                        && event.text.charCodeAt(0) >= 32 && event.text.charCodeAt(0) !== 127) {
                    settingsSearch.beginSearch(event.text)
                    event.accepted = true
                }
            }
        }
    }
}
