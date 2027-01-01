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
            case "lockscreen": return lock
            case "weather": return ValoraWeather.city ? forecast : null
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
            ValoraSettingsSummary {
                width: parent.width
                title: ValoraWeather.available ? ValoraWeather.result.city + "   " + ValoraWeather.temperature
                    : ValoraWeather.loading ? qsTr("Loading…") : qsTr("Check the city name and connection")
                detail: "Open-Meteo  ·  " + ValoraConfig.weatherMinutes + " " + qsTr("min")
                icon: ValoraWeather.currentIcon
                actions: ValoraActionButton {
                    label: qsTr("Refresh")
                    icon: "refresh"
                    enabled: !ValoraWeather.loading
                    onTriggered: ValoraWeather.refresh()
                }
            }
            ValoraTimeSource {
                id: weatherClock
                running: ValoraWeather.available && forecastHours.visible
            }
            ValoraForecastStrip {
                id: forecastHours
                width: parent.width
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
            function duration(ms: real): string {
                const minutes = Math.floor(ms / 60000)
                return minutes + ":" + String(Math.floor(ms / 1000) % 60).padStart(2, "0")
            }

            ValoraSettingsSummary {
                width: parent.width
                title: !ValoraFocusTime.enabled ? qsTr("Tracking is off")
                    : activity.ranking.length === 0 ? qsTr("Waiting for a focused application")
                    : qsTr("Total focus time") + "   " + activity.duration(Object.values(ValoraFocusTime.totals)
                        .reduce((sum, duration) => sum + duration, 0))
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
                    height: 38
                    width: activity.width
                    color: ValoraTheme.surfaceSubtle
                    radius: ValoraTheme.radiusSmall
                    Rectangle {
                        height: parent.height
                        radius: parent.radius
                        color: ValoraTheme.accentSoft
                        width: parent.width * usage.elapsed / Math.max(1, ValoraFocusTime.totals[activity.ranking[0]] ?? 0)
                    }
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 13
                        anchors.rightMargin: 13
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
                            text: activity.duration(usage.elapsed)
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
        id: lock

        ValoraPreviewFrame {
            id: sample
            readonly property int baseHeight: width < 500 ? 166 : 210
            readonly property int zoomHeight: Math.round(Math.min(414, 22 + (width - 110) * stage.height / stage.fullWidth))
            readonly property bool canZoom: zoomHeight > baseHeight + 40
            property bool enlarged: false
            implicitHeight: enlarged && canZoom ? zoomHeight : baseHeight
            Behavior on implicitHeight {
                enabled: sample.visible && root.inViewport && ValoraMotion.panelTransformEnabled
                NumberAnimation { duration: ValoraMotion.panelEnterDuration; easing.type: ValoraMotion.easeEmphasized }
            }
            wallpaper: root.wallpaperPreviewUrl
            resolution: stage.cinema ? 820 : 300
            shadeGradient: ValoraLockTint {}

            ValoraTimeSource {
                id: clock
                running: stage.visible
            }
            ValoraLockStage {
                id: stage
                anchors.centerIn: parent
                viewportWidth: Screen.width
                viewportHeight: Screen.height
                visible: root.inViewport
                enabled: false
                preview: true
                entered: true
                now: clock.now
                scale: Math.max(0, Math.min((sample.width - 24) / fullWidth, (sample.height - 22) / height))

                // Match the form's footprint without constructing interactive
                // controls or looking up any authentication state.
                controls: [
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 52
                        radius: 14
                        color: ValoraTheme.surfaceHover
                        border.color: ValoraTheme.accentBorder
                        ValoraIcon {
                            anchors.centerIn: parent
                            text: stage.privateMode ? "shield" : "lock"
                            color: ValoraTheme.textMuted
                            iconSize: 24
                        }
                    },
                    Item { Layout.preferredHeight: 32 }
                ]
            }
            ValoraIconButton {
                id: zoom
                visible: sample.canZoom
                anchors { top: parent.top; right: parent.right; margins: 10 }
                buttonSize: 34
                iconSize: 19
                icon: sample.enlarged ? "zoom_out" : "zoom_in"
                idleColor: Qt.alpha(ValoraTheme.background, 0.94)
                hoverColor: Qt.alpha(ValoraTheme.surfaceHover, 0.98)
                Accessible.name: sample.enlarged ? qsTr("Shrink preview") : qsTr("Enlarge preview")
                Accessible.role: Accessible.Button
                Accessible.onPressAction: clicked()
                onClicked: sample.enlarged = !sample.enlarged
                ValoraHint { visible: zoom.pointerInside; text: zoom.Accessible.name }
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
                    Row {
                        Layout.alignment: Qt.AlignHCenter
                        visible: icons.count > 0
                        spacing: 12
                        Repeater {
                            id: icons
                            model: ValoraSearch.pinnedApps.slice(0, Math.max(0, Math.floor(layout.width / 40)))
                            delegate: ValoraAdaptiveIcon {
                                required property var modelData
                                iconSource: modelData.icon || modelData.id
                                iconSize: 27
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
