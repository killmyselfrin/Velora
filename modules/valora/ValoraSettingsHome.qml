pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts

import qs.modules.valora.services

Item {
    id: root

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

    readonly property var commonSettings: [
        {
            type: "toggle",
            key: "contextIslandEnabled",
            label: qsTr("Context Island"),
            detail: qsTr("Show live media, privacy and active-window context")
        },
        {
            type: "toggle",
            key: "dockAutoHide",
            label: qsTr("Auto-hide dock"),
            detail: qsTr("Hide the dock when it is not in use")
        },
        {
            type: "toggle",
            key: "nightLightAutomatic",
            label: qsTr("Automatic night light"),
            detail: qsTr("Adjust screen warmth automatically")
        },
        {
            type: "toggle",
            key: "mediaOverlayEnabled",
            label: qsTr("Media overlay"),
            detail: qsTr("Show playback controls over the desktop")
        },
        {
            type: "toggle",
            key: "wallpaperHideWhenFullscreen",
            label: qsTr("Hide wallpaper on fullscreen"),
            detail: qsTr("Reduce background rendering behind fullscreen clients")
        }
    ]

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

            width: Math.max(1, Math.min(flick.width - ValoraTheme.spacingLarge * 2, 900))
            x: Math.max(ValoraTheme.spacingLarge, (flick.width - width) / 2)
            y: ValoraTheme.spacingLarge
            spacing: ValoraTheme.spacingLarge

            GridLayout {
                id: setupGrid
                Layout.fillWidth: true
                columns: width >= 720 ? 3 : 1
                columnSpacing: ValoraTheme.spacing
                rowSpacing: ValoraTheme.spacing

                SetupTile {
                    icon: "palette"
                    title: qsTr("Theme")
                    detail: ValoraTheme.presetName
                    onTriggered: root.openPage("themes")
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

            SectionTitle {
                title: qsTr("Common settings")
            }

            ValoraSurface {
                Layout.fillWidth: true
                Layout.preferredHeight: quickRows.implicitHeight
                surfaceRadius: ValoraTheme.radiusLarge
                raised: false
                showSheen: true
                showInnerRim: true
                idleColor: ValoraTheme.surfaceSubtle
                idleBorderColor: ValoraTheme.borderFaint
                clip: true

                Column {
                    id: quickRows
                    width: parent.width
                    spacing: 0

                    Repeater {
                        model: root.commonSettings

                        delegate: ValoraSettingsControlRow {
                            required property var modelData
                            required property int index

                            width: quickRows.width
                            height: 62
                            entry: modelData
                            lastRow: index >= root.commonSettings.length - 1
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
        signal triggered()

        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Layout.preferredWidth: 240
        Layout.preferredHeight: setupGrid.columns === 1 ? 58 : 78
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
        showStateRail: true
        stateRailColor: tile.critical ? ValoraTheme.critical
            : tile.accent ? ValoraTheme.warning : ValoraTheme.accent
        stateRailLength: 42

        Accessible.role: Accessible.Button
        Accessible.name: title
        Accessible.description: detail
        Accessible.onPressAction: triggered()

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: ValoraTheme.panelPadding + 4
            anchors.rightMargin: ValoraTheme.panelPadding
            spacing: ValoraTheme.spacing

            ValoraIcon {
                text: tile.icon
                iconSize: 21
                color: tile.stateRailColor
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
                    font.pixelSize: ValoraTheme.typeLabel
                    color: tile.critical || tile.accent ? tile.stateRailColor : ValoraTheme.textMuted
                    maximumLineCount: 2
                    wrapMode: Text.WordWrap
                    elide: Text.ElideRight
                }
            }

            ValoraIcon {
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
                font.pixelSize: 11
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
                font.pixelSize: ValoraTheme.typeLabel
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
                font.pixelSize: 11
                font.weight: Font.Medium
                elide: Text.ElideRight
            }

            Text {
                Layout.minimumWidth: 0
                Layout.preferredWidth: row.width < 580
                    ? Math.min(180, row.width * 0.42) : Math.min(430, implicitWidth)
                text: row.detail.length > 0 ? row.detail : qsTr("Loading…")
                color: ValoraTheme.textMuted
                font.pixelSize: ValoraTheme.typeLabel
                horizontalAlignment: Text.AlignRight
                elide: Text.ElideRight
            }
        }
    }
}
