pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

ValoraSurface {
    id: root

    property bool compact: false

    implicitHeight: root.compact ? 40 : 46
    surfaceRadius: ValoraTheme.radiusHero
    idleColor: Qt.alpha(ValoraTheme.surfaceDeep, 0.88)
    idleBorderColor: ValoraTheme.borderFaint
    showInnerRim: false
    showSheen: false
    clip: true

    Text {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        text: qsTr("Move quietly. Keep going.")
        font.family: ValoraTheme.interfaceFont
        font.pixelSize: root.compact ? 11 : 12
        font.weight: Font.Medium
        color: ValoraTheme.text
        maximumLineCount: 2
        wrapMode: Text.Wrap
        elide: Text.ElideRight
    }
}
