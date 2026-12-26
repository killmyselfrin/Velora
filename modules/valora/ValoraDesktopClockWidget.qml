pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.modules.valora.config

// One minute source drives both faces. No second hand or continuous animation.
ValoraSurface {
    id: root
    property bool compact: false
    readonly property date now: timeSource.now
    readonly property bool narrow: width < 282

    implicitHeight: root.compact ? 154 : 190
    surfaceRadius: ValoraTheme.radiusHero
    idleColor: Qt.alpha(ValoraTheme.surfaceDeep, 0.90)
    idleBorderColor: ValoraTheme.borderFaint
    showSheen: false
    showInnerRim: false
    clip: true
    interactive: true
    hovered: calendarTarget.containsMouse
    pressed: calendarTarget.pressed
    hoverColor: ValoraTheme.surfaceDeep
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Calendar")
    Accessible.onPressAction: if (!ValoraState.screenLocked) ValoraState.togglePrimary("calendar")

    MouseArea {
        id: calendarTarget
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: if (!ValoraState.screenLocked) ValoraState.togglePrimary("calendar")
    }

    ValoraTimeSource {
        id: timeSource
        running: root.visible
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: root.compact ? 14 : 20
        spacing: root.compact ? 15 : 24

        Rectangle {
            id: dial
            visible: !root.narrow
            Layout.preferredWidth: Math.min(root.width * 0.31, root.compact ? 112 : 144)
            Layout.minimumWidth: Layout.preferredWidth
            Layout.maximumWidth: Layout.preferredWidth
            Layout.preferredHeight: width
            radius: width / 2
            color: Qt.alpha(ValoraTheme.accent, 0.085)
            border.color: Qt.alpha(ValoraTheme.accent, 0.20)

            Repeater {
                model: 12
                Item {
                    required property int index
                    anchors.fill: parent
                    rotation: index * 30
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 10
                        width: index % 3 === 0 ? 3 : 2
                        height: index % 3 === 0 ? 9 : 4
                        radius: 2
                        color: ValoraTheme.accent
                        opacity: index % 3 === 0 ? 0.9 : 0.35
                    }
                }
            }
            Item {
                anchors.fill: parent
                rotation: (root.now.getHours() % 12 + root.now.getMinutes() / 60) * 30
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height * 0.27
                    width: root.compact ? 4 : 6
                    height: parent.height * 0.26
                    radius: 4
                    color: ValoraTheme.text
                }
            }
            Item {
                anchors.fill: parent
                rotation: root.now.getMinutes() * 6
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height * 0.15
                    width: root.compact ? 3 : 4
                    height: parent.height * 0.38
                    radius: 3
                    color: ValoraTheme.accent
                }
            }
            Rectangle {
                anchors.centerIn: parent
                width: 10
                height: 10
                radius: 5
                color: ValoraTheme.accent
            }
            Accessible.role: Accessible.StaticText
            Accessible.name: Qt.formatTime(root.now, ValoraConfig.barClock24Hour ? "HH:mm" : "h:mm AP")
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: 5
            Text {
                font.family: ValoraTheme.interfaceFont
                Layout.fillWidth: true
                text: root.now.toLocaleDateString(Qt.locale(ValoraI18n.language), "dddd").toUpperCase()
                color: ValoraTheme.accent
                font.pixelSize: 12
                font.weight: Font.DemiBold
                font.letterSpacing: 1.5
                elide: Text.ElideRight
            }
            Text {
                font.family: ValoraTheme.interfaceFont
                Layout.fillWidth: true
                text: Qt.formatTime(root.now, ValoraConfig.barClock24Hour ? "HH:mm" : "h:mm AP")
                color: ValoraTheme.text
                font.pixelSize: root.compact ? 45 : 60
                minimumPixelSize: 24
                fontSizeMode: Text.Fit
                font.weight: Font.Medium
                font.letterSpacing: -2
            }
            Text {
                font.family: ValoraTheme.interfaceFont
                Layout.fillWidth: true
                text: root.now.toLocaleDateString(Qt.locale(ValoraI18n.language), "d MMMM yyyy")
                color: ValoraTheme.textMuted
                font.pixelSize: root.compact ? 12 : 14
                elide: Text.ElideRight
            }
        }
    }
}
