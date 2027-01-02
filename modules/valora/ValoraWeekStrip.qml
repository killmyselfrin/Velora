pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.modules.valora.config

// Use calendar days, not 24-hour increments across daylight saving changes.
RowLayout {
    id: root

    required property date today
    property int todayIndex: 0
    readonly property var locale: Qt.locale(ValoraLocale.language)
    spacing: width < 255 ? 2 : 4

    Repeater {
        model: 7
        delegate: Rectangle {
            id: cell
            required property int index
            readonly property bool current: index === root.todayIndex
            readonly property date day: new Date(root.today.getFullYear(), root.today.getMonth(),
                root.today.getDate() + index - root.todayIndex, 12)
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.preferredHeight: 60
            radius: Math.min(width / 2, ValoraTheme.radiusSmall)
            color: current ? ValoraTheme.accent : ValoraTheme.surfaceRaised
            Accessible.role: Accessible.StaticText
            Accessible.name: root.locale.toString(day, "dddd, d MMMM")
            Column {
                anchors.centerIn: parent
                width: parent.width
                spacing: 5
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    font.family: ValoraTheme.interfaceFont
                    text: root.locale.dayName(cell.day.getDay(), width < 26 ? Locale.NarrowFormat : Locale.ShortFormat)
                    font.pixelSize: ValoraTheme.typeLabel
                    color: cell.current ? ValoraTheme.accentInk : ValoraTheme.textMuted
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    font.family: ValoraTheme.interfaceFont
                    text: cell.day.getDate()
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                    color: cell.current ? ValoraTheme.accentInk : ValoraTheme.text
                }
            }
        }
    }
}
