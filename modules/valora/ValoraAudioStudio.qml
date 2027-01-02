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
    readonly property int inset: Math.max(9, ValoraTheme.spacing + 4)
    implicitHeight: body.implicitHeight + 2 * inset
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

    // A status probe can temporarily disable every child. Keep the
    // search destination on this card, without jumping to another device.
    function focusEditor(): void {
        if (refreshButton.enabled) refreshButton.forceActiveFocus(Qt.ShortcutFocusReason)
        else root.forceActiveFocus(Qt.ShortcutFocusReason)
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
        width: Math.max(0, parent.width - 2 * root.inset)
        anchors.centerIn: parent
        spacing: ValoraTheme.spacing

        RowLayout {
            Layout.fillWidth: true
            Rectangle {
                Layout.preferredWidth: 40
                Layout.preferredHeight: 40
                radius: ValoraTheme.radius
                color: ValoraTheme.accentSoft
                ValoraIcon { anchors.centerIn: parent; text: "equalizer"; iconSize: 23; color: ValoraTheme.accent }
            }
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
                id: refreshButton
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

        GridLayout {
            visible: !root.backend.running
            Layout.fillWidth: true
            columns: width < 410 ? 1 : 2
            columnSpacing: ValoraTheme.spacingSmall
            rowSpacing: ValoraTheme.spacingSmall
            ValoraSettingsChoice {
                objectName: "audio-engine-target"
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredWidth: 1
                enabled: root.editable
                Accessible.name: qsTr("Physical audio output")
                model: root.backend.targets
                displayText: currentIndex < 0 ? qsTr("Choose an output") : root.backend.targets[currentIndex]?.label ?? ""
                currentIndex: root.backend.targets.findIndex(device => device.serial === root.selectedSerial)
                onActivated: index => root.selectedSerial = root.backend.targets[index].serial
            }
            ValoraSettingsChoice {
                objectName: "audio-engine-preset"
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredWidth: 1
                enabled: root.profileEditable
                Accessible.name: qsTr("Equalizer preset")
                model: root.presets
                displayText: currentIndex < 0 ? qsTr("Custom") : root.presets[currentIndex]?.label ?? ""
                currentIndex: root.profileIndex
                onActivated: index => root.selectProfile(index)
            }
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
            Layout.preferredHeight: Math.max(106, Math.min(154, width * 0.25))
            radius: ValoraTheme.radius
            color: ValoraTheme.surface
            border.color: ValoraTheme.borderFaint
            border.width: 1

            Canvas {
                id: curve
                anchors.fill: parent
                anchors.margins: 6
                property color stroke: ValoraTheme.accent
                property color grid: ValoraTheme.border
                property color fill: Qt.alpha(ValoraTheme.accent, 0.15)
                onFillChanged: requestPaint()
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
                    // Logarithmic frequency scale: guides at the actual EQ bands.
                    ctx.beginPath()
                    for (const frequency of [80, 250, 1000, 3000, 8000]) {
                        const x = width * Math.log(frequency / 20) / Math.log(1000)
                        ctx.moveTo(x, 0)
                        ctx.lineTo(x, height)
                    }
                    for (const fraction of [0.25, 0.5, 0.75]) {
                        ctx.moveTo(0, height * fraction)
                        ctx.lineTo(width, height * fraction)
                    }
                    ctx.stroke()
                    const points = root.responsePoints
                    const trace = () => {
                        for (let i = 0; i < points.length; ++i) {
                            const x = width * i / (points.length - 1)
                            const y = height / 2 - points[i] / root.responseLimit * (height / 2 - 2)
                            if (i === 0) ctx.moveTo(x, y)
                            else ctx.lineTo(x, y)
                        }
                    }
                    ctx.beginPath()
                    trace()
                    ctx.lineTo(width, height / 2)
                    ctx.lineTo(0, height / 2)
                    ctx.closePath()
                    ctx.fillStyle = fill
                    ctx.fill()
                    ctx.strokeStyle = stroke
                    ctx.lineWidth = 2
                    ctx.beginPath()
                    trace()
                    ctx.stroke()
                }
            }
        }
        RowLayout {
            visible: !root.backend.running
            Layout.fillWidth: true
            Text { text: "20 Hz"; color: ValoraTheme.textMuted; font.family: ValoraTheme.interfaceFont; font.pixelSize: ValoraTheme.typeClock }
            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: "±" + root.responseLimit + " dB"
                font.family: ValoraTheme.interfaceFont
                color: ValoraTheme.textMuted
                font.pixelSize: ValoraTheme.typeClock
            }
            Text { text: "20 kHz"; color: ValoraTheme.textMuted; font.family: ValoraTheme.interfaceFont; font.pixelSize: ValoraTheme.typeClock }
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
        ValoraSurface {
            visible: !root.backend.running
            Layout.fillWidth: true
            implicitHeight: bands.implicitHeight + 2 * ValoraTheme.spacing
            surfaceRadius: ValoraTheme.radius
            idleColor: ValoraTheme.surface
            idleBorderColor: ValoraTheme.borderFaint
            showSheen: false
            showInnerRim: false
            GridLayout {
                id: bands
                anchors.centerIn: parent
                width: Math.max(0, parent.width - 2 * ValoraTheme.spacing)
                columns: width >= 580 ? 2 : 1
                uniformCellWidths: true
                rowSpacing: ValoraTheme.spacingSmall
                columnSpacing: ValoraTheme.spacingLarge

                Repeater {
                    model: [80, 250, 1000, 3000, 8000]
                    delegate: RowLayout {
                        required property int index
                        required property int modelData
                        Layout.minimumWidth: 0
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
                RowLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Text {
                        Layout.preferredWidth: Math.max(48, implicitWidth)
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
                    Text {
                        objectName: "audio-engine-balance-value"
                        readonly property int amount: Math.round(root.balance * 100)
                        Layout.preferredWidth: 46
                        horizontalAlignment: Text.AlignRight
                        text: amount === 0 ? qsTr("Center") : amount < 0 ? "← " + -amount + "%" : amount + "% →"
                        color: ValoraTheme.text
                        font.family: ValoraTheme.interfaceFont
                        font.pixelSize: ValoraTheme.typeClock
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: 9
                    }
                }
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
            emphasized: !root.backend.running && enabled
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
