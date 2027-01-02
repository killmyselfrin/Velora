pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.modules.valora.services

// The bar and Settings use the same PipeWire nodes and radio pickers. No
// separate discovery, credential storage, mixer state or per-page polling.
Loader {
    id: root

    property string sectionKey: ""
    property string outputName: ""
    property string highlightedControl: ""

    sourceComponent: sectionKey === "general" ? audio : sectionKey === "services" ? radios : null

    function controlTarget(key: string): Item {
        return item?.target(key) ?? root
    }

    Component {
        id: radios

        Column {
            spacing: ValoraTheme.spacing
            function target(key: string): Item {
                return key === "bluetooth" ? bluetooth : network
            }

            GridLayout {
                width: parent.width
                columns: width >= 620 ? 2 : 1
                columnSpacing: ValoraTheme.spacing
                rowSpacing: ValoraTheme.spacing

                ValoraSettingsSummary {
                    id: network
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1
                    highlighted: root.highlightedControl === "connections"
                    icon: ValoraNetwork.materialSymbol
                    artwork: Column {
                        width: 40
                        spacing: 5
                        ValoraIcon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            iconSize: 28
                            color: ValoraNetwork.ethernet || ValoraNetwork.wifiConnected
                                ? ValoraTheme.accent : ValoraTheme.textMuted
                            text: ValoraNetwork.materialSymbol
                        }
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            visible: ValoraNetwork.wifiConnected && !ValoraNetwork.ethernet
                            spacing: 3
                            Repeater {
                                model: 4
                                Rectangle {
                                    required property int index
                                    width: 5; height: 16
                                    radius: 2
                                    color: "transparent"
                                    Rectangle {
                                        anchors.bottom: parent.bottom
                                        width: parent.width
                                        height: 7 + index * 3
                                        radius: 2
                                        color: ValoraNetwork.networkStrength > index * 25
                                            ? ValoraTheme.accent : ValoraTheme.borderFaint
                                    }
                                }
                            }
                        }
                    }
                    title: qsTr("Wi-Fi & Ethernet")
                    detail: !ValoraTools.ready ? qsTr("Checking tools…")
                        : !ValoraNetwork.canManage ? ValoraNetwork.unavailableMessage
                        : ValoraNetwork.connecting ? qsTr("Connecting…")
                        : ValoraNetwork.ethernet || ValoraNetwork.wifiConnected
                            ? (ValoraNetwork.networkName || qsTr("Connected")) + (ValoraNetwork.wifiConnected && !ValoraNetwork.ethernet
                                ? "  ·  " + ValoraNetwork.networkStrength + "%" : "")
                        : ValoraNetwork.wifiEnabled ? qsTr("Not connected") : qsTr("Wi-Fi is off")
                    actions: ValoraActionButton {
                        label: ValoraNetwork.canManage ? qsTr("Networks") : qsTr("Refresh")
                        icon: ValoraNetwork.canManage ? "wifi_find" : "refresh"
                        enabled: !ValoraTools.checking
                        onTriggered: {
                            if (ValoraNetwork.canManage) ValoraState.showRadioPicker("wifi", root.outputName, 0)
                            else {
                                ValoraTools.refresh()
                                ValoraNetwork.refresh(true)
                            }
                        }
                    }
                }

                ValoraSettingsSummary {
                    id: bluetooth
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1
                    highlighted: root.highlightedControl === "bluetooth"
                    title: "Bluetooth"
                    artwork: Column {
                        width: 40
                        spacing: 5
                        ValoraIcon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: ValoraBluetooth.connected ? "bluetooth_connected" : "bluetooth"
                            iconSize: 30
                            color: ValoraBluetooth.enabled ? ValoraTheme.accent : ValoraTheme.textMuted
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            visible: ValoraBluetooth.enabled
                            text: String(ValoraBluetooth.connectedCount)
                            color: ValoraTheme.text
                            font.family: ValoraTheme.interfaceFont
                            font.pixelSize: ValoraTheme.typeTitle
                            font.weight: Font.DemiBold
                        }
                    }
                    detail: !ValoraBluetooth.available ? qsTr("No adapter. Check BlueZ and the Bluetooth service.")
                        : ValoraBluetooth.blocked ? qsTr("Bluetooth is blocked")
                        : !ValoraBluetooth.enabled ? qsTr("Off")
                        : ValoraBluetooth.connected ? ValoraBluetooth.firstConnectedName : qsTr("Not connected")
                    actions: ValoraActionButton {
                        icon: "devices"
                        label: qsTr("Devices")
                        enabled: ValoraBluetooth.available
                        onTriggered: ValoraState.showRadioPicker("bluetooth", root.outputName, 0)
                    }
                }
            }

            Text {
                width: parent.width
                topPadding: 5
                text: qsTr("External tools")
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeBody
                font.weight: Font.DemiBold
                color: ValoraTheme.text
            }
        }
    }

    Component {
        id: audio

        Column {
            spacing: ValoraTheme.spacing
            function target(key: string): Item {
                return key === "audioEngine" ? engine : key === "microphone" ? input : output
            }
            GridLayout {
                id: channels
                width: parent.width
                columns: width < 600 ? 1 : 2
                columnSpacing: ValoraTheme.spacing
                rowSpacing: ValoraTheme.spacing
                AudioChannel { id: output; microphone: false }
                AudioChannel { id: input; microphone: true }
            }
            ValoraAudioStudio { id: engine; width: parent.width }
        }
    }

    component AudioChannel: ValoraSurface {
        id: channel
        required property bool microphone
        readonly property var devices: microphone ? ValoraAudio.inputDevices : ValoraAudio.outputDevices
        readonly property bool ready: microphone ? ValoraAudio.microphoneReady : ValoraAudio.ready
        readonly property bool muted: microphone ? ValoraAudio.microphoneMuted : ValoraAudio.muted
        readonly property real volume: microphone ? ValoraAudio.microphoneVolume : ValoraAudio.volume
        readonly property string title: microphone ? qsTr("Audio input") : qsTr("Audio output")

        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 1
        implicitHeight: channelLayout.implicitHeight + 22
        surfaceRadius: ValoraTheme.radiusLarge
        raised: false
        showSheen: false
        idleColor: ValoraTheme.surfaceDeep
        idleBorderColor: root.highlightedControl === (microphone ? "microphone" : "systemAudio")
            ? ValoraTheme.accent : ValoraTheme.borderFaint

        ColumnLayout {
            id: channelLayout
            anchors.centerIn: parent
            width: parent.width - 26
            spacing: 9

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                ValoraIcon {
                    text: channel.microphone ? "mic" : "speaker"
                    iconSize: 18
                    color: ValoraTheme.accent
                }
                Text {
                    Layout.fillWidth: true
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: ValoraTheme.typeBody
                    font.weight: Font.DemiBold
                    color: ValoraTheme.text
                    text: channel.title
                    elide: Text.ElideRight
                }
                Text {
                    visible: channel.ready
                    text: Math.round(channel.volume * 100) + "%"
                    color: channel.muted ? ValoraTheme.textMuted : ValoraTheme.text
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: ValoraTheme.typeClock
                }
            }

            Text {
                Layout.fillWidth: true
                visible: channel.devices.length === 0
                text: channel.microphone ? qsTr("No input device") : qsTr("No output device")
                wrapMode: Text.Wrap
                color: ValoraTheme.textMuted
                font.pixelSize: ValoraTheme.typeClock
                font.family: ValoraTheme.interfaceFont
            }
            ValoraSettingsChoice {
                Layout.fillWidth: true
                visible: channel.devices.length > 0
                Accessible.name: channel.title
                model: channel.devices.map(device => ({ label: device.name }))
                currentIndex: channel.devices.findIndex(device => device.active)
                onActivated: index => {
                    const device = channel.devices[index]
                    if (channel.microphone) ValoraAudio.setDefaultSource(device)
                    else ValoraAudio.setDefaultSink(device)
                }
            }
            RowLayout {
                Layout.fillWidth: true
                visible: channel.ready
                spacing: 9
                ValoraIconButton {
                    icon: channel.microphone ? (channel.muted ? "mic_off" : "mic")
                        : (channel.muted ? "volume_off" : "volume_up")
                    emphasized: channel.muted
                    Accessible.name: channel.muted ? qsTr("Unmute") : qsTr("Mute")
                    onClicked: {
                        if (channel.microphone) ValoraAudio.toggleMicrophoneMute()
                        else ValoraAudio.toggleMute()
                    }
                }
                ValoraSlider {
                    Layout.fillWidth: true
                    Accessible.name: channel.title
                    value: channel.volume
                    fillColor: channel.muted ? ValoraTheme.textMuted : ValoraTheme.accent
                    wheelEnabled: false
                    onMoved: value => {
                        if (channel.microphone) ValoraAudio.setMicrophoneVolume(value)
                        else ValoraAudio.setVolume(value)
                    }
                }
            }
        }
    }
}
