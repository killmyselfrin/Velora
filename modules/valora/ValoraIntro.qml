import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

import qs.modules.valora.config

Scope {
    id: root

    readonly property var focusedScreen: Quickshell.screens.find(screen => screen.name === Hyprland.focusedMonitor?.name)
        ?? Quickshell.screens[0]
    function dismiss(): void {
        if (!window.visible || fade.running)
            return
        reveal.stop()
        if (window.animate)
            fade.start()
        else
            ValoraStartupState.finishIntro()
    }

    PanelWindow {
        id: window
        visible: ValoraStartupState.introVisible && !ValoraState.screenLocked
        screen: root.focusedScreen
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "quickshell:valora-intro"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        readonly property bool animate: ValoraMotion.panelTransformEnabled
        property real flight: 1
        property real titleProgress: 1
        property real spread: 1

        function present(): void {
            if (!visible || fade.running)
                return
            introFocus.forceActiveFocus()
            contentItem.opacity = 1
            if (animate)
                reveal.restart()
            else
                settle()
        }

        function settle(): void {
            reveal.stop()
            flight = titleProgress = spread = 1
        }

        onAnimateChanged: if (visible && !animate) settle()
        onVisibleChanged: {
            if (visible) {
                if (animate)
                    flight = titleProgress = spread = 0
                contentItem.opacity = 1
                Qt.callLater(window.present)
            } else {
                reveal.stop()
                fade.stop()
            }
        }

        FocusScope {
            id: introFocus
            anchors.fill: parent
            focus: true

            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0; color: ValoraTheme.background }
                    GradientStop { position: 0.46; color: ValoraTheme.backgroundElevated }
                    GradientStop { position: 1; color: ValoraTheme.background }
                }
            }

            // Keep the illustration, flight path and typography in one coordinate
            // system. The screen only changes the scale, never the aspect ratio.
            Item {
                id: scene
                anchors.centerIn: parent
                width: 640
                height: 480
                scale: Math.min(1.65, parent.width / 700, parent.height / 560)

                Loader {
                    active: window.visible
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: -76
                    width: 920
                    height: 520
                    opacity: window.spread
                    scale: 0.83 + window.spread * 0.17
                    sourceComponent: Canvas {
                        readonly property color ink: ValoraTheme.accent
                        readonly property color edge: ValoraTheme.accentBlue
                        onInkChanged: requestPaint()
                        onEdgeChanged: requestPaint()
                        onPaint: {
                            const ctx = getContext("2d")
                            ctx.reset()
                            ctx.translate(width / 2, height / 2)
                            const aura = ctx.createRadialGradient(0, 0, 0, 0, 0, 250)
                            aura.addColorStop(0, ink)
                            aura.addColorStop(1, Qt.rgba(ink.r, ink.g, ink.b, 0))
                            ctx.fillStyle = aura
                            ctx.globalAlpha = 0.22
                            ctx.fillRect(-250, -250, 500, 500)
                            // A single, static trail falls away to either edge.
                            // The mark moves over it without repainting the canvas.
                            const trail = ctx.createLinearGradient(-440, 0, 440, 0)
                            const clear = Qt.rgba(ink.r, ink.g, ink.b, 0)
                            trail.addColorStop(0, clear)
                            trail.addColorStop(0.23, ink)
                            trail.addColorStop(0.47, clear)
                            trail.addColorStop(0.53, clear)
                            trail.addColorStop(0.77, edge)
                            trail.addColorStop(1, clear)
                            ctx.strokeStyle = trail
                            ctx.lineWidth = 0.9
                            for (let i = 0; i < 21; ++i) {
                                const f = i / 20
                                ctx.globalAlpha = 0.08 + 0.16 * Math.sin(Math.PI * f)
                                ctx.beginPath()
                                ctx.moveTo(-450, 62 - 50 * f)
                                ctx.bezierCurveTo(-305, 138 - 88 * f, -252, -161 + 190 * f, -94, 9)
                                ctx.moveTo(94, 9)
                                ctx.bezierCurveTo(232, 115 - 140 * f, 298, -135 + 40 * f, 450, -136 + 126 * f)
                                ctx.stroke()
                            }
                        }
                    }
                }

                ValoraDesktopVelaWidget {
                    anchors.horizontalCenter: parent.horizontalCenter
                    enabled: false
                    y: 110
                    width: 182
                    height: 148
                    flutter: reveal.running && window.animate
                    airborne: window.flight < 0.96
                    opacity: Math.min(1, window.flight * 3)
                    scale: 0.52 + window.flight * 0.48
                    rotation: -22 * Math.sin(window.flight * Math.PI)
                    transform: Translate {
                        x: -250 * (1 - window.flight)
                        y: 61 * Math.sin(window.flight * 2 * Math.PI)
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 284
                    width: 450
                    height: 68
                    text: "VALORA"
                    color: ValoraTheme.text
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: 44
                    font.weight: Font.DemiBold
                    font.letterSpacing: 8 + 10 * (1 - window.titleProgress)
                    fontSizeMode: Text.Fit
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    opacity: window.titleProgress
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 356
                    width: 490
                    height: 44
                    text: qsTr("Welcome")
                    color: ValoraTheme.textMuted
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: 16
                    fontSizeMode: Text.Fit
                    horizontalAlignment: Text.AlignHCenter
                    opacity: window.titleProgress
                }
            }

            Text {
                anchors.bottom: parent.bottom
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottomMargin: Math.min(42, parent.height * 0.08)
                width: Math.max(1, parent.width - 36)
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: qsTr("Click or press any key to continue")
                color: ValoraTheme.textMuted
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: 13
                opacity: window.titleProgress
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onClicked: root.dismiss()
            }
            Keys.onPressed: event => {
                event.accepted = true
                root.dismiss()
            }
        }

        ParallelAnimation {
            id: reveal
            NumberAnimation { target: window; property: "flight"; from: 0; to: 1; duration: 1500; easing.type: Easing.InOutCubic }
            NumberAnimation { target: window; property: "spread"; from: 0; to: 1; duration: 2400; easing.type: Easing.OutCubic }
            SequentialAnimation {
                PauseAnimation { duration: 850 }
                NumberAnimation { target: window; property: "titleProgress"; from: 0; to: 1; duration: 1050; easing.type: Easing.OutCubic }
            }
        }

        NumberAnimation {
            id: fade
            target: window.contentItem
            property: "opacity"
            to: 0
            duration: 230
            easing.type: Easing.InOutQuad
            onFinished: ValoraStartupState.finishIntro()
        }
    }
}
