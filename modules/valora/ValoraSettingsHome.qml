pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import QtQuick.Effects

import "services/MonitorModes.js" as Modes

import qs.modules.valora.services
import qs.modules.valora.config

Item {
    id: root

    property string outputName: ""
    property string wallpaperPreviewUrl: ""
    readonly property var monitor: ValoraMonitorManager.monitorByName(root.outputName)
        ?? ValoraMonitorManager.monitors.find(item => item.focused)
    readonly property var mode: Modes.current(root.monitor)
    readonly property string displayDetail: mode
        ? mode.width + " × " + mode.height + "  ·  " + qsTr("%1 Hz").arg(Modes.formatRate(mode.rate)).replace(" ", "\u00a0")
        : qsTr("Resolution") + " · " + qsTr("Refresh rate")

    readonly property string sceneName: {
        switch (ValoraScenes.activeSceneId) {
        case "gaming": return qsTr("Gaming")
        case "focus": return qsTr("Focus")
        case "work": return qsTr("Work")
        default: return qsTr("Balanced")
        }
    }

    readonly property string sceneDetail: ValoraScenes.autoSceneActive
        ? qsTr("%1 · Automatic").arg(root.sceneName)
        : root.sceneName

    readonly property string updateStatus: ValoraUpdater.applying
        ? qsTr("Installing update")
        : ValoraUpdater.checking
            ? qsTr("Checking updates")
            : ValoraUpdater.errorText.length > 0
                ? qsTr("Update needs attention")
                : ValoraUpdater.updateAvailable
                    ? qsTr("Update available")
                    : ValoraUpdater.lastCheckedText.length > 0
                        ? qsTr("Up to date · %1").arg(ValoraUpdater.lastCheckedText)
                        : qsTr("Not checked yet")

    property bool customizing: false
    readonly property var catalog: ValoraSettingsPageRegistry.pinnableSettings()
    readonly property var commonSettings: Array.from(new Set(ValoraConfig.settingsPins))
        .map(key => root.catalog.find(choice => choice.key === key)?.entry).filter(Boolean)
    readonly property var remaining: root.catalog.filter(item => !ValoraConfig.settingsPins.includes(item.key))

    function addPin(key: string): void {
        if (root.remaining.some(choice => choice.key === key))
            ValoraConfig.settingsPins = ValoraConfig.settingsPins.concat([key])
    }

    function removePin(key: string): void {
        ValoraConfig.settingsPins = ValoraConfig.settingsPins.filter(item => item !== key)
        editPins.forceActiveFocus(Qt.TabFocusReason)
    }

    function openPage(page): void {
        ValoraSettingsRouter.request(String(page ?? ""), "")
    }

    Component.onCompleted: {
        if (ValoraSystemInfo.kernelVersion === "")
            ValoraSystemInfo.refresh()
    }

    Flickable {
        id: flick
        anchors.fill: parent
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: width
        contentHeight: homeColumn.implicitHeight + ValoraTheme.spacingLarge * 2

        Controls.ScrollBar.vertical: Controls.ScrollBar {
            policy: flick.contentHeight > flick.height
                ? Controls.ScrollBar.AsNeeded
                : Controls.ScrollBar.AlwaysOff
        }

        ColumnLayout {
            id: homeColumn

            width: ValoraTheme.settingsWidth(flick.width)
            x: (flick.width - width) / 2
            y: ValoraTheme.spacingLarge
            spacing: ValoraTheme.spacing + 2

            GridLayout {
                id: dashboard
                Layout.fillWidth: true
                columns: homeColumn.width >= 580 ? 2 : 1
                columnSpacing: ValoraTheme.spacing
                rowSpacing: ValoraTheme.spacing

                Controls.AbstractButton {
                    id: postcard
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: dashboard.columns === 2 ? Math.round(homeColumn.width * 0.4) : 1
                    Layout.preferredHeight: dashboard.columns === 2 ? setupGrid.implicitHeight : 116
                    text: qsTr("Wallpapers")
                    hoverEnabled: true
                    focusPolicy: Qt.StrongFocus
                    onClicked: root.openPage("wallpapers")
                    Keys.onReturnPressed: click()
                    Keys.onEnterPressed: click()
                    HoverHandler { cursorShape: Qt.PointingHandCursor }

                    background: ValoraSurface {
                        surfaceRadius: ValoraTheme.radiusHero
                        idleColor: ValoraTheme.surfaceRaised
                        idleBorderColor: postcard.visualFocus ? ValoraTheme.accent : ValoraTheme.border
                        border.width: postcard.visualFocus ? 2 : 1
                        hovered: postcard.hovered || postcard.visualFocus
                        pressed: postcard.down
                        Rectangle {
                            id: mask
                            anchors.fill: parent
                            anchors.margins: 2
                            radius: Math.max(0, parent.surfaceRadius - 2)
                            visible: false
                            layer.enabled: poster.layer.enabled
                            layer.smooth: true
                        }
                        Image {
                            id: poster
                            anchors.fill: mask
                            source: root.wallpaperPreviewUrl
                            sourceSize.width: 680
                            asynchronous: true
                            fillMode: Image.PreserveAspectCrop
                            smooth: true
                            layer.enabled: GraphicsInfo.api !== GraphicsInfo.Software && status === Image.Ready
                            layer.effect: MultiEffect {
                                maskEnabled: true
                                maskSource: mask
                                autoPaddingEnabled: false
                            }
                        }
                        Loader {
                            anchors.centerIn: parent
                            width: 70
                            height: 62
                            active: poster.status !== Image.Ready
                            sourceComponent: ValoraDesktopVelaWidget { flutter: false; enabled: false }
                        }
                    }
                    contentItem: Item {
                        Rectangle {
                            anchors.left: parent.left
                            anchors.bottom: parent.bottom
                            anchors.margins: 12
                            width: Math.min(parent.width - 24, label.implicitWidth + 50)
                            height: 32
                            radius: height / 2
                            color: postcard.hovered || postcard.visualFocus
                                ? ValoraTheme.accent : Qt.alpha(ValoraTheme.background, 0.92)
                            Text {
                                id: label
                                anchors.verticalCenter: parent.verticalCenter
                                x: 14
                                width: parent.width - 47
                                text: postcard.text
                                font.family: ValoraTheme.interfaceFont
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                                color: postcard.hovered || postcard.visualFocus ? ValoraTheme.onAccent : ValoraTheme.text
                                elide: Text.ElideRight
                            }
                            ValoraIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.right: parent.right
                                anchors.rightMargin: 11
                                text: "north_east"
                                iconSize: 16
                                color: label.color
                            }
                        }
                    }
                }

                GridLayout {
                    id: setupGrid
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: Math.round(homeColumn.width * 0.6)
                    columns: homeColumn.width >= 362 ? 2 : 1
                    columnSpacing: ValoraTheme.spacing
                    rowSpacing: ValoraTheme.spacing
                    uniformCellWidths: true

                    SetupTile {
                        paletteIcon: true
                        icon: "palette"
                        title: qsTr("Theme")
                        detail: ValoraTheme.wallpaperAdaptiveThemeActive ? "Material You" : ValoraTheme.presetName
                        onTriggered: root.openPage("themes")
                    }

                    SetupTile {
                        icon: "monitor"
                        title: qsTr("Displays")
                        detail: root.displayDetail
                        onTriggered: root.openPage("displays")
                    }

                    SetupTile {
                        icon: ValoraScenes.activeSceneId === "gaming" ? "sports_esports"
                            : ValoraScenes.activeSceneId === "focus" ? "center_focus_strong"
                            : ValoraScenes.activeSceneId === "work" ? "work" : "tune"
                        title: qsTr("Scene")
                        detail: root.sceneDetail
                        onTriggered: root.openPage("scenes")
                    }

                    SetupTile {
                        icon: ValoraUpdater.errorText.length > 0 ? "error"
                            : ValoraUpdater.updateAvailable ? "new_releases"
                            : ValoraUpdater.checking || ValoraUpdater.applying ? "sync"
                            : ValoraUpdater.lastCheckedText.length > 0 ? "verified" : "update"
                        title: qsTr("Software updates")
                        detail: root.updateStatus
                        accent: ValoraUpdater.updateAvailable || ValoraUpdater.checking || ValoraUpdater.applying
                        critical: ValoraUpdater.errorText.length > 0
                        onTriggered: root.openPage("about")
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 3
                spacing: 10
                SectionTitle {
                    title: qsTr("Pinned settings")
                    elide: Text.ElideRight
                    Layout.minimumWidth: 0
                }
                ValoraSettingsAction {
                    id: editPins
                    objectName: "customize-settings"
                    icon: root.customizing ? "done" : "edit"
                    label: root.customizing ? qsTr("Done") : qsTr("Customize")
                    dense: true
                    emphasized: root.customizing
                    onTriggered: root.customizing = !root.customizing
                }
            }

            RowLayout {
                Layout.fillWidth: true
                visible: root.customizing && root.remaining.length > 0
                spacing: 10
                ValoraSettingsChoice {
                    id: pinPicker
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    objectName: "pin-picker"
                    Accessible.name: qsTr("Choose a setting")
                    model: root.remaining
                    onModelChanged: currentIndex = 0
                }
                ValoraSettingsAction {
                    objectName: "add-pin"
                    icon: "keep"
                    label: qsTr("Pin")
                    enabled: !!pinPicker.selection
                    onTriggered: root.addPin(pinPicker.selection.key)
                }
            }

            Text {
                Layout.fillWidth: true
                visible: root.commonSettings.length === 0
                text: qsTr("Pin controls here for faster access. The original pages keep the same values.")
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeClock
                color: ValoraTheme.textMuted
                wrapMode: Text.Wrap
            }

            ValoraSurface {
                Layout.fillWidth: true
                visible: root.commonSettings.length > 0
                Layout.preferredHeight: quickRows.implicitHeight
                surfaceRadius: ValoraTheme.radiusLarge
                raised: false
                showSheen: true
                showInnerRim: true
                idleColor: ValoraTheme.surfaceDeep
                idleBorderColor: ValoraTheme.borderFaint
                clip: true

                Column {
                    id: quickRows
                    width: parent.width
                    spacing: 0

                    Repeater {
                        model: root.commonSettings

                        delegate: RowLayout {
                            id: pin
                            required property var modelData
                            required property int index

                            width: quickRows.width
                            spacing: 2
                            ValoraSettingsControlRow {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                idleColor: "transparent"
                                entry: pin.modelData
                                lastRow: pin.index >= root.commonSettings.length - 1
                            }

                            ValoraIconButton {
                                icon: "keep_off"
                                visible: root.customizing
                                Layout.rightMargin: 10
                                objectName: "unpin-" + pin.modelData.key
                                Accessible.name: qsTr("Unpin") + " " + pin.modelData.label
                                onClicked: root.removePin(pin.modelData.key)
                            }
                        }
                    }
                }
            }

            SectionTitle {
                title: qsTr("System summary")
            }

            ValoraSurface {
                Layout.fillWidth: true
                Layout.preferredHeight: systemRows.implicitHeight
                surfaceRadius: ValoraTheme.radiusLarge
                raised: false
                showSheen: true
                showInnerRim: true
                idleColor: ValoraTheme.surfaceSubtle
                idleBorderColor: ValoraTheme.borderFaint
                clip: true

                ColumnLayout {
                    id: systemRows
                    width: parent.width
                    spacing: 0

                    InfoRow {
                        icon: "computer"
                        title: qsTr("Distribution")
                        detail: ValoraSystemInfo.distroName
                    }

                    ValoraDivider {
                        Layout.fillWidth: true
                        Layout.leftMargin: ValoraTheme.panelPadding
                        Layout.rightMargin: ValoraTheme.panelPadding
                        color: ValoraTheme.borderFaint
                    }

                    InfoRow {
                        icon: "terminal"
                        title: qsTr("Kernel")
                        detail: ValoraSystemInfo.kernelVersion
                    }

                    ValoraDivider {
                        Layout.fillWidth: true
                        Layout.leftMargin: ValoraTheme.panelPadding
                        Layout.rightMargin: ValoraTheme.panelPadding
                        color: ValoraTheme.borderFaint
                    }

                    InfoRow {
                        icon: "developer_board"
                        title: qsTr("GPU")
                        detail: ValoraSystemInfo.gpu
                    }

                    ValoraDivider {
                        Layout.fillWidth: true
                        Layout.leftMargin: ValoraTheme.panelPadding
                        Layout.rightMargin: ValoraTheme.panelPadding
                        color: ValoraTheme.borderFaint
                    }

                    OverviewRow {
                        icon: "info"
                        title: qsTr("System information")
                        detail: qsTr("Diagnostics, runtime and hardware details")
                        onTriggered: root.openPage("about")
                    }
                }
            }
        }
    }

    component SectionTitle: Text {
        required property string title
        Layout.fillWidth: true
        text: title
        color: ValoraTheme.text
        font.family: ValoraTheme.interfaceFont
        font.pixelSize: 14
        font.weight: Font.DemiBold
    }

    component SetupTile: ValoraSurface {
        id: tile

        required property string icon
        required property string title
        required property string detail
        property bool accent: false
        property bool critical: false
        property bool paletteIcon: false
        signal triggered()

        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Layout.preferredWidth: 240
        Layout.preferredHeight: setupGrid.columns === 1 ? 62 : (homeColumn.width < 700 ? 76 : 89)
        surfaceRadius: ValoraTheme.radiusHero
        raised: true
        showSheen: true
        showInnerRim: true
        idleColor: ValoraTheme.surfaceRaised
        idleBorderColor: ValoraTheme.borderFaint
        hovered: tileHover.hovered || tile.activeFocus
        pressed: tileTap.pressed
        interactive: true
        activeFocusOnTab: true
        clip: true
        showStateRail: tile.accent || tile.critical || tile.activeFocus
        stateRailColor: tile.critical ? ValoraTheme.critical
            : tile.accent ? ValoraTheme.warning : ValoraTheme.accent
        stateRailLength: 42

        Accessible.role: Accessible.Button
        Accessible.name: title
        Accessible.description: detail
        Accessible.onPressAction: triggered()

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: tile.width < 220 ? 11 : 16
            anchors.rightMargin: tile.width < 220 ? 9 : 14
            spacing: ValoraTheme.spacing

            Rectangle {
                implicitWidth: tile.width < 200 ? 28 : 36
                implicitHeight: implicitWidth
                radius: width / 2
                color: Qt.alpha(tile.stateRailColor, 0.12)
                ValoraIcon {
                    anchors.centerIn: parent
                    visible: !tile.paletteIcon
                    text: tile.icon
                    iconSize: tile.width < 200 ? 17 : 20
                    color: tile.stateRailColor
                }
                Row {
                    anchors.centerIn: parent
                    visible: tile.paletteIcon
                    spacing: -4
                    Repeater {
                        model: tile.paletteIcon ? [ValoraTheme.accent, ValoraTheme.accentSecondary, ValoraTheme.accentBlue] : []
                        delegate: Rectangle {
                            required property color modelData
                            width: tile.width < 200 ? 10 : 13
                            height: width
                            radius: width / 2
                            color: modelData
                            border.color: ValoraTheme.surfaceRaised
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 2

                Text {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: tile.title
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    color: ValoraTheme.text
                    elide: Text.ElideRight
                }
                Text {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: tile.detail
                    textFormat: Text.PlainText
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: ValoraTheme.typeClock
                    color: tile.critical || tile.accent ? tile.stateRailColor : ValoraTheme.textMuted
                    maximumLineCount: 2
                    wrapMode: Text.WordWrap
                    elide: Text.ElideRight
                }
            }

            ValoraIcon {
                visible: tile.width >= 220
                text: "chevron_right"
                iconSize: 16
                color: tile.hovered ? ValoraTheme.accent : ValoraTheme.textMuted
            }
        }

        HoverHandler {
            id: tileHover
            cursorShape: Qt.PointingHandCursor
        }

        TapHandler {
            id: tileTap
            onTapped: {
                tile.forceActiveFocus()
                tile.triggered()
            }
        }

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                tile.triggered()
                event.accepted = true
            }
        }
    }

    component OverviewRow: Item {
        id: row

        required property string icon
        required property string title
        required property string detail
        property bool accent: false
        property bool critical: false
        signal triggered()

        Layout.fillWidth: true
        Layout.preferredHeight: 62
        activeFocusOnTab: true

        Rectangle {
            anchors.fill: parent
            radius: ValoraTheme.radiusSmall
            color: rowHover.hovered || row.activeFocus
                ? ValoraTheme.surfaceHover : "transparent"
            border.width: row.activeFocus ? 1 : 0
            border.color: ValoraTheme.accentBorder

            Behavior on color {
                enabled: ValoraMotion.panelMotionEnabled && root.visible
                ColorAnimation { duration: ValoraMotion.micro }
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: ValoraTheme.panelPadding
            anchors.rightMargin: ValoraTheme.panelPadding
            spacing: ValoraTheme.spacing + 2

            ValoraIcon {
                text: row.icon
                iconSize: 18
                fill: row.accent ? 0.7 : 0
                color: row.critical ? ValoraTheme.critical
                    : row.accent ? ValoraTheme.accent
                    : ValoraTheme.textMuted
            }

            Text {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: row.title
                color: ValoraTheme.text
                font.pixelSize: ValoraTheme.typeClock
                font.weight: Font.Medium
                elide: Text.ElideRight
            }

            Text {
                Layout.minimumWidth: 0
                Layout.preferredWidth: row.width < 580
                    ? Math.min(145, row.width * 0.34) : Math.min(320, implicitWidth)
                text: row.detail
                color: row.critical ? ValoraTheme.critical
                    : row.accent ? ValoraTheme.accent
                    : ValoraTheme.textMuted
                font.pixelSize: ValoraTheme.typeClock
                font.weight: Font.Medium
                horizontalAlignment: Text.AlignRight
                elide: Text.ElideRight
            }

            ValoraIcon {
                text: "chevron_right"
                iconSize: 14
                color: rowHover.hovered ? ValoraTheme.accent : ValoraTheme.textFaint
            }
        }

        HoverHandler {
            id: rowHover
        }

        TapHandler {
            onTapped: {
                row.forceActiveFocus()
                row.triggered()
            }
        }

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                row.triggered()
                event.accepted = true
            }
        }
    }

    component InfoRow: Item {
        id: row

        required property string icon
        required property string title
        required property string detail

        Layout.fillWidth: true
        Layout.preferredHeight: 44

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: ValoraTheme.panelPadding
            anchors.rightMargin: ValoraTheme.panelPadding
            spacing: ValoraTheme.spacing + 2

            ValoraIcon {
                text: row.icon
                iconSize: 17
                color: ValoraTheme.textMuted
            }

            Text {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: row.title
                color: ValoraTheme.text
                font.pixelSize: ValoraTheme.typeClock
                font.weight: Font.Medium
                elide: Text.ElideRight
            }

            Text {
                Layout.minimumWidth: 0
                Layout.preferredWidth: row.width < 580
                    ? Math.min(180, row.width * 0.42) : Math.min(430, implicitWidth)
                text: row.detail.length > 0 ? row.detail : qsTr("Loading…")
                color: ValoraTheme.textMuted
                font.pixelSize: ValoraTheme.typeClock
                horizontalAlignment: Text.AlignRight
                elide: Text.ElideRight
            }
        }
    }
}
