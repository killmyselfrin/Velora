pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root

    required property int resultCount
    required property int selectedIndex

    spacing: ValoraTheme.spacingSmall

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: ValoraTheme.borderFaint
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: 22
        Layout.leftMargin: ValoraTheme.spacingTiny
        Layout.rightMargin: ValoraTheme.spacingTiny

        Text {
            visible: root.resultCount > 0 && root.selectedIndex >= 0
            text: (root.selectedIndex + 1) + " / " + root.resultCount
            color: ValoraTheme.textMuted
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: ValoraTheme.typeLabel
            font.weight: Font.DemiBold
        }

        Text {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            horizontalAlignment: Text.AlignRight
            text: root.resultCount > 0 ? qsTr("↑↓ Navigate   Enter Open   Esc Close") : qsTr("Esc Close")
            elide: Text.ElideRight
            color: ValoraTheme.textMuted
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: ValoraTheme.typeLabel
        }
    }
}
