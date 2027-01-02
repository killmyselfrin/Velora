pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.modules.valora.config
import qs.modules.valora.services
import "config/LockComposition.js" as Composition

// Presentation only. The session lock supplies its own controls synchronously.
// The settings preview never instantiates the lock context or any input field.
Rectangle {
    id: root

    required property date now
    property alias controls: controlColumn.data
    property real viewportWidth: parent?.width ?? 0
    property real viewportHeight: parent?.height ?? 0
    property bool entered: false
    property bool preview: false
    // Settings can stage presentation-only values. The session lock always
    // follows the committed model, regardless of a preview's draft.
    property string outputName: ""
    property string previewLayout: ValoraConfig.lockStyle
    property bool previewPrivate: ValoraConfig.lockPrivate
    property real previewDim: ValoraConfig.lockWallpaperDim
    property var previewPositions: ({})
    readonly property var committedComposition: ValoraConfig.lockCompositionForScreen(outputName)
    readonly property string effectiveLayout: preview ? previewLayout : committedComposition.style ?? ValoraConfig.lockStyle
    readonly property real effectiveDim: preview ? previewDim : committedComposition.dim ?? ValoraConfig.lockWallpaperDim
    readonly property var effectivePositions: preview ? previewPositions : committedComposition.positions ?? ({})
    readonly property bool sidesReady: information.status === Loader.Ready && activity.status === Loader.Ready
    readonly property bool cinema: effectiveLayout === "cinematic"
    readonly property bool minimal: effectiveLayout === "minimal"
    readonly property bool privateMode: (preview ? previewPrivate : ValoraConfig.lockPrivate) || minimal
    readonly property bool compact: privateMode || cinema || viewportWidth < 920 || viewportHeight < 650
    readonly property string displayName: privateMode ? "" : ValoraConfig.profileDisplayName
        || ValoraPaths.username || qsTr("User")
    readonly property real fullWidth: Math.max(1, Math.min(viewportWidth - 36, compact ? 410 : 1216))
    readonly property real sideWidth: (fullWidth - 100) / 3
    readonly property real sideInset: 22 + (width - fullWidth) / 2
    readonly property bool animate: visible && ValoraMotion.transformMotionEnabled
    property real reveal: !compact && sidesReady ? 1 : 0
    readonly property var composition: compositionFor(effectivePositions)
    readonly property bool customMode: composition.active.length > 0
    readonly property bool customClock: composition.active.includes("clock")
    readonly property real viewportX: (viewportWidth - width) / 2
    readonly property real viewportY: (viewportHeight - height) / 2

    function compositionFor(positions): var {
        return Composition.layout(viewportWidth, viewportHeight, fullWidth, height, compact, height >= 240, positions)
    }

    // Only the Studio consumes these rectangles. They are in stage-local
    // coordinates, including the visible card background where applicable.
    function handleRect(key): rect {
        if (key === "clock" && !customClock) {
            const bottom = dateLabel.visible ? dateLabel.y + dateLabel.height : clockLabel.y + clockLabel.height
            return clockLabel.visible ? Qt.rect(centerColumn.x + clockLabel.x, centerColumn.y + clockLabel.y,
                                                 clockLabel.width, bottom - clockLabel.y) : Qt.rect(0, 0, 0, 0)
        }
        if (key !== "clock" && !compact && !customMode) {
            const item = key === "information" ? information : activity
            return Qt.rect(item.x - 8, item.y - 8, item.width + 16, item.height + 16)
        }
        const box = composition.rects[key]
        return box ? Qt.rect(box.x - viewportX, box.y - viewportY, box.width, box.height) : Qt.rect(0, 0, 0, 0)
    }

    // Side panels keep their final geometry. The centre never changes size
    // while the dashboard opens, even if a service is slow to start.
    width: compact || customMode ? fullWidth : (sideWidth + 36) * (1 - reveal) + fullWidth * reveal
    height: compact ? Math.max(168, Math.min(minimal ? 298 : 460, viewportHeight - 112))
        : Math.min(520, viewportHeight - 132)
    clip: !customMode && !compact && width < fullWidth
    radius: 28
    readonly property color cardColor: Qt.alpha(ValoraTheme.surfaceDeep, cinema ? 0.75 : 0.94)
    color: customMode ? "transparent" : cardColor
    border.color: customMode ? "transparent" : ValoraTheme.borderStrong

    // In a custom composition each group is a separate card. The central
    // authentication card is always at its original logical position.
    Rectangle {
        visible: root.customMode
        anchors.centerIn: parent
        width: root.compact ? root.fullWidth : root.sideWidth + 36
        height: root.height
        radius: root.radius
        color: root.cardColor
        border.color: ValoraTheme.borderStrong
    }
    Repeater {
        model: root.customMode && !root.compact ? ["information", "activity"] : []
        delegate: Rectangle {
            required property string modelData
            readonly property rect box: root.handleRect(modelData)
            x: box.x; y: box.y; width: box.width; height: box.height
            radius: ValoraTheme.radiusLarge
            color: root.cardColor
            border.color: ValoraTheme.borderStrong
            opacity: root.reveal * root.reveal
        }
    }

    Rectangle {
        id: movedClock
        visible: root.customClock
        readonly property rect box: root.handleRect("clock")
        x: box.x; y: box.y; width: box.width; height: box.height
        radius: ValoraTheme.radiusLarge
        color: root.cardColor
        border.color: ValoraTheme.borderStrong
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 4
            CenterLabel {
                text: clockLabel.text
                font: clockLabel.font
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 22
            }
            CenterLabel {
                text: dateLabel.text
                visible: dateLabel.visible
                color: ValoraTheme.textMuted
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 10
            }
        }
    }
    Behavior on reveal {
        enabled: root.animate && !root.compact
        NumberAnimation { duration: ValoraMotion.enter; easing.type: ValoraMotion.easeEnter }
    }

    component Tile: Rectangle {
        radius: ValoraTheme.radiusLarge
        color: ValoraTheme.surfaceRaised
        border.color: ValoraTheme.borderFaint
    }

    component Meter: Tile {
        id: meter
        required property string title
        required property string symbol
        required property string value
        required property real level
        property bool wide: false
        readonly property real fraction: Math.min(1, Math.max(0, level / 100))
        readonly property int inset: width < 150 ? 10 : 14
        Layout.columnSpan: wide ? 2 : 1
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 1
        Layout.preferredHeight: wide ? 0.6 : 1
        Rectangle {
            anchors { bottom: parent.bottom; left: parent.left; margins: 4 }
            width: Math.max(0, meter.width - 8) * (meter.wide ? meter.fraction : 1)
            height: Math.max(0, meter.height - 8) * (meter.wide ? 1 : meter.fraction)
            radius: Math.min(ValoraTheme.radius, height / 2, width / 2)
            color: ValoraTheme.accentSoft
            Behavior on height {
                enabled: meter.visible && root.animate && !meter.wide
                NumberAnimation { duration: ValoraMotion.standard; easing.type: ValoraMotion.easeStandard }
            }
            Behavior on width {
                enabled: meter.visible && root.animate && meter.wide
                NumberAnimation { duration: ValoraMotion.standard; easing.type: ValoraMotion.easeStandard }
            }
        }
        RowLayout {
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: meter.inset }
            spacing: 5
            ValoraIcon { text: meter.symbol; iconSize: 17; color: ValoraTheme.accent }
            ValoraLabel {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: meter.title
                color: ValoraTheme.textMuted
                font.pixelSize: meter.width < 150 ? ValoraTheme.typeClock : ValoraTheme.typeBody
            }
        }
        ValoraLabel {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: meter.inset }
            horizontalAlignment: Text.AlignRight
            text: meter.value
            font.pixelSize: 24
            minimumPixelSize: 15
            fontSizeMode: Text.HorizontalFit
            font.weight: Font.DemiBold
        }
    }

    component CenterLabel: ValoraLabel {
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        horizontalAlignment: Text.AlignHCenter
    }

    Loader {
        id: information
        active: !root.compact && root.visible
        asynchronous: true
        opacity: root.reveal * root.reveal
        x: root.customMode ? root.handleRect("information").x + 8 : root.sideInset
        y: root.customMode ? root.handleRect("information").y + 8 : 22
        width: root.sideWidth
        height: root.height - 44
        sourceComponent: ColumnLayout {
            id: left
            spacing: 14
            readonly property var stats: ValoraSystemInfo.lockStats
            readonly property var weather: ValoraWeather.result
            readonly property int hour: ValoraWeather.hourIndex(ValoraWeather.cityTime(root.now))
            readonly property bool showWeather: !!ValoraWeather.city && ValoraWeather.available
            Component.onCompleted: ValoraSystemInfo.lockReaders++
            Component.onDestruction: ValoraSystemInfo.lockReaders--

            // The lock cannot change location settings. Keep the space
            // useful offline and never initiate a location request here.
            ColumnLayout {
                visible: !left.showWeather
                Layout.fillWidth: true
                Layout.preferredHeight: 116
                spacing: 6
                RowLayout {
                    spacing: 8
                    ValoraIcon { text: "calendar_month"; color: ValoraTheme.accent; iconSize: 19 }
                    ValoraLabel {
                        Layout.fillWidth: true
                        text: week.locale.standaloneMonthName(root.now.getMonth(), Locale.LongFormat)
                        font.capitalization: Font.Capitalize
                        font.pixelSize: ValoraTheme.typeTitle
                        font.weight: Font.DemiBold
                    }
                    ValoraLabel { text: root.now.getFullYear(); color: ValoraTheme.textMuted }
                }
                ValoraWeekStrip {
                    id: week
                    Layout.fillWidth: true
                    today: root.now
                    todayIndex: (today.getDay() + 6) % 7
                }
            }
            RowLayout {
                Layout.fillWidth: true
                visible: left.showWeather
                Layout.preferredHeight: 116
                spacing: 6
                Column {
                    spacing: 5
                    ValoraIcon { text: ValoraWeather.currentIcon; iconSize: 36; color: ValoraTheme.accent }
                    ValoraLabel { text: ValoraWeather.temperature || "—"; font.pixelSize: root.sideWidth < 308 ? 24 : 30; font.weight: Font.DemiBold }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 15
                    ValoraLabel {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignRight
                        text: left.weather.city || ValoraWeather.city || qsTr("Weather")
                        font.weight: Font.DemiBold
                        font.pixelSize: 16
                    }
                    ValoraForecastStrip {
                        id: forecast
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        hour: left.showWeather ? left.hour : -1
                        futureOnly: true
                    }
                    ValoraLabel {
                        visible: !forecast.hourSlots
                        Layout.alignment: Qt.AlignRight
                        color: ValoraTheme.textMuted
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignRight
                        text: qsTr("Forecast unavailable")
                    }
                }
            }
            GridLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                columns: 2; columnSpacing: 10; rowSpacing: 10
                Meter { title: qsTr("CPU"); symbol: "memory"; level: left.stats.cpu ?? 0; value: left.stats.cpu == null ? "—" : level + "%" }
                Meter { title: qsTr("RAM"); symbol: "memory_alt"; level: left.stats.ram ?? 0; value: left.stats.memory == null ? "—" : left.stats.memory + " GiB" }
                Meter {
                    visible: left.stats.temp != null
                    title: qsTr("Temperature")
                    symbol: "thermostat"
                    level: left.stats.temp ?? 0
                    value: level + "°"
                }
                Meter {
                    wide: left.stats.temp == null
                    title: qsTr("Disk")
                    symbol: "hard_drive"
                    level: left.stats.disk ?? 0
                    value: left.stats.disk == null ? "—" : level + "%"
                }
            }
        }
    }

    Loader {
        id: activity
        active: !root.compact && root.visible
        asynchronous: true
        opacity: root.reveal * root.reveal
        width: root.sideWidth
        height: root.height - 44
        x: root.customMode ? root.handleRect("activity").x + 8 : root.width - width - root.sideInset
        y: root.customMode ? root.handleRect("activity").y + 8 : 22
        sourceComponent: ColumnLayout {
            spacing: 12
            Tile {
                Layout.fillWidth: true
                Layout.fillHeight: true
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 10
                    RowLayout {
                        ValoraLabel { Layout.fillWidth: true; text: qsTr("Notifications"); font.weight: Font.DemiBold }
                        ValoraIcon { text: "lock"; iconSize: 16; color: ValoraTheme.accent }
                        ValoraLabel { text: ValoraNotifications.history.length }
                    }
                    Rectangle { Layout.fillWidth: true; height: 1; color: ValoraTheme.border }
                    Repeater {
                        model: root.preview ? [] : ValoraNotifications.appNameList.slice(0, 4)
                        delegate: RowLayout {
                            required property string modelData
                            Layout.preferredHeight: 44
                            ValoraIcon { text: "notifications"; color: ValoraTheme.accent; iconSize: 19 }
                            ValoraLabel { Layout.fillWidth: true; text: parent.modelData }
                            ValoraLabel { text: ValoraNotifications.groupsByAppName[parent.modelData]?.count ?? 0 }
                        }
                    }
                    Item { Layout.fillHeight: true }
                    ValoraIcon {
                        visible: !ValoraNotifications.history.length
                        Layout.alignment: Qt.AlignHCenter
                        text: "notifications_none"; iconSize: 34; color: ValoraTheme.textMuted
                    }
                    ValoraLabel {
                        Layout.alignment: Qt.AlignHCenter
                        color: ValoraTheme.textMuted
                        text: ValoraNotifications.history.length ? qsTr("Unlock to read") : qsTr("No notifications")
                    }
                    Item { Layout.fillHeight: true }
                }
            }
            RowLayout {
                spacing: 12
                Tile {
                    Layout.preferredWidth: ValoraMedia.available && root.sideWidth >= 310 ? 72 : 48
                    Layout.preferredHeight: Layout.preferredWidth
                    ValoraIcon {
                        anchors.centerIn: parent
                        text: "music_note"
                        iconSize: 24
                        color: ValoraMedia.available ? ValoraTheme.accent : ValoraTheme.textMuted
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    ValoraLabel {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: !ValoraMedia.available ? qsTr("Nothing playing")
                            : root.preview ? qsTr("Media player") : ValoraMedia.title || qsTr("Media player")
                        font.weight: ValoraMedia.available ? Font.DemiBold : Font.Normal
                        color: ValoraMedia.available ? ValoraTheme.text : ValoraTheme.textMuted
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                    }
                    ValoraPlaybackControls {
                        visible: ValoraMedia.available
                        enabled: !root.preview
                        buttonSize: 34
                        playSize: 34
                        playing: ValoraMedia.isPlaying
                        canGoPrevious: ValoraMedia.canGoPrevious
                        canTogglePlaying: ValoraMedia.canTogglePlaying
                        canGoNext: ValoraMedia.canGoNext
                        onPreviousRequested: if (!root.preview) ValoraMedia.previous()
                        onTogglePlayingRequested: if (!root.preview) ValoraMedia.togglePlaying()
                        onNextRequested: if (!root.preview) ValoraMedia.next()
                    }
                }
            }
        }
    }

    ColumnLayout {
        id: centerColumn
        z: 1
        anchors.centerIn: parent
        width: Math.max(1, root.compact ? root.width - 36 : root.sideWidth)
        spacing: 12

        ValoraProfileAvatar {
            id: portrait
            visible: root.height >= 368 && !root.minimal
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: Math.min(142, root.height - (root.cinema ? 306 : 276))
            Layout.preferredHeight: Layout.preferredWidth
            border.color: ValoraTheme.accentBorder
            inset: 4
            identity: root.displayName
            source: root.privateMode || !visible ? "" : ValoraPaths.fileUrl(ValoraConfig.profileAvatarPath)
            sourceSize: Qt.size(284, 284)
            fallback: ValoraDesktopVelaWidget {
                width: 154
                height: 138
                scale: portrait.width / 212
                flutter: arrival.running
                Timer {
                    id: arrival
                    running: root.entered && root.animate && portrait.visible
                    interval: 3800
                }
            }
        }
        CenterLabel {
            id: clockLabel
            visible: root.height >= 240
            opacity: root.customClock ? 0 : 1
            Accessible.ignored: root.customClock
            text: Qt.formatTime(root.now, ValoraConfig.barClock24Hour ? "HH:mm" : "h:mm AP")
            font.pixelSize: root.cinema && root.height >= 420 ? 66 : 42
            font.weight: root.cinema ? Font.Light : Font.DemiBold
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 22
        }
        CenterLabel {
            id: dateLabel
            visible: root.height >= 280
            opacity: root.customClock ? 0 : 1
            Accessible.ignored: root.customClock
            text: Qt.locale(ValoraLocale.language).toString(root.now, "dddd, d MMMM")
            color: ValoraTheme.textMuted
        }
        CenterLabel {
            visible: !root.privateMode
            Layout.topMargin: root.height > 320 ? 10 : 0
            text: root.displayName
            font.weight: Font.DemiBold
            font.pixelSize: 15
        }
        ColumnLayout {
            id: controlColumn
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: 12
        }
    }
}
