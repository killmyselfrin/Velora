pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls

import qs.modules.valora.config
import qs.modules.valora.services

// Reflow the day view in logical pixels. The calendar remains usable at a
// large desktop scale; only the shortest screens need vertical scrolling.
Flickable {
    id: board

    signal settingsRequested()
    readonly property var locale: Qt.locale(ValoraLocale.language)
    readonly property date now: timeSource.now
    readonly property date cityTime: ValoraWeather.cityTime(now)
    readonly property var daily: ValoraWeather.result.daily
    readonly property var hours: ValoraWeather.result.hourly
    readonly property int first: daily?.time?.indexOf(cityTime.toISOString().slice(0, 10)) ?? -1
    readonly property int dayCount: first < 0 ? 0 : Math.max(0, Math.min(5, (daily?.time?.length ?? 0) - first))
    readonly property bool ready: dayCount > 0 && ValoraWeather.available
    property int selected: 0
    readonly property int day: first + selected
    readonly property int hour: {
        if (!ready) return -1
        const local = new Date(cityTime)
        local.setUTCDate(local.getUTCDate() + selected)
        return ValoraWeather.hourIndex(local)
    }
    readonly property string dawn: daily?.sunrise?.[first]?.slice(-5) ?? ""
    readonly property string dusk: daily?.sunset?.[first]?.slice(-5) ?? ""
    readonly property bool solar: ready && !!dawn && !!dusk && minutes(dusk) > minutes(dawn)
    readonly property real progress: solar
        ? Math.max(0, Math.min(1, (cityTime.getUTCHours() * 60 + cityTime.getUTCMinutes() - minutes(dawn)) / (minutes(dusk) - minutes(dawn))))
        : (now.getHours() * 60 + now.getMinutes()) / 1440

    property date month: now
    readonly property int monthNumber: month.getMonth()
    readonly property int year: month.getFullYear()
    readonly property int start: (new Date(year, monthNumber, 1).getDay() + 6) % 7
    readonly property bool stacked: width < 600
    readonly property bool condensed: stacked || (ready && width < 968)
    readonly property int inset: width < 720 || condensed ? 12 : 18
    readonly property int gutter: width < 720 ? 16 : 28
    readonly property int monthWidth: stacked ? width - inset * 2
        : Math.floor((width - inset * 2 - (condensed || !ready ? gutter : gutter * 2))
            * (condensed ? 0.5 : ready ? 0.306 : 0.448))
    readonly property int columnHeight: 306
    readonly property int bodyTop: inset + (condensed ? 52 : 0)
    readonly property int bodyEnd: bodyTop + (stacked && ready ? columnHeight * 2 + gutter : columnHeight)
    readonly property int hourCount: hours?.time?.length ?? 0
    readonly property bool showHours: ready && hour >= 0 && hour < hourCount
    // Align the window to the selected hour. Do not lose that slot when
    // the provider returns a short final day or the date changes.
    readonly property int hoursBefore: showHours ? Math.floor(hour / 3) : 0
    readonly property int hoursAfter: showHours ? Math.floor((hourCount - 1 - hour) / 3) : 0
    readonly property int hourSlots: showHours ? Math.min(outlook.width < 345 ? 5 : 7, hoursBefore + hoursAfter + 1) : 0
    readonly property int startHour: hour - 3 * Math.min(hoursBefore, Math.max(1, hourSlots - 1 - hoursAfter))
    implicitWidth: ready ? 1048 : 736
    implicitHeight: bodyEnd + inset + (condensed && (showHours || !ready) ? 76 : 0)
    contentHeight: implicitHeight
    contentWidth: width
    boundsBehavior: Flickable.StopAtBounds
    clip: true
    interactive: contentHeight > height
    Controls.ScrollBar.vertical: Controls.ScrollBar { policy: Controls.ScrollBar.AsNeeded }

    onFirstChanged: selected = 0
    onDayCountChanged: if (selected >= dayCount) selected = 0
    onHeightChanged: returnToBounds()
    Keys.onLeftPressed: shift(-1)
    Keys.onRightPressed: shift(1)
    Keys.onDownPressed: scrollBy(76)
    Keys.onUpPressed: scrollBy(-76)
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Home) {
            resetDate()
            event.accepted = true
        } else if (event.key === Qt.Key_End || event.key === Qt.Key_PageDown || event.key === Qt.Key_PageUp) {
            scrollBy(event.key === Qt.Key_End ? contentHeight : event.key === Qt.Key_PageDown ? height : -height)
            event.accepted = true
        }
    }

    function minutes(s) { return Number(s.slice(0, 2)) * 60 + Number(s.slice(-2)) }
    function metric(value, suffix) { return Number.isFinite(value) ? Math.round(value) + suffix : "—" }
    function shift(n) {
        month = new Date(year, monthNumber + n, 1)
        dates.arrive(n)
    }
    function resetDate() {
        const distance = (now.getFullYear() - year) * 12 + now.getMonth() - monthNumber
        month = Qt.binding(() => board.now)
        if (distance) dates.arrive(distance)
        if (dayCells.itemAt(selected)?.activeFocus) calendarHome.forceActiveFocus(Qt.TabFocusReason)
        selected = 0
        contentY = 0
    }
    function scrollBy(delta: real): void {
        cancelFlick()
        contentY = Math.max(0, Math.min(contentHeight - height, contentY + delta))
    }
    function reveal(item: Item): void {
        if (!interactive || !item.activeFocus) return
        const y = item.mapToItem(contentItem, 0, 0).y
        contentY = Math.max(0, Math.min(contentHeight - height, Math.min(y - 8,
            Math.max(contentY, y + item.height + 8 - height))))
    }
    function selectDay(index: int): void {
        if (index < 0 || index >= dayCount) return
        selected = index
        dayCells.itemAt(index)?.forceActiveFocus(Qt.TabFocusReason)
        if (stacked && weather.height + outlook.height + 24 <= height)
            scrollBy(contentHeight)
    }

    ValoraTimeSource {
        id: timeSource
        running: board.visible
        seconds: ValoraConfig.barClockShowSeconds
    }

    component Label: Text {
        font.family: ValoraTheme.interfaceFont
        font.pixelSize: ValoraTheme.typeBody
        font.weight: Font.Medium
        color: ValoraTheme.text
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
        textFormat: Text.PlainText
    }

    Item {
        id: calendar
        x: board.inset
        y: board.bodyTop
        width: board.monthWidth
        height: board.columnHeight
        ValoraIconButton {
            icon: "chevron_left"
            buttonSize: 34
            Accessible.name: qsTr("Previous month")
            onClicked: board.shift(-1)
            onActiveFocusChanged: board.reveal(this)
        }
        Label {
            x: 38
            width: parent.width - 76
            height: 34
            text: board.locale.standaloneMonthName(board.monthNumber, Locale.LongFormat) + " " + board.year
            font.capitalization: Font.Capitalize
            font.weight: Font.DemiBold
            font.pixelSize: ValoraTheme.typeTitle
        }
        ValoraIconButton {
            anchors.right: parent.right
            icon: "chevron_right"
            buttonSize: 34
            Accessible.name: qsTr("Next month")
            onClicked: board.shift(1)
            onActiveFocusChanged: board.reveal(this)
        }
        Grid {
            id: dates
            y: 40
            columns: 7
            readonly property bool moving: visible && ValoraMotion.panelTransformEnabled
            function arrive(direction: int): void {
                if (!moving) return
                settle.stop()
                displacement.x = direction > 0 ? 8 : -8
                settle.start()
            }
            onMovingChanged: if (!moving) {
                settle.stop()
                displacement.x = 0
            }
            transform: Translate { id: displacement }
            NumberAnimation {
                id: settle
                target: displacement
                property: "x"
                to: 0
                duration: ValoraMotion.panelEnterDuration
                easing.type: ValoraMotion.easeEnter
            }
            Repeater {
                model: 7
                Label {
                    required property int index
                    width: calendar.width / 7
                    height: 24
                    text: board.locale.dayName((index + 1) % 7, Locale.ShortFormat)
                    font.pixelSize: ValoraTheme.typeClock
                    color: ValoraTheme.textMuted
                }
            }
            Repeater {
                model: 42
                Item {
                    id: cell
                    required property int index
                    readonly property date dayValue: new Date(board.year, board.monthNumber, index + 1 - board.start, 12)
                    readonly property bool current: dayValue.toDateString() === board.now.toDateString()
                    width: calendar.width / 7
                    height: 33
                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.min(31, parent.width)
                        height: 31
                        radius: ValoraTheme.radiusSmall
                        color: cell.current ? ValoraTheme.accent : "transparent"
                        Label {
                            anchors.fill: parent
                            text: cell.dayValue.getDate()
                            color: cell.current ? ValoraTheme.accentInk : ValoraTheme.text
                            opacity: cell.current || cell.dayValue.getMonth() === board.monthNumber ? 1 : 0.42
                        }
                    }
                }
            }
        }
        ValoraActionButton {
            id: calendarHome
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            label: qsTr("Today")
            icon: "today"
            onTriggered: board.resetDate()
            onActiveFocusChanged: board.reveal(this)
        }
    }

    Rectangle {
        visible: !board.stacked
        x: calendar.x + calendar.width + board.gutter / 2
        y: calendar.y + 6
        width: 1
        height: calendar.height - 12
        color: ValoraTheme.border
    }

    Item {
        id: clock
        x: board.condensed ? board.inset : calendar.x + calendar.width + board.gutter
        y: board.inset
        width: (board.condensed || !board.ready ? board.width - board.inset : weather.x - board.gutter) - x
        height: board.condensed ? 40 : board.columnHeight
        readonly property real dialWidth: Math.min(width - 28, 374)

        // A ticking seconds label does not repaint the arc.
        Loader {
            active: !board.condensed && board.visible
            anchors.horizontalCenter: parent.horizontalCenter
            width: clock.dialWidth
            height: width / 2 + 22
            y: 9
            sourceComponent: Canvas {
                property real fraction: board.progress
                property color tint: ValoraTheme.accent
                property color track: ValoraTheme.borderStrong
                onFractionChanged: requestPaint()
                onTintChanged: requestPaint()
                onTrackChanged: requestPaint()
                onWidthChanged: requestPaint()
                onPaint: {
                    const c = getContext("2d")
                    c.clearRect(0, 0, width, height)
                    const cx = width / 2, cy = height - 14, r = cx - 15
                    const angle = Math.PI * (1 + fraction)
                    c.lineCap = "round"
                    c.lineWidth = 4
                    c.beginPath()
                    c.strokeStyle = track
                    c.arc(cx, cy, r, Math.PI, 2 * Math.PI)
                    c.stroke()
                    if (fraction > 0) {
                        c.beginPath()
                        c.strokeStyle = tint
                        c.arc(cx, cy, r, Math.PI, angle)
                        c.stroke()
                    }
                    const x = cx + Math.cos(angle) * r, y = cy + Math.sin(angle) * r
                    c.fillStyle = tint
                    for (const radius of [13, 6]) {
                        c.globalAlpha = radius === 13 ? 0.22 : 1
                        c.beginPath()
                        c.arc(x, y, radius, 0, 2 * Math.PI)
                        c.fill()
                    }
                }
            }
        }
        Label {
            width: board.condensed ? parent.width * 0.5 : parent.width - 46
            x: board.condensed ? 0 : 23
            y: board.condensed ? 0 : clock.dialWidth * 0.29
            height: board.condensed ? 40 : 62
            font.pixelSize: board.condensed ? 26 : ValoraConfig.barClock24Hour ? 50 : 40
            minimumPixelSize: 16
            fontSizeMode: Text.HorizontalFit
            font.weight: Font.DemiBold
            horizontalAlignment: board.condensed ? Text.AlignLeft : Text.AlignHCenter
            text: timeSource.formatted(ValoraConfig.barClock24Hour)
        }
        Label {
            width: board.condensed ? parent.width * 0.5 : parent.width
            x: board.condensed ? width : 0
            y: board.condensed ? 0 : clock.dialWidth * 0.29 + 65
            height: board.condensed ? 40 : 22
            horizontalAlignment: board.condensed ? Text.AlignRight : Text.AlignHCenter
            text: board.locale.toString(board.now, board.stacked ? "ddd, d MMM" : "dddd, d MMMM")
            color: ValoraTheme.accent
        }
        Repeater {
            model: board.condensed ? 0 : 2
            Label {
                required property int index
                x: (clock.width - clock.dialWidth) / 2 + (index === 0 ? -12 : clock.dialWidth - 44)
                y: clock.dialWidth / 2 + 30
                width: 56
                text: index === 0 ? (board.solar ? board.dawn : "00:00") : (board.solar ? board.dusk : "24:00")
                color: ValoraTheme.textMuted
                font.pixelSize: ValoraTheme.typeClock
            }
        }
    }

    Item {
        id: outlook
        x: clock.x
        y: board.condensed ? board.bodyEnd + 10 : board.bodyEnd - height
        width: clock.width
        height: 66
        visible: board.showHours || !board.ready
        ValoraActionButton {
            visible: !board.ready
            anchors.centerIn: parent
            width: Math.min(parent.width, Math.max(168, implicitWidth))
            icon: "partly_cloudy_day"
            label: !ValoraWeather.city ? qsTr("Choose a city")
                : ValoraWeather.loading ? ValoraWeather.city : qsTr("Check the city name and connection")
            wrapLabel: true
            height: ValoraWeather.city ? 46 : 38
            onTriggered: board.settingsRequested()
            onActiveFocusChanged: board.reveal(this)
        }
        Row {
            spacing: 4
            Repeater {
                model: board.hourSlots
                Rectangle {
                    id: slot
                    required property int index
                    readonly property int at: board.startHour + index * 3
                    readonly property bool current: at === board.hour
                    readonly property color ink: current ? ValoraTheme.accentInk : ValoraTheme.text
                    width: (outlook.width + 4) / Math.max(1, board.hourSlots) - 4
                    height: outlook.height
                    radius: ValoraTheme.radiusSmall
                    color: current ? ValoraTheme.accent : ValoraTheme.surfaceRaised
                    Label {
                        y: 6; width: parent.width; color: slot.ink
                        font.pixelSize: ValoraTheme.typeLabel
                        text: board.hours?.time?.[slot.at]?.slice(-5) ?? ""
                    }
                    ValoraIcon {
                        anchors.centerIn: parent
                        color: slot.ink; iconSize: 18
                        text: ValoraWeather.symbol(board.hours?.weather_code?.[slot.at])
                    }
                    Label {
                        y: 47; width: parent.width; color: slot.ink
                        font.pixelSize: ValoraTheme.typeLabel
                        text: ValoraWeather.formatTemperature(board.hours?.temperature_2m?.[slot.at])
                    }
                }
            }
        }
    }

    Item {
        id: weather
        visible: board.ready
        width: board.monthWidth
        height: board.columnHeight
        x: board.width - board.inset - width
        y: board.stacked ? calendar.y + calendar.height + board.gutter : board.bodyTop
        Rectangle {
            visible: !board.condensed
            x: -board.gutter / 2
            y: 6
            width: 1
            height: parent.height - 12
            color: ValoraTheme.border
        }
        ValoraActionButton {
            width: parent.width
            label: ValoraWeather.city || qsTr("Weather")
            icon: "location_on"
            onTriggered: board.settingsRequested()
            onActiveFocusChanged: board.reveal(this)
        }
        Label {
            y: 39; width: parent.width; height: 56
            font.pixelSize: 36
            font.weight: Font.DemiBold
            text: board.selected ? ValoraWeather.formatTemperature(board.daily?.temperature_2m_max?.[board.day])
                : ValoraWeather.temperature
        }
        ValoraSelectionHighlight {
            delegates: dayCells
            currentIndex: board.selected
        }
        Row {
            y: 100
            spacing: 5
            Repeater {
                id: dayCells
                model: board.ready ? board.dayCount : 0
                Item {
                    id: dayButton
                    required property int index
                    readonly property int at: board.first + index
                    readonly property date dayValue: new Date((board.daily?.time?.[at] ?? board.cityTime.toISOString().slice(0, 10)) + "T12:00:00")
                    width: (weather.width + 5) / Math.max(1, board.dayCount) - 5
                    height: 76
                    activeFocusOnTab: activeFocus || index === board.selected
                    Accessible.role: Accessible.PageTab
                    Accessible.name: board.locale.toString(dayValue, "dddd, d MMMM") + ", " + degrees.text
                    Accessible.selected: index === board.selected
                    Accessible.onPressAction: board.selectDay(index)
                    onActiveFocusChanged: board.reveal(this)
                    Keys.onLeftPressed: board.selectDay(index - 1)
                    Keys.onRightPressed: board.selectDay(index + 1)
                    Keys.onSpacePressed: board.selectDay(index)
                    Keys.onReturnPressed: board.selectDay(index)
                    Keys.onEnterPressed: board.selectDay(index)
                    Rectangle {
                        anchors.fill: parent
                        radius: ValoraTheme.radiusSmall
                        color: target.containsMouse ? ValoraTheme.accentSoft : "transparent"
                        border.color: dayButton.activeFocus ? ValoraTheme.accent : "transparent"
                        border.width: 2
                    }
                    Label { width: parent.width; y: 7; text: board.locale.toString(dayButton.dayValue, "ddd") }
                    ValoraIcon {
                        anchors.centerIn: parent
                        text: ValoraWeather.symbol(board.daily?.weather_code?.[dayButton.at])
                        color: ValoraTheme.accent
                        iconSize: 20
                    }
                    Label {
                        id: degrees
                        width: parent.width; y: 54
                        font.pixelSize: ValoraTheme.typeLabel
                        text: ValoraWeather.formatTemperature(board.daily?.temperature_2m_max?.[dayButton.at])
                    }
                    MouseArea {
                        id: target
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        hoverEnabled: true
                        onClicked: board.selectDay(dayButton.index)
                    }
                }
            }
        }
        Grid {
            y: 190
            columns: 2
            spacing: 6
            Repeater {
                model: board.ready ? [
                    [qsTr("Wind"), board.metric(board.daily?.wind_speed_10m_max?.[board.day], " " + qsTr("km/h"))],
                    [qsTr("Humidity"), board.metric(board.hours?.relative_humidity_2m?.[board.hour], "%")],
                    [qsTr("Rain chance"), board.metric(board.daily?.precipitation_probability_max?.[board.day], "%")],
                    [qsTr("Feels like"), ValoraWeather.formatTemperature(board.hours?.apparent_temperature?.[board.hour])]
                ] : []
                Rectangle {
                    required property var modelData
                    width: (weather.width - 6) / 2
                    height: 55
                    radius: ValoraTheme.radiusSmall
                    color: ValoraTheme.surfaceRaised
                    Label {
                        y: 8; width: parent.width
                        font.weight: Font.DemiBold
                        text: parent.modelData[1]
                    }
                    Label {
                        y: 30; width: parent.width
                        font.pixelSize: ValoraTheme.typeLabel
                        color: ValoraTheme.textMuted
                        text: parent.modelData[0]
                    }
                }
            }
        }
    }
}
