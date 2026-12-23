pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root

    required property int resultCount
    required property int selectedIndex
    property string mode: "app"
    readonly property string submitLabel: mode === "command" ? qsTr("Run")
        : mode === "calculator" || mode === "clipboard" ? qsTr("Copy")
        : mode === "action" ? qsTr("Select") : qsTr("Open")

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

        Item { Layout.fillWidth: true }

        RowLayout {
            id: hints
            visible: implicitWidth + 80 < root.width
            spacing: ValoraTheme.spacing + 1
            KeyHint { visible: root.resultCount > 1; keyText: "↑↓"; label: qsTr("Navigate") }
            KeyHint { visible: root.resultCount > 0; keyText: "Enter"; label: root.submitLabel }
            KeyHint { keyText: "Esc"; label: qsTr("Close") }
        }
        Text {
            visible: !hints.visible
            Layout.maximumWidth: Math.max(0, root.width - 80)
            text: root.resultCount <= 0 ? qsTr("Esc Close")
                : root.mode === "app" ? qsTr("↑↓ Navigate   Enter Open   Esc Close")
                : "Enter " + root.submitLabel + "   " + qsTr("Esc Close")
            elide: Text.ElideRight
            color: ValoraTheme.textMuted
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: ValoraTheme.typeLabel
        }
    }

    component KeyHint: RowLayout {
        id: hint
        required property string keyText
        required property string label
        spacing: ValoraTheme.spacingTiny
        Rectangle {
            implicitWidth: keyCap.implicitWidth + ValoraTheme.spacing
            implicitHeight: 20
            radius: ValoraTheme.spacingTiny
            color: ValoraTheme.surface
            border.color: ValoraTheme.border
            Text {
                id: keyCap
                anchors.centerIn: parent
                text: hint.keyText
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeCaption
                font.weight: Font.DemiBold
                color: ValoraTheme.textMuted
            }
        }
        Text {
            text: hint.label
            color: ValoraTheme.textMuted
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: ValoraTheme.typeLabel
        }
    }
}
