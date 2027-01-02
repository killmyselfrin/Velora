pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

ValoraWidgetSurface {
    id: root
    readonly property bool counting: ValoraState.focusCounting
    readonly property int seconds: ValoraState.focusSeconds
    implicitHeight: 86
    RowLayout {
        anchors.fill: parent
        anchors.margins: 12
        Column {
            Layout.fillWidth: true
            Text { font.family: ValoraTheme.interfaceFont; text: qsTr("Focus timer"); color: ValoraTheme.textMuted; font.pixelSize: 11 }
            Text {
                font.family: ValoraTheme.interfaceFont
                text: ValoraState.focusTime
                color: ValoraTheme.text
                font.pixelSize: 24
                font.weight: Font.DemiBold
            }
        }
        ValoraIconButton {
            icon: root.counting ? "pause" : "play_arrow"
            emphasized: true
            Accessible.name: root.counting ? qsTr("Pause") : qsTr("Start")
            onClicked: ValoraState.toggleFocus()
        }
        ValoraIconButton {
            icon: "restart_alt"
            Accessible.name: qsTr("Reset")
            onClicked: ValoraState.resetFocus()
        }
    }
}
