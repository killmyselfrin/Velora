pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects

FocusScope {
    id: scene
    required property int year
    required property url picture
    signal presented()
    signal closed()

    readonly property bool moving: ValoraMotion.transformMotionEnabled
    readonly property bool compact: width < 720 || height < 510
    property real moment: 0
    property bool announced: false
    readonly property real flight: smooth(0, 0.63)
    readonly property real greeting: smooth(0.52, 0.84)
    readonly property real settle: smooth(0.63, 1)
    focus: true
    Accessible.role: Accessible.Dialog
    Accessible.name: qsTr("Happy New Year!") + " " + year
    Accessible.onPressAction: dismiss()

    function smooth(from: real, to: real): real {
        const t = Math.min(1, Math.max(0, (moment - from) / (to - from)))
        return t * t * (3 - 2 * t)
    }
    function flightX(t: real): real {
        return 420 - 382 * (1 - t) + 32 * Math.sin(t * 2 * Math.PI)
    }
    function flightY(t: real): real {
        return 100 + 180 * (1 - t) - 74 * Math.sin(2.2 * Math.PI * t) * (1 - t)
    }
    function acknowledge(): void {
        if (announced || !visible) return
        announced = true
        scene.presented()
    }
    function dismiss(): void {
        if (leave.running) return
        scene.acknowledge()
        entry.stop()
        if (moving) leave.start()
        else scene.closed()
    }

    Component.onCompleted: {
        forceActiveFocus()
        if (moving) entry.start()
        else { moment = 1; Qt.callLater(scene.acknowledge) }
    }
    onMomentChanged: if (moving && moment >= 0.7) scene.acknowledge()
    onMovingChanged: {
        if (!moving) {
            entry.stop()
            moment = 1
            Qt.callLater(scene.acknowledge)
        }
    }
    NumberAnimation {
        id: entry
        target: scene
        property: "moment"
        from: 0
        to: 1
        duration: 2920
        easing.type: Easing.Linear
    }
    NumberAnimation {
        id: leave
        target: scene
        property: "opacity"
        to: 0
        duration: 195
        easing.type: Easing.OutCubic
        onFinished: scene.closed()
    }

    Rectangle {
        anchors.fill: parent
        color: ValoraTheme.background
        Image {
            anchors.fill: parent
            source: scene.picture
            sourceSize: Qt.size(1200, 720)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            opacity: ValoraTheme.dark ? 0.31 : 0.21
            layer.enabled: scene.moving
            layer.effect: MultiEffect { blurEnabled: true; blurMax: 32; blur: 0.6 }
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.alpha(ValoraTheme.background, 0.90) }
                GradientStop { position: 0.46; color: Qt.alpha(ValoraTheme.background, 0.39) }
                GradientStop { position: 1; color: Qt.alpha(ValoraTheme.background, 0.95) }
            }
        }
        // Sparse drifting lights settle with the title. No permanent frame loop.
        Repeater {
            model: scene.compact ? 35 : 72
            delegate: Rectangle {
                required property int index
                readonly property real phase: index * 2.399963
                width: 1 + (index % 4) * 0.72
                height: width
                radius: width / 2
                color: index % 4 === 1 ? ValoraTheme.winterGold : ValoraTheme.winterFrost
                x: scene.width * ((index * 0.618) % 1) + 12 * Math.sin(phase + scene.moment * 3)
                y: scene.height * ((index * 0.431) % 1) - (1 - scene.moment) * (30 + index % 6 * 15)
                opacity: (0.32 + 0.23 * Math.cos(phase + 7 * scene.moment)) * scene.smooth(0, 0.28)
            }
        }
    }

    Item {
        id: composition
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -12
        width: 840
        height: 520
        scale: Math.min(1.42, scene.width / 750, (scene.height - 44) / 520)

        // The last points meet above the year like the hands at midnight.
        Repeater {
            model: 61
            delegate: Item {
                id: ray
                required property int index
                readonly property bool major: index % 5 === 0
                readonly property real distance: Math.abs(30 - index) / 30
                readonly property real progress: scene.smooth((1 - distance) * 0.42, 0.30 + (1 - distance) * 0.42)
                x: 420; y: 352
                rotation: (index - 30) * 3.38
                opacity: progress * (0.88 - scene.settle * (major ? 0.18 : 0.53))
                Rectangle {
                    x: -width / 2
                    y: -290 + (1 - ray.progress) * 22
                    width: ray.major ? 2 : 1.4
                    height: ray.major ? 14 : 6
                    radius: 1
                    color: ray.major ? ValoraTheme.winterGold : ValoraTheme.winterFrost
                }
            }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 145
            Repeater {
                model: String(scene.year).split("")
                delegate: Text {
                    id: digit
                    required property int index
                    required property string modelData
                    readonly property real progress: scene.smooth(0.14 + index * 0.074, 0.56 + index * 0.074)
                    width: 108
                    height: 180
                    text: modelData
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: 155
                    font.weight: Font.Light
                    fontSizeMode: Text.Fit
                    color: index === 3 ? ValoraTheme.winterGold : ValoraTheme.text
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    opacity: progress
                    transform: Translate { y: (1 - digit.progress) * 38 }
                }
            }
        }

        Repeater {
            model: 27
            delegate: Rectangle {
                required property int index
                readonly property real t: Math.max(0, scene.flight - index * 0.012)
                x: scene.flightX(t) + Math.sin(index * 9.2) * index * 0.47
                y: scene.flightY(t) + Math.cos(index * 4.3) * index * 0.41
                width: 1 + (index % 3)
                height: width
                radius: width / 2
                color: index % 3 ? ValoraTheme.accent : ValoraTheme.winterGold
                opacity: scene.flight > 0.01 ? (1 - scene.settle) * (1 - index / 28) : 0
            }
        }
        ValoraDesktopVelaWidget {
            x: scene.flightX(scene.flight) - width / 2
            y: scene.flightY(scene.flight) - height / 2 + 13
            width: 107
            height: 92
            rotation: -20 * Math.sin(scene.flight * Math.PI * 2)
            scale: 0.52 + 0.48 * scene.flight
            opacity: scene.smooth(0, 0.12)
            flutter: entry.running
            airborne: scene.flight < 0.98
            enabled: false
        }

        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 570
            spacing: 15
            y: 343 + (1 - scene.greeting) * 15
            opacity: scene.greeting
            Text {
                width: parent.width
                text: qsTr("Happy New Year!")
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: 34
                font.weight: Font.DemiBold
                color: ValoraTheme.text
                horizontalAlignment: Text.AlignHCenter
            }
            Text {
                width: parent.width - 80
                anchors.horizontalCenter: parent.horizontalCenter
                text: qsTr("May you find more time for the people and things you love.")
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: 20
                lineHeight: 1.22
                color: ValoraTheme.textMuted
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                opacity: scene.settle
            }
        }
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Math.min(42, parent.height * 0.06)
        text: qsTr("Click or press any key to continue")
        font.family: ValoraTheme.interfaceFont
        font.pixelSize: scene.compact ? 12 : 14
        color: ValoraTheme.textMuted
        opacity: scene.settle
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onClicked: scene.dismiss()
    }
    Keys.onPressed: event => {
        event.accepted = true
        if (!event.isAutoRepeat) scene.dismiss()
    }
}
