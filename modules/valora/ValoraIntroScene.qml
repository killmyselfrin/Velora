import QtQuick

// A self-contained, finite entry surface. The PanelWindow owns session/lock
// policy; this scene never reads credentials or controls the display manager.
FocusScope {
    id: root

    property bool shown: false
    property bool animate: true
    property bool enhancedMotion: false
    property url picture: ""
    readonly property bool wallpaperReady: backdrop.status === Image.Ready
    property real revealProgress: 1
    property bool leaving: false
    signal dismissed()

    function present(): void {
        if (!shown)
            return
        entrance.stop()
        exit.stop()
        leaving = false
        opacity = 1
        forceActiveFocus()
        revealProgress = animate ? 0 : 1
        if (animate)
            entrance.start()
    }

    function dismiss(): void {
        if (!shown || leaving)
            return
        leaving = true
        entrance.stop()
        if (animate)
            exit.start()
        else
            finishDismissal()
    }

    function finishDismissal(): void {
        opacity = 0
        dismissed()
    }

    Component.onCompleted: if (shown) present()

    onShownChanged: {
        if (shown) {
            present()
        } else {
            // Locking or losing the output must not acknowledge the intro.
            entrance.stop()
            exit.stop()
            leaving = false
            revealProgress = 1
            opacity = 1
        }
    }
    onAnimateChanged: {
        if (!animate && shown) {
            entrance.stop()
            revealProgress = 1
            if (leaving) {
                exit.stop()
                finishDismissal()
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        color: ValoraTheme.background
    }
    Image {
        id: backdrop
        objectName: "entryBackdrop"
        anchors.fill: parent
        source: root.shown ? root.picture : ""
        sourceSize: Qt.size(Math.max(1, Math.min(1920, Math.round(width))),
                            Math.max(1, Math.min(1080, Math.round(height))))
        asynchronous: true
        cache: false
        fillMode: Image.PreserveAspectCrop
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.alpha(ValoraTheme.background, 0.84) }
            GradientStop { position: 0.52; color: Qt.alpha(ValoraTheme.background, 0.55) }
            GradientStop { position: 1; color: Qt.alpha(ValoraTheme.background, 0.86) }
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onClicked: root.dismiss()
    }

    Item {
        id: scene
        objectName: "entryScene"
        anchors.centerIn: parent
        width: 460
        height: 458
        scale: Math.max(0.1, Math.min(1.12, (parent.width - 32) / width,
                                    (parent.height - 32) / height))

        Rectangle {
            id: hero
            y: 52
            width: parent.width
            height: 350
            radius: 32
            color: ValoraTheme.backgroundElevated
            border.color: ValoraTheme.borderStrong
            opacity: 0.98
            Rectangle {
                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.topMargin: 1
                radius: 1
                width: 96
                height: 2
                color: Qt.alpha(ValoraTheme.accent, 0.68)
            }
            Loader {
                objectName: "entryVelaReveal"
                anchors.horizontalCenter: parent.horizontalCenter
                y: 8
                width: 280
                height: 180
                active: root.shown && root.animate && root.enhancedMotion && !root.leaving
                    && entrance.running && GraphicsInfo.api !== GraphicsInfo.Software
                source: active ? Qt.resolvedUrl("optional/ValoraVelaReveal.qml") : ""
                onLoaded: {
                    item.progress = Qt.binding(() => root.revealProgress)
                    item.accent = Qt.binding(() => ValoraTheme.accent)
                    item.secondary = Qt.binding(() => ValoraTheme.accentBlue)
                }
            }
            ValoraDesktopVelaWidget {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 30
                width: 162
                height: 138
                enabled: false
                visible: root.shown
                flutter: entrance.running && root.animate
                airborne: root.revealProgress < 0.95
                scale: 0.88 + 0.12 * root.revealProgress
                opacity: 0.8 + 0.2 * root.revealProgress
                rotation: -10 * (1 - root.revealProgress)
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 174
                width: parent.width - 36
                height: 51
                text: "VALORA"
                color: ValoraTheme.text
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: 41
                font.weight: Font.DemiBold
                font.letterSpacing: 7
                fontSizeMode: Text.Fit
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 229
                width: parent.width - 36
                height: 32
                text: qsTr("Welcome")
                color: ValoraTheme.textMuted
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: 17
                fontSizeMode: Text.Fit
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            Rectangle {
                id: continuePill
                objectName: "entryContinue"
                anchors.horizontalCenter: parent.horizontalCenter
                y: 282
                width: 180
                height: 44
                radius: 22
                color: pointer.containsMouse ? ValoraTheme.surfaceHover : ValoraTheme.surfaceRaised
                border.color: ValoraTheme.accent
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Continue")
                Accessible.onPressAction: root.dismiss()
                Text {
                    anchors.fill: parent
                    anchors.margins: 10
                    text: qsTr("Continue") + "  →"
                    color: ValoraTheme.text
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    fontSizeMode: Text.Fit
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                MouseArea {
                    id: pointer
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.dismiss()
                }
            }
        }
        Text {
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width - 16
            height: 38
            text: qsTr("Click or press any key to continue")
            color: ValoraTheme.text
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: 13
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            wrapMode: Text.WordWrap
        }
    }
    Keys.onPressed: event => {
        event.accepted = true
        root.dismiss()
    }
    NumberAnimation {
        id: entrance
        target: root
        property: "revealProgress"
        to: 1
        duration: 950
        easing.type: Easing.OutCubic
    }
    NumberAnimation {
        id: exit
        target: root
        property: "opacity"
        to: 0
        duration: 220
        easing.type: Easing.InOutQuad
        onFinished: root.finishDismissal()
    }
}
