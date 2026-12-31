pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts

import "services/MonitorModes.js" as Modes

import qs.modules.valora.services
import qs.modules.valora.config

Item {
    id: root

    property string outputName: ""
    property string wallpaperPreviewUrl: ""
    property string wallpaperTitle: ""
    readonly property var monitor: ValoraMonitorManager.monitorByName(root.outputName)
        ?? ValoraMonitorManager.monitors.find(item => item.focused)
    readonly property var mode: Modes.current(root.monitor)
    readonly property string displayDetail: mode
        ? mode.width + " × " + mode.height + "  ·  " + qsTr("%1 Hz").arg(Modes.formatRate(mode.rate)).replace(" ", "\u00a0")
        : qsTr("Resolution") + " · " + qsTr("Refresh rate")

    readonly property string sceneName: ValoraScenes.describe(ValoraScenes.activeSceneId).label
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
                    : ValoraUpdater.channelOlder ? qsTr("Installed build is newer")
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
                    readonly property bool highlighted: hovered || visualFocus
                    readonly property bool canMove: visible && ValoraMotion.panelTransformEnabled
                    padding: 0
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: dashboard.columns === 2 ? Math.round(homeColumn.width * 0.4) : 1
                    Layout.preferredHeight: dashboard.columns === 2 ? setupGrid.implicitHeight : 128
                    text: qsTr("Wallpapers")
                    Accessible.description: root.wallpaperTitle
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
                        ValoraPreviewFrame {
                            id: still
                            anchors.fill: parent
                            anchors.margins: 2
                            rounding: Math.max(0, parent.surfaceRadius - 2)
                            wallpaper: root.wallpaperPreviewUrl
                            resolution: 820
                            shade: 0
                            zoom: postcard.canMove && postcard.highlighted ? 1.055 : 1
                            Behavior on zoom {
                                enabled: postcard.canMove
                                NumberAnimation { duration: ValoraMotion.relaxed; easing.type: ValoraMotion.easeEmphasized }
                            }

                            Loader {
                                anchors.centerIn: parent
                                width: 70
                                height: 62
                                active: !still.imageReady
                                sourceComponent: ValoraDesktopVelaWidget { flutter: false; enabled: false }
                            }
                            // The caption is always light on the photo, including Paper.
                            Rectangle {
                                anchors.fill: parent
                                gradient: Gradient {
                                    GradientStop { position: 0.26; color: Qt.rgba(0.03, 0.03, 0.07, 0) }
                                    GradientStop { position: 0.78; color: Qt.rgba(0.03, 0.03, 0.07, 0.72) }
                                    GradientStop { position: 1; color: Qt.rgba(0.03, 0.03, 0.07, 0.89) }
                                }
                            }
                        }
                    }
                    contentItem: Item {
                        RowLayout {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.margins: ValoraTheme.spacingLarge
                            spacing: ValoraTheme.spacing

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                spacing: 3
                                Text {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    text: postcard.text
                                    font.family: ValoraTheme.interfaceFont
                                    font.pixelSize: ValoraTheme.typeTitle
                                    font.weight: Font.DemiBold
                                    color: "white"
                                    elide: Text.ElideRight
                                }
                                Text {
                                    id: caption
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    visible: text.length > 0
                                    text: root.wallpaperTitle
                                    textFormat: Text.PlainText
                                    font.family: ValoraTheme.interfaceFont
                                    font.pixelSize: ValoraTheme.typeClock
                                    color: Qt.alpha("white", 0.87)
                                    elide: Text.ElideMiddle
                                }
                            }
                            Rectangle {
                                implicitWidth: 34
                                implicitHeight: 34
                                radius: width / 2
                                color: postcard.highlighted ? ValoraTheme.accent : Qt.alpha("white", 0.17)
                                border.color: Qt.alpha("white", 0.24)
                                ValoraIcon {
                                    anchors.centerIn: parent
                                    text: "north_east"
                                    iconSize: 18
                                    color: postcard.highlighted ? ValoraTheme.onAccent : "white"
                                }
                            }
                        }
                        ValoraHint { visible: postcard.highlighted && caption.truncated; text: caption.text }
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
                            : ValoraUpdater.channelOlder ? "history"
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
                ValoraActionButton {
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
                ValoraActionButton {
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

            RowLayout {
                Layout.fillWidth: true
                spacing: ValoraTheme.spacing
                SectionTitle {
                    Layout.minimumWidth: 0
                    title: qsTr("System summary")
                    elide: Text.ElideRight
                }
                ValoraActionButton {
                    objectName: "system-diagnostics"
                    label: qsTr("Diagnostics")
                    icon: "monitor_heart"
                    dense: true
                    onTriggered: ValoraSettingsRouter.request("about", "diagnostics")
                }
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

                GridLayout {
                    id: systemRows
                    width: parent.width
                    columns: homeColumn.width >= 580 ? 3 : 1
                    uniformCellWidths: true
                    rowSpacing: 0
                    columnSpacing: 0

                    InfoRow {
                        icon: "computer"
                        title: qsTr("Distribution")
                        detail: ValoraSystemInfo.distroName
                    }
                    InfoRow {
                        icon: "terminal"
                        title: qsTr("Kernel")
                        detail: ValoraSystemInfo.kernelVersion
                    }
                    InfoRow {
                        icon: "developer_board"
                        title: qsTr("GPU")
                        detail: ValoraSystemInfo.gpu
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
        font.pixelSize: ValoraTheme.typeTitle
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
        readonly property bool wide: width >= 176 && setupGrid.columns > 1
        Layout.preferredHeight: setupGrid.columns === 1 ? 62 : (homeColumn.width < 700 ? 84 : 102)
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

        ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: tile.width < 220 ? 12 : 16
            anchors.rightMargin: anchors.leftMargin
            spacing: 4
            Item { Layout.preferredHeight: tile.wide ? 9 : 0; Layout.fillHeight: !tile.wide }
            RowLayout {
                Layout.fillWidth: true
                spacing: ValoraTheme.spacingSmall
                ValoraIcon {
                    text: tile.icon
                    iconSize: 19
                    color: tile.stateRailColor
                    fill: tile.hovered ? 1 : 0
                }
                Text {
                    id: titleLabel
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: tile.title
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: ValoraTheme.typeBody
                    font.weight: Font.DemiBold
                    color: ValoraTheme.text
                    elide: Text.ElideRight
                }
                Row {
                    visible: tile.wide && tile.paletteIcon
                    spacing: -4
                    Repeater {
                        model: tile.paletteIcon ? [ValoraTheme.accent, ValoraTheme.accentSecondary, ValoraTheme.accentBlue] : []
                        delegate: Rectangle {
                            required property color modelData
                            width: 14
                            height: width
                            radius: width / 2
                            color: modelData
                            border.color: ValoraTheme.surfaceRaised
                        }
                    }
                }
                ValoraIcon {
                    visible: !tile.paletteIcon && tile.wide
                    text: "chevron_right"
                    iconSize: 16
                    color: tile.hovered ? ValoraTheme.accent : ValoraTheme.textMuted
                    transform: Translate {
                        x: tile.hovered && ValoraMotion.panelTransformEnabled ? 3 : 0
                        Behavior on x {
                            enabled: ValoraMotion.panelTransformEnabled && tile.visible
                            NumberAnimation { duration: ValoraMotion.micro; easing.type: ValoraMotion.easeStandard }
                        }
                    }
                }
            }
            Text {
                id: detailLabel
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.leftMargin: tile.wide ? 19 + ValoraTheme.spacingSmall : 0
                text: tile.detail
                textFormat: Text.PlainText
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeClock
                color: tile.critical || tile.accent ? tile.stateRailColor : ValoraTheme.textMuted
                maximumLineCount: setupGrid.columns === 1 ? 1 : 2
                wrapMode: Text.WordWrap
                elide: Text.ElideRight
            }
            Item { Layout.fillHeight: true }
        }
        ValoraHint {
            visible: tile.hovered && (titleLabel.truncated || detailLabel.truncated)
            text: tile.title + " · " + tile.detail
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
                if (!event.isAutoRepeat) tile.triggered()
                event.accepted = true
            }
        }
    }

    component InfoRow: Item {
        id: row
        required property string icon
        required property string title
        required property string detail

        readonly property string value: detail.length > 0 ? detail
            : ValoraSystemInfo.refreshing ? qsTr("Loading…") : qsTr("Unavailable")
        readonly property bool stacked: systemRows.columns > 1
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Layout.preferredHeight: stacked ? 72 : 40
        Accessible.role: Accessible.StaticText
        Accessible.name: title + " " + value

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: ValoraTheme.panelPadding
            anchors.rightMargin: ValoraTheme.panelPadding
            spacing: ValoraTheme.spacing
            ValoraIcon {
                text: row.icon
                iconSize: 18
                color: ValoraTheme.textMuted
            }
            GridLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                columns: row.stacked ? 1 : 2
                rowSpacing: 4
                Text {
                    Layout.minimumWidth: 0
                    Layout.fillWidth: true
                    text: row.title
                    color: ValoraTheme.textMuted
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: ValoraTheme.typeClock
                    elide: Text.ElideRight
                }
                Text {
                    id: valueLabel
                    Layout.minimumWidth: 0
                    Layout.fillWidth: row.stacked
                    Layout.maximumWidth: row.stacked ? Number.POSITIVE_INFINITY : row.width * 0.53
                    text: row.value
                    textFormat: Text.PlainText
                    color: ValoraTheme.text
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: ValoraTheme.typeBody
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                }
            }
        }
        HoverHandler { id: valueHover }
        ValoraHint { visible: valueLabel.truncated && valueHover.hovered; text: row.value }
    }
}
