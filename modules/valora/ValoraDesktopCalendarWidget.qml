pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.modules.valora.config

ValoraWidgetSurface {
    id: root
    readonly property date today: timeSource.now
    readonly property var locale: Qt.locale(ValoraLocale.language)
    implicitHeight: 140
    ValoraTimeSource {
        id: timeSource
        running: root.visible
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        Text {
            Layout.fillWidth: true
            elide: Text.ElideRight
            font.family: ValoraTheme.interfaceFont
            text: root.locale.toString(root.today, "dddd, d MMMM")
            color: ValoraTheme.text
            font.pixelSize: 16
            font.weight: Font.DemiBold
        }
        ValoraWeekStrip {
            Layout.fillWidth: true
            today: root.today
        }
    }
}
