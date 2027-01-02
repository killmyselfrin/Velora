pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.modules.valora.services

ValoraSurface {
    id: root
    objectName: "audio-engine-studio"
    property var backend: ValoraAudioEffects
    property int profileIndex: 0
    property var gains: [0, 0, 0, 0, 0]
    property real balance: 0
    property bool compression: false
    property string selectedSerial: ""
    readonly property var presets: [
        {label: qsTr("Flat"), values: [0, 0, 0, 0, 0]},
        {label: qsTr("Bass"), values: [4, 2, 0, -1, 0]},
        {label: qsTr("Voice"), values: [-3, -1, 1, 3, 0]},
        {label: qsTr("Headphones"), values: [2, 0, -1, 1, 2]}
    ]
    readonly property bool editable: backend.available && !backend.running && !backend.busy
    readonly property var selectedDevice: backend.targets.find(device => device.serial === selectedSerial)
    implicitHeight: body.implicitHeight + 24
    raised: false
    showSheen: false
    idleColor: ValoraTheme.surfaceDeep
    surfaceRadius: ValoraTheme.radiusLarge

    function selectProfile(index: int): void {
        if (index < 0 || index >= presets.length)
            return
        profileIndex = index
        gains = presets[index].values.slice()
    }

    function setBand(index: int, gain: real): void {
        const updated = gains.slice()
        updated[index] = gain
        gains = updated
        profileIndex = -1
    }

    function statusText(): string {
        if (backend.busy) return qsTr("Checking audio engine…")
        switch (backend.error) {
        case "tools": return qsTr("PipeWire or systemd user tools are unavailable.")
        case "pipewire": return qsTr("Cannot connect to PipeWire.")
        case "systemd": return qsTr("Cannot connect to the systemd user manager.")
        case "target": return qsTr("Audio device disconnected. Refresh the list.")
        case "collision": return qsTr("Another audio client owns the Valora node name or unit.")
        case "compressor": return qsTr("The optional stereo compressor is unavailable.")
        case "default": return qsTr("Audio engine stopped because the default device changed automatically.")
        case "link": return qsTr("Could not link the audio engine to the selected device.")
        case "": break
        default: return qsTr("Audio engine action failed. Refresh to retry.")
        }
        if (backend.running) return backend.linked
            ? qsTr("Ready. Select Valora Audio in the output list to listen.")
            : qsTr("Audio engine output link is not verified. Bypass and reconnect.")
        return backend.available ? qsTr("Bypassed · choose a physical output and enable the engine.")
            : qsTr("No supported physical output detected.")
    }

    Component.onCompleted: backend.refresh()
    Connections {
        target: ValoraAudio
        function onOutputDevicesChanged(): void {
            if (root.visible && !root.backend.busy)
                root.backend.refresh()
        }
    }

    ColumnLayout {
        id: body
        width: Math.max(0, parent.width - 24)
        anchors.centerIn: parent
        spacing: 9

        RowLayout {
            Layout.fillWidth: true
            ValoraIcon { text: "equalizer"; iconSize: 24; color: ValoraTheme.accent }
            Text {
                Layout.fillWidth: true
                text: qsTr("Valora Audio · Preview")
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeTitle
                font.weight: Font.DemiBold
                color: ValoraTheme.text
                wrapMode: Text.Wrap
            }
            ValoraIconButton {
                icon: "refresh"
                Accessible.name: qsTr("Refresh")
                enabled: !root.backend.busy
                onClicked: root.backend.refresh()
            }
        }
        Text {
            objectName: "audio-engine-status"
            Layout.fillWidth: true
            text: root.statusText()
            color: root.backend.error.length > 0 ? ValoraTheme.text : ValoraTheme.textMuted
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: ValoraTheme.typeBody
            wrapMode: Text.Wrap
        }
        Text {
            Layout.fillWidth: true
            text: qsTr("Only sound sent to Valora Audio is processed. Existing outputs, microphones and other processors stay unchanged.")
            color: ValoraTheme.textMuted
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: ValoraTheme.typeClock
            wrapMode: Text.Wrap
        }

        ValoraSettingsChoice {
            objectName: "audio-engine-target"
            visible: !root.backend.running
            Layout.fillWidth: true
            enabled: root.editable
            Accessible.name: qsTr("Physical audio output")
            model: root.backend.targets
            displayText: currentIndex < 0 ? qsTr("Choose an output") : root.backend.targets[currentIndex]?.label ?? ""
            currentIndex: root.backend.targets.findIndex(device => device.serial === root.selectedSerial)
            onActivated: index => root.selectedSerial = root.backend.targets[index].serial
        }
        ValoraSettingsChoice {
            objectName: "audio-engine-preset"
            visible: !root.backend.running
            Layout.fillWidth: true
            enabled: root.editable
            Accessible.name: qsTr("Equalizer preset")
            model: root.presets
            displayText: currentIndex < 0 ? qsTr("Custom") : root.presets[currentIndex]?.label ?? ""
            currentIndex: root.profileIndex
            onActivated: index => root.selectProfile(index)
        }

        GridLayout {
            visible: !root.backend.running
            Layout.fillWidth: true
            columns: 2
            rowSpacing: 4
            columnSpacing: 8

            Repeater {
                model: [80, 250, 1000, 3000, 8000]
                delegate: RowLayout {
                    required property int index
                    required property int modelData
                    Layout.columnSpan: 2
                    Layout.fillWidth: true
                    Text {
                        Layout.preferredWidth: 48
                        text: (modelData >= 1000 ? modelData / 1000 + " kHz" : modelData + " Hz")
                        color: ValoraTheme.textMuted
                        font.family: ValoraTheme.interfaceFont
                        font.pixelSize: ValoraTheme.typeClock
                    }
                    ValoraSlider {
                        objectName: "audio-engine-band-" + index
                        Layout.fillWidth: true
                        enabled: root.editable
                        Accessible.name: modelData + " Hz"
                        from: -6; to: 6; stepSize: 1
                        wheelEnabled: false
                        value: root.gains[index]
                        onMoved: next => root.setBand(index, next)
                    }
                    Text {
                        Layout.preferredWidth: 46
                        horizontalAlignment: Text.AlignRight
                        text: (root.gains[index] > 0 ? "+" : "") + root.gains[index] + " dB"
                        color: ValoraTheme.text
                        font.family: ValoraTheme.interfaceFont
                        font.pixelSize: ValoraTheme.typeClock
                    }
                }
            }
        }
        RowLayout {
            visible: !root.backend.running
            Layout.fillWidth: true
            Text {
                text: qsTr("Balance")
                color: ValoraTheme.text
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeClock
            }
            ValoraSlider {
                objectName: "audio-engine-balance"
                Layout.fillWidth: true
                enabled: root.editable
                Accessible.name: qsTr("Balance")
                from: -1; to: 1; stepSize: 0.1
                value: root.balance
                wheelEnabled: false
                onMoved: v => root.balance = v
            }
        }
        ValoraActionButton {
            objectName: "audio-engine-compressor"
            visible: !root.backend.running
            Layout.fillWidth: true
            icon: root.compression ? "check_circle" : "tune"
            label: qsTr("Stereo compressor")
            selected: root.compression && root.backend.compressor
            enabled: root.editable && root.backend.compressor
            onTriggered: root.compression = !root.compression
        }
        Text {
            Layout.fillWidth: true
            visible: !root.backend.compressor && !root.backend.running
            text: qsTr("Stereo compression requires the optional SWH SC4 LADSPA plugin.")
            color: ValoraTheme.textMuted
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: ValoraTheme.typeClock
            wrapMode: Text.Wrap
        }
        ValoraActionButton {
            objectName: "audio-engine-toggle"
            Layout.fillWidth: true
            icon: root.backend.running ? "stop" : "play_arrow"
            label: root.backend.running ? qsTr("Bypass audio engine") : qsTr("Enable audio engine")
            enabled: !root.backend.busy && (root.backend.running || (!!root.selectedDevice && root.backend.available))
            onTriggered: {
                if (root.backend.running)
                    root.backend.bypass()
                else
                    root.backend.start(root.selectedSerial, root.gains, root.balance, root.compression && root.backend.compressor)
            }
        }
    }
}
