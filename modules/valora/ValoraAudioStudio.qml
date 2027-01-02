pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.modules.valora.services
import qs.modules.valora.config
import "config/AudioProfile.js" as Profile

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
    readonly property bool profileEditable: !backend.running && !backend.busy
    readonly property bool editable: backend.available && profileEditable
    readonly property var savedProfile: Profile.sanitize(ValoraConfig.audioCustomProfile)
    readonly property var responsePoints: Profile.responseCurve(gains)
    readonly property real responseLimit: Math.max(6, Math.ceil(Math.max(...responsePoints.map(Math.abs)) / 3) * 3)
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

    function saveProfile(): void {
        if (!profileEditable || !ValoraConfig.ready) return
        ValoraConfig.audioCustomProfile = Profile.sanitize({gains: gains, balance: balance, compressor: compression})
    }

    function loadProfile(): void {
        if (!profileEditable || !savedProfile || !ValoraConfig.ready) return
        gains = savedProfile.gains.slice()
        balance = savedProfile.balance
        compression = savedProfile.compressor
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
            enabled: root.profileEditable
            Accessible.name: qsTr("Equalizer preset")
            model: root.presets
            displayText: currentIndex < 0 ? qsTr("Custom") : root.presets[currentIndex]?.label ?? ""
            currentIndex: root.profileIndex
            onActivated: index => root.selectProfile(index)
        }

        Text {
            visible: !root.backend.running
            Layout.fillWidth: true
            text: qsTr("EQ frequency response · 48 kHz reference")
            color: ValoraTheme.text
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: ValoraTheme.typeClock
            wrapMode: Text.Wrap
        }
        Rectangle {
            id: chart
            objectName: "audio-engine-response"
            visible: !root.backend.running
            Layout.fillWidth: true
            Layout.preferredHeight: 92
            radius: ValoraTheme.radiusSmall
            color: ValoraTheme.surface
            border.color: ValoraTheme.borderFaint
            border.width: 1

            Canvas {
                id: curve
                anchors.fill: parent
                anchors.margins: 6
                property color stroke: ValoraTheme.accent
                property color grid: ValoraTheme.borderStrong
                onStrokeChanged: requestPaint()
                onGridChanged: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                Connections {
                    target: root
                    function onResponsePointsChanged(): void { curve.requestPaint() }
                }
                onPaint: {
                    if (width <= 0 || height <= 0) return
                    const ctx = getContext("2d")
                    ctx.reset()
                    ctx.clearRect(0, 0, width, height)
                    ctx.lineWidth = 1
                    ctx.strokeStyle = grid
                    ctx.beginPath()
                    ctx.moveTo(0, height / 2)
                    ctx.lineTo(width, height / 2)
                    ctx.stroke()
                    ctx.strokeStyle = stroke
                    ctx.lineWidth = 2
                    ctx.beginPath()
                    const points = root.responsePoints
                    for (let i = 0; i < points.length; ++i) {
                        const x = width * i / (points.length - 1)
                        const y = height / 2 - points[i] / root.responseLimit * (height / 2 - 2)
                        if (i === 0) ctx.moveTo(x, y)
                        else ctx.lineTo(x, y)
                    }
                    ctx.stroke()
                }
            }
        }
        RowLayout {
            visible: !root.backend.running
            Layout.fillWidth: true
            Text { text: "20 Hz"; color: ValoraTheme.textMuted; font.pixelSize: ValoraTheme.typeClock }
            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: "±" + root.responseLimit + " dB"
                color: ValoraTheme.textMuted
                font.pixelSize: ValoraTheme.typeClock
            }
            Text { text: "20 kHz"; color: ValoraTheme.textMuted; font.pixelSize: ValoraTheme.typeClock }
        }
        Text {
            visible: !root.backend.running
            Layout.fillWidth: true
            text: qsTr("EQ only, before headroom, balance and compression. Not live audio.")
            color: ValoraTheme.textMuted
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: ValoraTheme.typeClock
            wrapMode: Text.Wrap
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
                        enabled: root.profileEditable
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
                enabled: root.profileEditable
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
            enabled: root.profileEditable && (root.backend.compressor || root.compression)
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
        GridLayout {
            visible: !root.backend.running
            Layout.fillWidth: true
            columns: width < 360 ? 1 : 2
            columnSpacing: 6
            rowSpacing: 6
            ValoraActionButton {
                objectName: "audio-engine-save"
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                icon: "save"
                label: root.savedProfile ? qsTr("Replace saved EQ") : qsTr("Save custom EQ")
                enabled: root.profileEditable && ValoraConfig.ready
                onTriggered: root.saveProfile()
            }
            ValoraActionButton {
                objectName: "audio-engine-load"
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                icon: "headphones"
                label: qsTr("Load saved EQ")
                enabled: root.profileEditable && !!root.savedProfile && ValoraConfig.ready
                onTriggered: root.loadProfile()
            }
        }
        ValoraActionButton {
            objectName: "audio-engine-toggle"
            Layout.fillWidth: true
            icon: root.backend.running ? "stop" : "play_arrow"
            label: root.backend.running ? qsTr("Bypass audio engine") : qsTr("Enable audio engine")
            enabled: !root.backend.busy && (root.backend.running || (!!root.selectedDevice && root.backend.available && (!root.compression || root.backend.compressor)))
            onTriggered: {
                if (root.backend.running)
                    root.backend.bypass()
                else
                    root.backend.start(root.selectedSerial, root.gains, root.balance, root.compression && root.backend.compressor)
            }
        }
    }
}
