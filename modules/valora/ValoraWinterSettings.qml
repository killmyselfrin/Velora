pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.modules.valora.config
import qs.modules.valora.services

ColumnLayout {
    id: root
    spacing: 8

    property string target: ""

    function controlTarget(key: string): Item {
        if (key === painter.entry.key) return painter
        const index = root.options.findIndex(item => item.key === key)
        return index >= 0 ? choices.itemAt(index) : null
    }

    readonly property bool hasPainter: ValoraTools.has("QtCanvas2D")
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
        implicitHeight: 73 + previewActions.implicitHeight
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
                id: brush
                anchors.fill: parent
                anchors.leftMargin: parent.radius
                anchors.rightMargin: parent.radius
            }
        }

        RowLayout {
            id: previewActions
            anchors { bottom: parent.bottom; bottomMargin: 7; left: parent.left; leftMargin: 15;
                right: parent.right; rightMargin: 10 }
            Text {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: root.blocked ? qsTr("Preview unavailable during games or capture.")
                    : qsTr("The preview keeps your midnight greeting available.")
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: 12
                wrapMode: Text.Wrap
                color: ValoraTheme.textMuted
            }
            ValoraActionButton {
                objectName: "previewGreeting"
                label: qsTr("Preview greeting")
                icon: "play_arrow"
                dense: true
                enabled: !root.blocked
                onTriggered: ValoraSeasonalEvents.previewCelebration()
            }
        }
    }

    Repeater {
        id: choices
        model: root.options
        delegate: ValoraSettingsControlRow {
            required property var modelData
            required property int index
            Layout.fillWidth: true
            objectName: modelData.key
            entry: modelData
            highlighted: root.target === modelData.key
            standalone: true
            enabled: index === 0 || ValoraConfig.barWinter
            opacity: enabled ? 1 : 0.62
            lastRow: true
        }
    }

    ValoraSettingsControlRow {
        id: painter
        highlighted: root.target === entry.key
        Layout.fillWidth: true
        standalone: true
        lastRow: true
        enabled: root.hasPainter || ValoraConfig.barCanvasPainter
        opacity: 1
        entry: ({
            key: "barCanvasPainter", type: "toggle", icon: "speed", label: qsTr("Accelerated snow"),
            detail: !root.hasPainter ? qsTr("Optional on Qt 6.12+. Install with valora deps --effects.")
                : brush.accelerated ? qsTr("Using the experimental Canvas2D renderer.")
                : ValoraConfig.barCanvasPainter ? qsTr("Standard Canvas is active for this display or motion mode.")
                : qsTr("Try Qt Canvas Painter for snowfall and lights. Standard Canvas remains available.")
        })
    }
}
