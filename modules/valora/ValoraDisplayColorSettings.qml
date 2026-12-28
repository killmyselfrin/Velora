pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import qs.modules.valora.config
import qs.modules.valora.services
import "services/Brightness.js" as Brightness

Flickable {
    id: root

    property string target: ""
    readonly property bool available: ValoraDisplay.nightLightAvailable
    readonly property bool enabledProfile: ValoraConfig.nightLightEnabled || ValoraDisplay.temperatureActive
    contentWidth: width
    contentHeight: page.implicitHeight + 28
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    Controls.ScrollBar.vertical: Controls.ScrollBar { policy: Controls.ScrollBar.AsNeeded }

    function goTo(key: string): void {
        const index = ValoraSettingsPageRegistry.nightRows.findIndex(entry => entry.key === key)
        const item = index >= 0 ? options.itemAt(index)
            : key === "nightLightEnabled" ? night : heading
        if (!item) return
        root.target = key
        root.contentY = Math.max(0, Math.min(root.contentHeight - root.height,
            item.mapToItem(page, 0, 0).y - 6))
        if (item === heading) detect.forceActiveFocus()
        else if (item === night) nightButton.forceActiveFocus()
        else item.forceActiveFocus()
    }

    Component.onCompleted: ValoraDisplay.fetchTemperatureState()

    ColumnLayout {
        id: page
        width: ValoraTheme.settingsWidth(root.width)
        x: (root.width - width) / 2
        y: 10
        spacing: ValoraTheme.spacing

        RowLayout {
            id: heading
            Layout.fillWidth: true
            Text {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: qsTr("Display brightness")
                color: ValoraTheme.text
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeBody + 1
                font.weight: Font.DemiBold
                wrapMode: Text.Wrap
            }
            ValoraSettingsAction {
                id: detect
                dense: true
                enabled: !ValoraTools.checking
                label: qsTr("Refresh")
                icon: "refresh"
                onTriggered: ValoraTools.refresh()
            }
        }

        Repeater {
            model: ValoraDisplay.monitors
            delegate: ValoraSurface {
                id: monitor
                required property var modelData
                readonly property bool laptop: Brightness.internalPanel(modelData.name)
                readonly property string provider: laptop ? "brightnessctl" : "ddcutil"
                Layout.fillWidth: true
                implicitHeight: channel.implicitHeight + 24
                idleColor: ValoraTheme.surfaceDeep
                surfaceRadius: ValoraTheme.radiusLarge
                showSheen: false
                border.color: adjust.activeFocus ? ValoraTheme.accent : ValoraTheme.borderFaint
                ColumnLayout {
                    id: channel
                    width: parent.width - 30
                    anchors.centerIn: parent
                    spacing: 5
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        ValoraIcon {
                            text: monitor.laptop ? "laptop" : "monitor"
                            iconSize: 20
                            color: ValoraTheme.accent
                        }
                        Text {
                            Layout.fillWidth: true
                            text: monitor.modelData.name
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: ValoraTheme.text
                            font.family: ValoraTheme.interfaceFont
                            font.weight: Font.DemiBold
                            font.pixelSize: ValoraTheme.typeBody
                        }
                        Text {
                            visible: monitor.modelData.ready
                            text: Math.round(monitor.modelData.brightness * 100) + "%"
                            color: ValoraTheme.accent
                            font.family: ValoraTheme.interfaceFont
                            font.pixelSize: ValoraTheme.typeBody
                            font.weight: Font.DemiBold
                        }
                    }
                    ValoraSlider {
                        id: adjust
                        visible: monitor.modelData.ready
                        Layout.fillWidth: true
                        Layout.preferredHeight: 30
                        from: 0
                        to: 1
                        stepSize: 0.01
                        value: monitor.modelData.brightness
                        Accessible.name: qsTr("Display brightness") + " " + monitor.modelData.name
                        onMoved: value => monitor.modelData.setBrightness(value)
                    }
                    Text {
                        visible: !monitor.modelData.ready
                        Layout.fillWidth: true
                        text: ValoraTools.checking || !ValoraTools.ready ? qsTr("Checking tools…")
                            : !ValoraTools.has(monitor.provider) ? qsTr("Install %1 to adjust this display.").arg(monitor.provider)
                            : monitor.laptop ? qsTr("Check access to this display's brightness controls.")
                            : qsTr("Enable DDC/CI on this monitor and check I²C permissions.")
                        color: ValoraTheme.textMuted
                        wrapMode: Text.Wrap
                        font.family: ValoraTheme.interfaceFont
                        font.pixelSize: ValoraTheme.typeClock
                    }
                }
            }
        }

        ValoraSurface {
            id: night
            Layout.fillWidth: true
            implicitHeight: nightContent.implicitHeight + 20
            idleColor: ValoraTheme.surfaceDeep
            surfaceRadius: ValoraTheme.radiusLarge
            showSheen: false
            border.color: nightButton.activeFocus ? ValoraTheme.accent : ValoraTheme.borderFaint
            ColumnLayout {
                id: nightContent
                width: parent.width
                anchors.centerIn: parent
                spacing: 2
                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 15
                    Layout.rightMargin: 15
                    Layout.bottomMargin: 7
                    Layout.topMargin: 4
                    spacing: 12
                    ValoraIcon {
                        text: root.enabledProfile ? "bedtime" : "bedtime_off"
                        color: root.enabledProfile ? ValoraTheme.accent : ValoraTheme.textMuted
                        iconSize: 23
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        spacing: 4
                        Text {
                            Layout.fillWidth: true
                            text: qsTr("Night light")
                            color: ValoraTheme.text
                            font.family: ValoraTheme.interfaceFont
                            font.weight: Font.DemiBold
                            font.pixelSize: ValoraTheme.typeBody + 1
                        }
                        Text {
                            Layout.fillWidth: true
                            text: !root.available ? qsTr("Install hyprsunset to adjust screen warmth.")
                                : ValoraDisplay.temperatureBusy ? qsTr("Applying…")
                                : ValoraDisplay.temperatureError || (ValoraDisplay.temperatureActive
                                    ? qsTr("Current temperature · %1 K").arg(ValoraDisplay.activeKelvin)
                                    : qsTr("Applies to all monitors when enabled."))
                            wrapMode: Text.Wrap
                            font.family: ValoraTheme.interfaceFont
                            font.pixelSize: ValoraTheme.typeClock
                            color: ValoraDisplay.temperatureError ? ValoraTheme.error : ValoraTheme.textMuted
                        }
                    }
                    ValoraSwitch {
                        id: nightButton
                        objectName: "nightLightEnabled"
                        Accessible.name: qsTr("Night light")
                        checked: root.enabledProfile
                        enabled: (root.available || root.enabledProfile) && !ValoraDisplay.temperatureBusy
                        onToggled: value => {
                            if (value) ValoraDisplay.enableTemperature()
                            else ValoraDisplay.disableTemperature()
                        }
                    }
                }
                Repeater {
                    id: options
                    model: ValoraSettingsPageRegistry.nightRows
                    delegate: ValoraSettingsControlRow {
                        required property int index
                        required property var modelData
                        Layout.fillWidth: true
                        entry: modelData
                        lastRow: index === options.count - 1
                        highlighted: modelData.key === root.target
                    }
                }
            }
        }
    }
}
