pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.modules.valora.config
import qs.modules.valora.services

ColumnLayout {
    id: root
    spacing: 8

    readonly property bool blocked: ValoraSeasonalEvents.presentationBlocked
    readonly property var options: [
        { key: "barWinter", type: "toggle", icon: "ac_unit", label: qsTr("Winter theme"),
            detail: qsTr("Decorate the bar on all selected displays.") },
        { key: "barSnow", type: "toggle", icon: "weather_snowy", label: qsTr("Snowfall"),
            detail: qsTr("Sweep the snow away with your pointer.") },
        { key: "barLights", type: "toggle", icon: "lightbulb", label: qsTr("String lights"),
            detail: qsTr("Warm and cool lights along the edge.") },
        { key: "barNewYearIntro", type: "toggle", icon: "celebration", label: qsTr("Midnight greeting"),
            detail: qsTr("Once on 1 January, at midnight or before 06:00.") }
    ]

    // The sample works before enabling the theme and uses the real brush.
    ValoraSurface {
        Layout.fillWidth: true
        implicitHeight: 103
        idleColor: ValoraTheme.surfaceDeep
        border.color: ValoraTheme.borderFaint
        showSheen: false
        showInnerRim: false
        surfaceRadius: ValoraTheme.radiusLarge

        ValoraSurface {
            anchors { top: parent.top; left: parent.left; right: parent.right; margins: 10 }
            height: 48
            surfaceRadius: ValoraTheme.radius
            idleColor: ValoraTheme.backgroundElevated
            showSheen: false
            showInnerRim: false
            border.color: ValoraTheme.border
            Row {
                anchors { verticalCenter: parent.verticalCenter; left: parent.left; leftMargin: 15 }
                spacing: 8
                ValoraIcon { anchors.verticalCenter: parent.verticalCenter; text: "apps"; iconSize: 17; color: ValoraTheme.text }
                Repeater {
                    model: 4
                    Rectangle {
                        required property int index
                        anchors.verticalCenter: parent.verticalCenter
                        width: index === 1 ? 18 : 6
                        height: 6
                        radius: 3
                        color: index === 1 ? ValoraTheme.accent : ValoraTheme.textFaint
                    }
                }
            }
            Text {
                anchors.centerIn: parent
                text: "23:59"
                color: ValoraTheme.text
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: 16
                font.weight: Font.DemiBold
            }
            Row {
                anchors { verticalCenter: parent.verticalCenter; right: parent.right; rightMargin: 16 }
                spacing: 12
                Repeater {
                    model: ["wifi", "volume_up", "tune"]
                    ValoraIcon {
                        required property string modelData
                        text: modelData
                        iconSize: 16
                        color: ValoraTheme.text
                    }
                }
            }
            ValoraBarWinter {
                anchors.fill: parent
                anchors.leftMargin: parent.radius
                anchors.rightMargin: parent.radius
            }
        }

        RowLayout {
            anchors { bottom: parent.bottom; bottomMargin: 7; left: parent.left; leftMargin: 15;
                right: parent.right; rightMargin: 10 }
            Text {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: root.blocked ? qsTr("Preview unavailable during games or capture.")
                    : qsTr("The preview keeps your midnight greeting available.")
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: 12
                elide: Text.ElideRight
                color: ValoraTheme.textMuted
            }
            ValoraSurface {
                id: preview
                objectName: "previewGreeting"
                implicitWidth: playRow.implicitWidth + 22
                implicitHeight: 30
                enabled: !root.blocked
                interactive: true
                activeFocusOnTab: enabled
                active: true
                hovered: button.containsMouse || activeFocus
                pressed: button.pressed
                activeColor: hovered ? ValoraTheme.accentHover : ValoraTheme.accentSoft
                activeBorderColor: activeFocus ? ValoraTheme.accent : "transparent"
                opacity: enabled ? 1 : ValoraMotion.disabledOpacity
                showInnerRim: false
                showSheen: false
                Accessible.role: Accessible.Button
                Accessible.name: previewText.text
                Accessible.onPressAction: ValoraSeasonalEvents.previewCelebration()
                Keys.onReturnPressed: ValoraSeasonalEvents.previewCelebration()
                Keys.onEnterPressed: ValoraSeasonalEvents.previewCelebration()
                Keys.onSpacePressed: ValoraSeasonalEvents.previewCelebration()
                Row {
                    id: playRow
                    anchors.centerIn: parent
                    spacing: 4
                    ValoraIcon { anchors.verticalCenter: parent.verticalCenter; text: "play_arrow"; fill: 1; iconSize: 17; color: ValoraTheme.accent }
                    Text {
                        id: previewText
                        anchors.verticalCenter: parent.verticalCenter
                        text: qsTr("Preview greeting")
                        font.family: ValoraTheme.interfaceFont
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        color: ValoraTheme.accent
                    }
                }
                MouseArea {
                    id: button
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ValoraSeasonalEvents.previewCelebration()
                }
            }
        }
    }

    Repeater {
        model: root.options
        delegate: ValoraSettingsControlRow {
            required property var modelData
            required property int index
            Layout.fillWidth: true
            Layout.preferredHeight: 56
            objectName: modelData.key
            entry: modelData
            standalone: true
            enabled: index === 0 || ValoraConfig.barWinter
            opacity: enabled ? 1 : 0.62
            lastRow: true
        }
    }
}
