pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.modules.valora.config
import qs.modules.valora.services

// Shared renderer for horizontal and vertical registered bar modules. Geometry
// stays in the host bars; this component owns orientation-specific presentation
// and native service interaction for each stable module id.
Item {
    id: root

    required property string moduleId
    property string orientation: "horizontal"
    property var screen: null
    property var parentWindow: null
    property bool hostActive: true
    property bool showDate: ValoraConfig.barShowDate
    property string densityMode: "full"
    property bool compactClock: false
    property bool compactWorkspaces: false
    property bool minimalWorkspaces: false
    property bool canShow: true
    property string groupStyle: ValoraConfig.barGroupStyle
    property bool showBackground: ValoraConfig.barShowBackground
    property bool zoneBackgroundVisible: false

    readonly property bool mosaic: !root.vertical && ValoraConfig.barStylePreset === "mosaic"
    readonly property bool showReadout: root.mosaic && root.densityMode === "full"
        && (root.screen?.width ?? 0) >= 1180
    readonly property bool vertical: orientation === "vertical"
    readonly property bool known: ValoraBarModuleRegistry.supports(moduleId, orientation)
    readonly property bool searchAttached: !root.vertical && root.parentWindow?.launcherDockActive === true
    readonly property bool searchMode: root.searchAttached && !ValoraContext.privacyActive
    readonly property bool chromaticBackground: !root.vertical
        && root.showBackground && ValoraConfig.barChromaticFlow
    readonly property bool individualSurface: root.showBackground
        // Context owns its interactive background and privacy/event state.
        // A second module surface behind it looks like nested pills.
        && root.moduleId !== "separator" && root.moduleId !== "context"
        && (root.groupStyle === "separated" || root.groupStyle === "segmented")
    readonly property int individualPadding: root.individualSurface
        ? (root.groupStyle === "segmented" ? 2 : 4)
        : 0
    // Read only implicit geometry from the loaded component. Reading item.width
    // here while the Loader is sized by this host creates a circular dependency
    // that can leave the Loader at 0x0 even though the surrounding bar island is
    // visible. The fallback keeps first-frame geometry stable until loading ends.
    readonly property real loadedWidth: Number(contentLoader.item?.implicitWidth ?? 0)
    readonly property real loadedHeight: Number(contentLoader.item?.implicitHeight ?? 0)

    function fallbackWidth(id: string): real {
        if (root.vertical)
            return 36
        switch (id) {
        case "launcher": return 30
        case "workspaces": return root.minimalWorkspaces ? 28 : root.compactWorkspaces ? 76
            : Math.max(28, Math.min(260, ValoraConfig.barWorkspaceCount * 23 + 4))
        case "context": return root.densityMode === "icon" || ValoraContext.mode === "idle" ? 42
            : root.densityMode === "compact" ? 154 : 188
        case "tray": return 0
        case "system": return 54
        case "clock": return root.compactClock || !root.showDate ? 48 : 98
        case "control": return 30
        case "separator": return 1
        default: return 0
        }
    }

    function fallbackHeight(id: string): real {
        if (root.vertical)
            return id === "separator" ? 1 : 36
        switch (id) {
        case "context": return 38
        case "separator": return 15
        case "workspaces": return 28
        default: return 30
        }
    }

    implicitWidth: (moduleId === "context" && contentLoader.item
        ? root.loadedWidth : Math.max(root.loadedWidth, root.fallbackWidth(root.moduleId))) + root.individualPadding * 2
    implicitHeight: Math.max(root.loadedHeight, root.fallbackHeight(root.moduleId)) + root.individualPadding * 2
    width: implicitWidth
    height: implicitHeight
    Layout.preferredWidth: implicitWidth
    Layout.minimumWidth: !root.vertical && root.moduleId === "clock" ? implicitWidth : 0
    Layout.preferredHeight: root.mosaic ? 36 : implicitHeight
    // Item.visible inherits the host visibility. Reading it back here can
    // permanently hide a loaded module after the bar has been hidden.
    visible: root.canShow && root.known
        && contentLoader.status !== Loader.Error
        && (moduleId !== "bluetooth" || ValoraBluetooth.available)
        && (moduleId !== "tray" || loadedWidth > 0)

    function requestRadioPanel(mode: string): void {
        // Layer-shell already reserves the normal bar area. Only compensate
        // for its thickness in modes where the bar does not reserve space.
        const host = root.parentWindow
        const inset = host && host.exclusiveZone <= 0
            ? Math.round(root.vertical ? host.width : host.height) : 0
        ValoraState.showRadioPicker(mode, root.screen?.name ?? "", inset)
    }

    function activateContextPrimary(): void {
        if (root.searchMode) {
            ValoraState.setPrimaryOpen("launcher", false)
            return
        }
        switch (ValoraContext.mode) {
        case "recording":
            if (ValoraRecorder.ownedRecording)
                ValoraRecorder.stop()
            else
                root.requestControlCenter("controls")
            break
        case "media":
            ValoraState.toggleSurface("mediaOverlay")
            break
        case "timer":
            ValoraState.toggleFocus()
            break
        case "notification":
            root.requestControlCenter("activity")
            break
        case "window":
            ValoraState.togglePrimary("overview")
            break
        default:
            root.requestControlCenter("controls")
            break
        }
    }

    function controlAnchor(trigger): var {
        const host = root.parentWindow
        if (!host || !root.screen)
            return null
        // mapToItem(null, ...) gives the scene coordinates within this layer,
        // not global compositor coordinates (which would break on a second output).
        const origin = trigger ?? root
        const middle = origin.mapToItem(null, origin.width / 2, origin.height / 2)
        const edge = root.vertical ? (ValoraConfig.barRight ? "right" : "left")
            : (ValoraConfig.barBottom ? "bottom" : "top")
        const clearance = root.vertical ? Math.max(0, host.barThickness + host.outerGap)
            : Math.max(0, host.outerGap + Math.floor((host.dockGeometry?.baseHeight + host.dockGeometry?.podHeight) / 2))
        if (!Number.isFinite(clearance))
            return null
        return { edge: edge, center: root.vertical ? middle.y : middle.x,
            clearance: clearance, module: root.moduleId }
    }

    function requestControlCenter(section: string, trigger = null, keepOpen = false): void {
        const anchor = root.controlAnchor(trigger)
        if (!anchor) {
            if (keepOpen)
                ValoraState.setPrimaryOpen("controlCenter", true)
            else
                ValoraState.togglePrimary("controlCenter")
            return
        }
        ValoraState.showControlCenter(root.screen.name, anchor, section, keepOpen)
    }

    function componentFor(id: string): Component {
        if (root.vertical) {
            switch (id) {
            case "launcher": return verticalLauncherComponent
            case "workspaces": return verticalWorkspacesComponent
            case "context": return verticalContextComponent
            case "network": return verticalNetworkComponent
            case "bluetooth": return verticalBluetoothComponent
            case "notifications": return verticalNotificationsComponent
            case "clock": return verticalClockComponent
            case "audio": return verticalAudioComponent
            case "control": return verticalControlComponent
            case "session": return verticalSessionComponent
            case "separator": return verticalSeparatorComponent
            default: return null
            }
        }

        switch (id) {
        case "settings": return settingsComponent
        case "network": return verticalNetworkComponent
        case "bluetooth": return verticalBluetoothComponent
        case "notifications": return verticalNotificationsComponent
        case "audio": return verticalAudioComponent
        case "session": return verticalSessionComponent
        case "launcher": return launcherComponent
        case "workspaces": return workspacesComponent
        case "context": return contextComponent
        case "tray": return trayComponent
        case "system": return systemComponent
        case "clock": return clockComponent
        case "control": return controlComponent
        case "separator": return separatorComponent
        default: return null
        }
    }

    ValoraSurface {
        anchors.fill: parent
        visible: root.individualSurface
        surfaceRadius: root.groupStyle === "segmented"
            ? Math.min(7, height / 2)
            : Math.min(Math.max(10, ValoraConfig.barRadius), height / 2)
        raised: ValoraConfig.barShadow
        showSheen: false
        border.color: ValoraTheme.borderFaint
        opacity: ValoraConfig.barOpacity
        // Do not stack a neutral semi-opaque rectangle over a chromatic
        // island. Hover and active controls retain their own local feedback.
        idleColor: root.chromaticBackground ? "transparent"
            : root.mosaic ? (["clock", "workspaces", "context", "control", "tray"].includes(root.moduleId)
                ? "transparent" : Qt.alpha(ValoraTheme.surfaceBright, 0.65))
            : (ValoraConfig.barShadow ? ValoraTheme.surfaceRaised : ValoraTheme.surface)
        showInnerRim: !root.mosaic && !root.chromaticBackground
        border.width: root.mosaic || root.chromaticBackground ? 0 : 1
    }

    Loader {
        id: contentLoader
        anchors.fill: parent
        anchors.margins: root.individualPadding
        active: root.known
        sourceComponent: root.componentFor(root.moduleId)
    }

    Component {
        id: settingsComponent
        ValoraIconButton {
            buttonSize: 34
            iconSize: 19
            icon: "settings"
            transparentIdle: true
            emphasized: ValoraState.settingsOpen
            Accessible.name: qsTr("Settings")
            onClicked: ValoraSettingsRouter.request("home", "")
        }
    }

    Component {
        id: launcherComponent

        ValoraIconButton {
            implicitWidth: 30
            implicitHeight: 30
            buttonSize: 30
            iconSize: 17
            readonly property bool searchGlyph: ["mosaic", "nocturne"].includes(ValoraConfig.barStylePreset)
            icon: searchGlyph ? "search" : ""
            Accessible.name: qsTr("Open launcher")
            Image {
                visible: !parent.searchGlyph
                anchors.centerIn: parent
                width: 22; height: 22
                source: ValoraPaths.fileUrl(ValoraPaths.join(ValoraPaths.assetsPath, "icons/valora.svg"))
                sourceSize: Qt.size(44, 44)
            }
            transparentIdle: true
            emphasized: ValoraState.launcherOpen
            onClicked: ValoraState.togglePrimary("launcher")
        }
    }

    Component {
        id: workspacesComponent

        ValoraWorkspaces {
            screen: root.screen
            orientation: "horizontal"
            compactMode: root.compactWorkspaces
            minimalMode: root.minimalWorkspaces
        }
    }

    Component {
        id: contextComponent

        ValoraContextIsland {
            id: island
            searchAttached: root.searchAttached
            hostActive: root.hostActive
            densityMode: root.densityMode
            chromaticBackground: root.chromaticBackground
            integratedBackground: !root.showBackground || root.zoneBackgroundVisible || root.mosaic
                || ValoraConfig.barSurfaceStyle === "panel"
                || ValoraConfig.barStylePreset === "orbit"
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                Accessible.role: Accessible.Button
                Accessible.name: ValoraRecorder.ownedRecording ? qsTr("Stop recording")
                    : root.searchMode ? qsTr("Close search")
                    : ValoraContext.mode === "timer" ? (ValoraState.focusCounting ? qsTr("Pause") : qsTr("Start"))
                    : ValoraContext.mode === "idle" ? qsTr("Control Center") : ValoraContext.title
                Accessible.onPressAction: root.activateContextPrimary()

                onClicked: mouse => {
                    if (mouse.button === Qt.LeftButton) {
                        root.activateContextPrimary()
                        return
                    }

                    if (ValoraContext.mode === "timer" && !root.searchMode && mouse.button === Qt.RightButton) {
                        ValoraState.resetFocus()
                        return
                    }
                    if (root.searchMode || ValoraContext.mode !== "media")
                        return

                    if (mouse.button === Qt.MiddleButton)
                        ValoraMedia.togglePlaying()
                    else if (mouse.button === Qt.RightButton)
                        ValoraMedia.cyclePlayer(1)
                }

                onWheel: wheel => {
                    if (root.searchMode || ValoraContext.mode !== "media" || !ValoraMedia.volumeSupported)
                        return
                    const step = wheel.angleDelta.y >= 0 ? 0.04 : -0.04
                    ValoraMedia.setVolume(ValoraMedia.volume + step)
                    wheel.accepted = true
                }
            }
        }
    }

    Component {
        id: trayComponent

        ValoraSysTray {
            parentWindow: root.parentWindow
        }
    }

    Component {
        id: systemComponent

        ValoraSystemIcons {
            compact: root.densityMode !== "full" || root.compactWorkspaces
            openRadio: ValoraState.radioPanelOpen && ValoraState.radioPanelOutput === root.screen?.name
                ? ValoraState.radioPanelMode : ""
            onRadioRequested: mode => root.requestRadioPanel(mode)
            onActivated: (section, origin) => root.requestControlCenter(section, origin)
        }
    }

    Component {
        id: clockComponent

        RowLayout {
            spacing: 6
            ValoraClock {
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ValoraState.togglePrimary("calendar")
                }
                showDate: root.showDate
                compactMode: root.compactClock
                active: root.hostActive
            }

            ValoraIconButton {
                visible: !root.vertical && !root.compactClock && ValoraConfig.barStylePreset === "mosaic"
                icon: visible ? ValoraWeather.currentIcon : ""
                buttonSize: 28
                iconSize: 18
                transparentIdle: true
                Accessible.name: qsTr("Weather")
                onClicked: ValoraSettingsRouter.request("weather", "")
            }
            Text {
                visible: !root.vertical && !root.compactClock && ValoraConfig.barStylePreset === "mosaic"
                    && ValoraConfig.weatherEnabled && ValoraWeather.available
                text: ValoraWeather.temperature
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: 12
                color: ValoraTheme.text
            }
        }
    }

    Component {
        id: controlComponent

        ValoraIconButton {
            implicitWidth: 34
            implicitHeight: 32
            buttonSize: 32
            iconSize: 21
            icon: "tune"
            Accessible.name: qsTr("Control Center")
            transparentIdle: false
            idleColor: Qt.tint(ValoraTheme.surfaceRaised, Qt.alpha(ValoraTheme.accent, 0.19))
            idleBorderColor: ValoraTheme.accentBorder
            emphasized: ValoraState.controlCenterOpen
            onClicked: root.requestControlCenter("controls")
        }
    }

    Component {
        id: separatorComponent

        Item {
            implicitWidth: ValoraConfig.barDividerStyle === "space"
                ? ValoraConfig.barDividerSpacing
                : ValoraConfig.barDividerStyle === "dot" ? 7 : 1
            implicitHeight: 15

            Rectangle {
                visible: ValoraConfig.barDividerStyle !== "space"
                anchors.centerIn: parent
                width: ValoraConfig.barDividerStyle === "dot" ? 5 : 1
                height: ValoraConfig.barDividerStyle === "dot" ? 5 : 15
                radius: width / 2
                color: ValoraTheme.borderStrong
            }
        }
    }

    Component {
        id: verticalLauncherComponent

        VerticalButton {
            icon: "apps"
            emphasized: ValoraState.launcherOpen
            onTriggered: ValoraState.togglePrimary("launcher")
        }
    }

    Component {
        id: verticalWorkspacesComponent

        ValoraWorkspaces {
            screen: root.screen
            orientation: "vertical"
        }
    }

    Component {
        id: verticalContextComponent

        VerticalButton {
            icon: ValoraContext.icon
            Accessible.name: ValoraRecorder.ownedRecording ? qsTr("Stop recording") : ValoraContext.title
            emphasisColor: ValoraTheme.contextColor(ValoraContext.mode, ValoraContext.eventTone, ValoraScenes.activeSceneId)
            activeColor: Qt.rgba(emphasisColor.r, emphasisColor.g, emphasisColor.b, 0.16)
            activeBorderColor: Qt.rgba(emphasisColor.r, emphasisColor.g, emphasisColor.b, 0.42)
            emphasized: ValoraContext.mode === "recording"
                || ValoraContext.mode === "privacy"
                || ValoraContext.mode === "media"
                || ValoraContext.mode === "timer"
                || ValoraContext.mode === "notification"
                || ValoraContext.mode === "event"
                || ValoraContext.mode === "scene"
            onTriggered: root.activateContextPrimary()
        }
    }

    Component {
        id: verticalNetworkComponent

        VerticalButton {
            readout: root.showReadout ? (ValoraNetwork.ethernet ? qsTr("Ethernet")
                : ValoraNetwork.wifiConnected ? ValoraNetwork.networkName : qsTr("Offline")) : ""
            icon: ValoraNetwork.materialSymbol
            emphasized: ValoraNetwork.wifiConnected || ValoraNetwork.ethernet
            onTriggered: root.requestRadioPanel("wifi")
        }
    }

    Component {
        id: verticalBluetoothComponent

        Item {
            visible: ValoraBluetooth.available
            implicitWidth: visible ? 36 : 0
            implicitHeight: visible ? 36 : 0

            VerticalButton {
                anchors.centerIn: parent
                icon: ValoraBluetooth.connected
                    ? "bluetooth_connected"
                    : (ValoraBluetooth.enabled ? "bluetooth" : "bluetooth_disabled")
                emphasized: ValoraBluetooth.connected
                onTriggered: root.requestRadioPanel("bluetooth")
            }
        }
    }

    Component {
        id: verticalNotificationsComponent

        VerticalButton {
            icon: ValoraNotifications.silent ? "notifications_off" : "notifications"
            emphasized: ValoraNotifications.unread > 0
            badgeCount: ValoraNotifications.unread
            onTriggered: root.requestControlCenter("activity")
        }
    }

    Component {
        id: verticalClockComponent

        Item {
            id: verticalClock
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: ValoraState.togglePrimary("calendar")
            }
            readonly property date now: timeSource.now

            implicitWidth: 38
            implicitHeight: root.showDate ? 48 : 36

            ValoraTimeSource {
                id: timeSource
                running: root.hostActive
            }

            ColumnLayout {
                anchors.centerIn: parent
                spacing: -2

                Text {
                    font.family: ValoraTheme.interfaceFont
                    Layout.alignment: Qt.AlignHCenter
                    text: Qt.formatTime(verticalClock.now, ValoraConfig.barClock24Hour ? "HH" : "h AP")
                    color: ValoraTheme.text
                    font.pixelSize: ValoraTheme.typeCaption
                    font.weight: Font.DemiBold
                }

                Text {
                    font.family: ValoraTheme.interfaceFont
                    Layout.alignment: Qt.AlignHCenter
                    text: Qt.formatTime(verticalClock.now, "mm")
                    color: ValoraTheme.text
                    font.pixelSize: ValoraTheme.typeCaption
                    font.weight: Font.DemiBold
                }

                Text {
                    font.family: ValoraTheme.interfaceFont
                    visible: root.showDate
                    Layout.alignment: Qt.AlignHCenter
                    text: Qt.formatDate(verticalClock.now, "dd")
                    color: ValoraTheme.textMuted
                    font.pixelSize: ValoraTheme.typeTiny
                }
            }
        }
    }

    Component {
        id: verticalAudioComponent

        VerticalButton {
            readout: root.showReadout ? ValoraAudio.volumePercent : ""
            icon: ValoraAudio.volumeIcon
            Accessible.description: ValoraAudio.ready ? ValoraAudio.volumeLabel : qsTr("No output device")
            emphasized: !ValoraAudio.muted && ValoraAudio.volume > 0
            onTriggered: {
                if (ValoraAudio.ready) ValoraAudio.toggleMute()
                else root.requestControlCenter("controls")
            }
        }
    }

    Component {
        id: verticalControlComponent

        VerticalButton {
            icon: "tune"
            emphasized: ValoraState.controlCenterOpen
            onTriggered: root.requestControlCenter("controls")
        }
    }

    Component {
        id: verticalSessionComponent

        VerticalButton {
            icon: "power_settings_new"
            onTriggered: {
                if (root.vertical) {
                    ValoraState.setPrimaryOpen("session", true)
                } else {
                    root.requestControlCenter("controls", null, true)
                    ValoraState.focusPowerActions()
                }
            }
        }
    }

    Component {
        id: verticalSeparatorComponent

        Item {
            implicitWidth: 36
            implicitHeight: ValoraConfig.barDividerStyle === "space"
                ? ValoraConfig.barDividerSpacing
                : ValoraConfig.barDividerStyle === "dot" ? 7 : 1

            Rectangle {
                visible: ValoraConfig.barDividerStyle !== "space"
                anchors.centerIn: parent
                width: ValoraConfig.barDividerStyle === "dot" ? 5 : 22
                height: ValoraConfig.barDividerStyle === "dot" ? 5 : 1
                radius: height / 2
                color: ValoraTheme.borderStrong
            }
        }
    }

    component VerticalButton: ValoraIconButton {
        id: button

        property int badgeCount: 0
        property string readout: ""
        signal triggered()

        Accessible.name: ValoraBarModuleRegistry.label(root.moduleId)
        Accessible.description: readout
        iconOffset: -caption.width / 2
        implicitWidth: 36 + caption.width
        Text {
            id: caption
            anchors.right: parent.right
            anchors.rightMargin: 7
            anchors.verticalCenter: parent.verticalCenter
            text: button.readout
            textFormat: Text.PlainText
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: 12
            font.weight: Font.DemiBold
            width: Math.min(78, implicitWidth)
            elide: Text.ElideRight
            color: ValoraTheme.text
        }
        implicitHeight: 36
        buttonSize: 36
        iconSize: 18
        transparentIdle: true
        onClicked: button.triggered()

        Rectangle {
            anchors {
                right: parent.right
                top: parent.top
                rightMargin: 1
                topMargin: 1
            }
            width: 16
            height: 16
            radius: 8
            color: ValoraTheme.accent
            opacity: button.badgeCount > 0 ? 1 : 0
            scale: button.badgeCount > 0 ? 1 : 0.45

            Text {
                font.family: ValoraTheme.interfaceFont
                anchors.centerIn: parent
                text: Math.min(9, button.badgeCount) + (button.badgeCount > 9 ? "+" : "")
                color: ValoraTheme.onAccent
                font.pixelSize: ValoraTheme.typeTiny
                font.weight: Font.Bold
            }

            Behavior on opacity { enabled: button.transformMotionAllowed; NumberAnimation { duration: ValoraMotion.micro } }
            Behavior on scale {
                enabled: button.transformMotionAllowed
                NumberAnimation { duration: ValoraMotion.standard; easing.type: ValoraMotion.easeEmphasized }
            }
        }
    }
}
