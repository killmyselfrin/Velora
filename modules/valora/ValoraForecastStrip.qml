pragma ComponentBehavior: Bound

import QtQuick

import qs.modules.valora.services

// The caller owns the clock. All three views read the same forecast and
// temperature preference, with no additional fetches or refresh timers.
Item {
    id: root

    required property int hour
    property bool futureOnly: false
    readonly property var hours: ValoraWeather.result.hourly
    readonly property int count: hours?.time?.length ?? 0
    readonly property bool valid: hour >= 0 && hour < count
    readonly property int before: valid ? Math.floor(hour / 3) : 0
    readonly property int after: valid ? Math.floor((count - 1 - hour) / 3) : 0
    readonly property int limit: futureOnly ? Math.min(4, Math.floor(width / 45))
        : width < 345 ? 5 : 7
    readonly property int hourSlots: valid ? Math.min(limit, futureOnly ? after : before + after + 1) : 0
    // At the end of the last day, move the start back in whole steps so
    // the selected hour still has a cell. On the lock, only show the future.
    readonly property int startHour: futureOnly ? hour + 3
        : hour - 3 * Math.min(before, Math.max(1, hourSlots - 1 - after))

    implicitHeight: hourSlots > 0 ? 66 : 0

    Row {
        anchors.fill: parent
        spacing: 4
        Repeater {
            model: root.hourSlots
            delegate: Rectangle {
                id: slot
                required property int index
                readonly property int at: root.startHour + index * 3
                readonly property bool current: at === root.hour
                readonly property color ink: current ? ValoraTheme.accentInk : ValoraTheme.text
                width: Math.max(0, (root.width + 4) / Math.max(1, root.hourSlots) - 4)
                height: root.height
                radius: ValoraTheme.radiusSmall
                color: current ? ValoraTheme.accent : ValoraTheme.surfaceRaised
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 6
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: ValoraTheme.typeLabel
                    color: slot.current ? slot.ink : ValoraTheme.textMuted
                    text: root.hours?.time?.[slot.at]?.slice(-5) ?? ""
                    textFormat: Text.PlainText
                }
                ValoraIcon {
                    anchors.centerIn: parent
                    color: slot.current ? slot.ink : ValoraTheme.accent
                    iconSize: 18
                    text: ValoraWeather.symbol(root.hours?.weather_code?.[slot.at])
                }
                Text {
                    y: 47
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: ValoraTheme.typeLabel
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: 9
                    color: slot.ink
                    text: ValoraWeather.formatTemperature(root.hours?.temperature_2m?.[slot.at])
                }
            }
        }
    }
}
