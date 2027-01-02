pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Dialogs
import QtQuick.Layouts
import qs.modules.valora.services
import qs.modules.valora.config

// Load a single preview. A trip to Profile must not construct notification,
// weather or clock bindings (or start any of their background work).
Item {
    id: root

    property string sectionKey: ""
    property string wallpaperPreviewUrl: ""
    property bool inViewport: true
    signal editRequested(string key, var value)

    // Loader retains the old item's size after its source is cleared.
    // Collapse the preview when a live setting removes its last row.
    implicitHeight: preview.item?.implicitHeight ?? 0

    Loader {
        id: preview
        width: parent.width
        sourceComponent: {
            switch (root.sectionKey) {
            case "profile": return identity
            case "notifications": return message
            case "weather": return forecast
            case "wellbeing": return screenTime
            case "hyprland": return edges
            case "launcher": return search
            default: return null
            }
        }
    }

    Component {
        id: identity

        ValoraSettingsSummary {
            id: person
            title: ValoraConfig.profileDisplayName || ValoraSystemInfo.username || qsTr("User")
            detail: [ValoraSystemInfo.username, ValoraSystemInfo.hostname].filter(Boolean).join("  ·  ")
            artwork: ValoraProfileAvatar {
                implicitWidth: 62
                identity: person.title
                source: ValoraPaths.fileUrl(ValoraConfig.profileAvatarPath)
            }
            actions: Row {
                spacing: 8

                ValoraActionButton {
                    label: qsTr("Choose photo")
                    icon: "add_photo_alternate"
                    onTriggered: ValoraDialogs.show(chooser, "settings")
                }
                ValoraIconButton {
                    buttonSize: 36
                    icon: "delete"
                    visible: ValoraConfig.profileAvatarPath !== ""
                    Accessible.name: qsTr("Remove photo")
                    onClicked: root.editRequested("profileAvatarPath", "")
                }
            }

            FileDialog {
                id: chooser
                title: qsTr("Choose photo")
                fileMode: FileDialog.OpenFile
                currentFolder: ValoraPaths.fileUrl(ValoraPaths.pictures)
                nameFilters: ["PNG · JPEG · WebP (*.png *.jpg *.jpeg *.webp *.PNG *.JPG *.JPEG *.WEBP)"]
                onAccepted: {
                    const path = ValoraPaths.cleanPath(selectedFile)
                    if (path.startsWith("/"))
                        root.editRequested("profileAvatarPath", path)
                }
            }
        }
    }

    Component {
        id: forecast

        Column {
            spacing: ValoraTheme.spacingSmall
            ValoraSurface {
                id: weatherCard
                objectName: "weather-current-preview"
                width: parent.width
                implicitHeight: weatherBody.implicitHeight + 24
                idleColor: ValoraTheme.surfaceDeep
                surfaceRadius: ValoraTheme.radiusLarge
                showSheen: false
                showInnerRim: false
                readonly property bool ready: ValoraWeather.city !== "" && ValoraWeather.available
                readonly property bool enabledWeather: ValoraConfig.weatherEnabled
                GridLayout {
                    id: weatherBody
                    anchors.centerIn: parent
                    width: Math.max(0, parent.width - 24)
                    columns: width < 360 ? 1 : 2
                    columnSpacing: 12
                    rowSpacing: 12
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12
                        Rectangle {
                            implicitWidth: 64
                            implicitHeight: 64
                            color: ValoraTheme.accentSoft
                            radius: ValoraTheme.radiusLarge
                            ValoraIcon {
                                anchors.centerIn: parent
                                text: !weatherCard.enabledWeather ? "cloud_off" : ValoraWeather.currentIcon
                                iconSize: 36
                                color: ValoraTheme.accent
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Text {
                                Layout.fillWidth: true
                                objectName: "weather-temperature"
                                text: weatherCard.ready ? ValoraWeather.temperature : "—"
                                color: ValoraTheme.text
                                font.family: ValoraTheme.interfaceFont
                                font.pixelSize: ValoraTheme.typeDisplay + 8
                                font.weight: Font.DemiBold
                                wrapMode: Text.Wrap
                            }
                            Text {
                                Layout.fillWidth: true
                                objectName: "weather-status"
                                text: weatherCard.ready ? ValoraWeather.result.city
                                    : !weatherCard.enabledWeather ? qsTr("Weather is off")
                                    : !ValoraWeather.city ? qsTr("Enter a city")
                                    : ValoraWeather.loading ? qsTr("Loading…") : qsTr("Check the city name and connection")
                                textFormat: Text.PlainText
                                color: ValoraTheme.text
                                font.family: ValoraTheme.interfaceFont
                                font.pixelSize: ValoraTheme.typeBody
                                wrapMode: Text.Wrap
                            }
                            Text {
                                Layout.fillWidth: true
                                text: "Open-Meteo  ·  " + ValoraConfig.weatherMinutes + " " + qsTr("min")
                                color: ValoraTheme.textMuted
                                font.family: ValoraTheme.interfaceFont
                                font.pixelSize: ValoraTheme.typeClock
                                wrapMode: Text.Wrap
                            }
                        }
                    }
                    ValoraActionButton {
                        objectName: "weather-refresh"
                        Layout.alignment: weatherBody.columns === 1 ? Qt.AlignRight : Qt.AlignVCenter
                        label: qsTr("Refresh")
                        icon: "refresh"
                        enabled: weatherCard.enabledWeather && ValoraWeather.city !== "" && !ValoraWeather.loading
                        onTriggered: ValoraWeather.refresh()
                    }
                }
            }
            ValoraTimeSource {
                id: weatherClock
                running: root.inViewport && forecastHours.visible
            }
            ValoraForecastStrip {
                id: forecastHours
                width: parent.width
                visible: weatherCard.ready
                height: visible ? implicitHeight : 0
                hour: ValoraWeather.available ? ValoraWeather.hourIndex(ValoraWeather.cityTime(weatherClock.now)) : -1
            }
        }
    }

    Component {
        id: screenTime

        Column {
            id: activity
            spacing: 6
            readonly property var ranking: ValoraFocusTime.enabled ? ValoraFocusTime.ranking : []
            readonly property real total: ranking.length ? Object.values(ValoraFocusTime.totals)
                .reduce((sum, duration) => sum + duration, 0) : 0
            function duration(ms: real): string {
                const minutes = Math.floor(ms / 60000)
                return minutes + ":" + String(Math.floor(ms / 1000) % 60).padStart(2, "0")
            }

            ValoraSettingsSummary {
                width: parent.width
                title: !ValoraFocusTime.enabled ? qsTr("Tracking is off")
                    : activity.ranking.length === 0 ? qsTr("Waiting for a focused application")
                    : qsTr("Total focus time") + "   " + activity.duration(activity.total)
                detail: qsTr("Minutes and seconds · This session only")
                icon: "timelapse"
                actions: ValoraActionButton {
                    label: qsTr("Clear session")
                    icon: "delete_sweep"
                    enabled: activity.ranking.length > 0
                    onTriggered: ValoraFocusTime.clearSession()
                }
            }
            Repeater {
                model: activity.ranking
                delegate: Rectangle {
                    id: usage

                    required property string modelData
                    readonly property real elapsed: ValoraFocusTime.totals[modelData] ?? 0
                    height: 48
                    width: activity.width
                    color: ValoraTheme.surfaceSubtle
                    radius: ValoraTheme.radiusSmall
                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 7
                        height: 4
                        radius: 2
                        color: ValoraTheme.borderFaint
                        Rectangle {
                            height: parent.height
                            radius: parent.radius
                            color: ValoraTheme.accent
                            // Share of the session total, not a misleading
                            // relative bar anchored to the longest-used app.
                            width: parent.width * usage.elapsed / Math.max(1, activity.total)
                        }
                    }
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 13
                        anchors.rightMargin: 13
                        anchors.bottomMargin: 7
                        Text {
                            Layout.fillWidth: true
                            text: usage.modelData.slice(4)
                            textFormat: Text.PlainText
                            font.family: ValoraTheme.interfaceFont
                            font.pixelSize: ValoraTheme.typeBody
                            color: ValoraTheme.text
                            elide: Text.ElideMiddle
                        }
                        Text {
                            text: activity.duration(usage.elapsed) + "  ·  " + Math.round(100 * usage.elapsed / Math.max(1, activity.total)) + "%"
                            font.family: ValoraTheme.interfaceFont
                            font.pixelSize: ValoraTheme.typeClock
                            font.weight: Font.DemiBold
                            color: ValoraTheme.text
                        }
                    }
                }
            }
        }
    }

    Component {
        id: message

        Item {
            implicitHeight: sample.implicitHeight
            ValoraNotificationCard {
                id: sample
                enabled: false
                width: Math.min(parent.width, 420)
                anchors.horizontalCenter: parent.horizontalCenter
                notification: ({
                    appName: "Valora", summary: qsTr("Live preview"),
                    body: qsTr("This sample shows how longer messages wrap. Adjust the card size and line limit to see the result before the next notification arrives."),
                    actions: [], urgency: "normal"
                })
            }
        }
    }

    Component {
        id: search

        ValoraSurface {
            id: launcher
            implicitHeight: sampleBox.implicitHeight + 32
            surfaceRadius: ValoraTheme.radiusLarge
            idleColor: ValoraTheme.surfaceDeep
            ValoraSurface {
                id: sampleBox
                anchors.centerIn: parent
                width: Math.min(parent.width - 30, Math.max(244, (parent.width - 30) * ValoraConfig.launcherWidth / 920))
                implicitHeight: layout.implicitHeight + 24
                idleColor: ValoraTheme.surfaceRaised
                ColumnLayout {
                    id: layout
                    anchors.centerIn: parent
                    width: parent.width - 24
                    spacing: 10
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        ValoraIcon { text: "search"; color: ValoraTheme.accent; iconSize: 18 }
                        Text {
                            Layout.fillWidth: true
                            text: qsTr("Results") + "  ·  " + ValoraConfig.launcherResults
                            color: ValoraTheme.textMuted
                            elide: Text.ElideRight
                            font.family: ValoraTheme.interfaceFont
                            font.pixelSize: ValoraTheme.typeClock
                        }
                        ValoraActionButton {
                            dense: true
                            label: qsTr("Try search")
                            icon: "north_east"
                            onTriggered: ValoraState.toggleSurface("launcher")
                        }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 32
                        radius: ValoraTheme.radius
                        color: ValoraTheme.surfaceDeep
                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 6
                            ValoraIcon { text: "search"; color: ValoraTheme.textMuted; iconSize: 16 }
                            Text {
                                Layout.fillWidth: true
                                text: qsTr("Search Valora")
                                color: ValoraTheme.textMuted
                                font.family: ValoraTheme.interfaceFont
                                font.pixelSize: ValoraTheme.typeClock
                                elide: Text.ElideRight
                            }
                        }
                    }
                    GridLayout {
                        Layout.fillWidth: true
                        columns: width >= 390 ? 5 : 3
                        columnSpacing: 4
                        rowSpacing: 4
                        Repeater {
                            model: ValoraSearch.modes
                            delegate: Rectangle {
                                required property int index
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                Layout.minimumWidth: 0
                                implicitHeight: 26
                                radius: ValoraTheme.radiusSmall
                                color: index === 0 ? ValoraTheme.accentSoft : ValoraTheme.surfaceDeep
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 4
                                    spacing: 4
                                    ValoraIcon { text: modelData.icon; color: ValoraTheme.textMuted; iconSize: 14 }
                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.label
                                        color: ValoraTheme.text
                                        font.family: ValoraTheme.interfaceFont
                                        font.pixelSize: ValoraTheme.typeLabel
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                        }
                    }
                    Row {
                        Layout.alignment: Qt.AlignHCenter
                        visible: icons.count > 0
                        spacing: 12
                        Repeater {
                            id: icons
                            model: ValoraConfig.launcherPinned ? ValoraSearch.pinnedApps.slice(0, Math.max(0, Math.floor(layout.width / 40))) : []
                            delegate: ValoraAdaptiveIcon {
                                required property var modelData
                                iconSource: modelData.icon || modelData.id
                                iconSize: 27
                            }
                        }
                    }
                    Repeater {
                        model: ValoraSearch.browseResults(Math.min(ValoraConfig.launcherResults, 4))
                        delegate: Rectangle {
                            id: result
                            required property int index
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: 30
                            radius: ValoraTheme.radiusSmall
                            color: index === 0 ? ValoraTheme.accentSoft : ValoraTheme.surfaceSubtle
                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 5
                                spacing: 7
                                Loader {
                                    Layout.preferredWidth: 18
                                    Layout.preferredHeight: 18
                                    sourceComponent: result.modelData.iconType === "system" ? appIcon : symbolIcon
                                    Component {
                                        id: appIcon
                                        ValoraAdaptiveIcon { iconSource: result.modelData.iconName || ""; iconSize: 18 }
                                    }
                                    Component {
                                        id: symbolIcon
                                        ValoraIcon { text: result.modelData.iconName || "apps"; iconSize: 18; color: ValoraTheme.accent }
                                    }
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: result.modelData.name
                                    textFormat: Text.PlainText
                                    color: ValoraTheme.text
                                    font.family: ValoraTheme.interfaceFont
                                    font.pixelSize: ValoraTheme.typeClock
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: edges

        ValoraSurface {
            id: frame
            implicitHeight: 128
            surfaceRadius: ValoraTheme.radiusLarge
            idleColor: ValoraTheme.surfaceDeep
            RowLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 12
                Rectangle {
                    Layout.preferredWidth: Math.min(196, frame.width * 0.37)
                    Layout.fillHeight: true
                    color: ValoraTheme.surfaceRaised
                    radius: ValoraConfig.screenRoundingMode === 0 ? 1 : Math.min(34, ValoraConfig.screenCornerRadius * 0.42)
                    border.width: ValoraConfig.frameEnabled ? Math.max(1, Math.round(ValoraConfig.frameThickness * 0.45)) : 0
                    border.color: ValoraTheme.accent
                    ValoraIcon {
                        anchors.centerIn: parent
                        text: "desktop_windows"
                        color: ValoraTheme.textMuted
                        iconSize: 27
                    }
                    Repeater {
                        model: ValoraConfig.hotCornersEnabled ? 2 : 0
                        Rectangle {
                            required property int index
                            width: Math.min(parent.width * 0.4, 8 + ValoraConfig.hotCornerRegionWidth * 0.1)
                            height: Math.max(5, ValoraConfig.hotCornerRegionHeight * 0.25)
                            radius: 5
                            y: parent.height - height - 8
                            x: index === 0 ? 10 : parent.width - width - 10
                            color: ValoraTheme.accent
                        }
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Repeater {
                        model: [ValoraConfig.hotCornerBottomLeftAction, ValoraConfig.hotCornerBottomRightAction]
                        delegate: RowLayout {
                            required property int index
                            required property string modelData
                            Layout.fillWidth: true
                            spacing: 8
                            ValoraIcon {
                                text: index === 0 ? "south_west" : "south_east"
                                color: ValoraTheme.accent
                                iconSize: 16
                            }
                            Text {
                                Layout.fillWidth: true
                                text: ValoraConfig.hotCornersEnabled
                                    ? ValoraActionRegistry.definition(modelData)?.label ?? qsTr("None") : qsTr("Off")
                                font.family: ValoraTheme.interfaceFont
                                font.pixelSize: ValoraTheme.typeBody
                                elide: Text.ElideRight
                                color: ValoraTheme.text
                            }
                        }
                    }
                }
            }
        }
    }
}
