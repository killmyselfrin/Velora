pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.modules.valora.config
import qs.modules.valora.services

// The two shortcuts use the existing radio and audio surfaces. All state
// continues to come from the shared services without additional polling.
ValoraSurface {
    id: root

    property bool compact: false

    implicitHeight: root.compact ? 122 : 142
    surfaceRadius: ValoraTheme.radiusHero
    idleColor: Qt.alpha(ValoraTheme.surfaceDeep, 0.90)
    idleBorderColor: ValoraTheme.borderFaint
    showSheen: false
    showInnerRim: false
    clip: true

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: root.compact ? 9 : 12
        spacing: 2

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 7
            Layout.rightMargin: 7
            Layout.bottomMargin: 3
            spacing: 8

            Text {
                font.family: ValoraTheme.interfaceFont
                text: qsTr("SYSTEM")
                color: ValoraTheme.accent
                font.pixelSize: 11
                font.weight: Font.DemiBold
                font.letterSpacing: 1.0
            }

            Text {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: ValoraSystemInfo.hostname
                textFormat: Text.PlainText
                horizontalAlignment: Text.AlignRight
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: 11
                color: ValoraTheme.textMuted
                elide: Text.ElideRight
            }
        }

        StatusTile {
            icon: ValoraNetwork.materialSymbol
            label: qsTr("Network")
            value: ValoraNetwork.networkName
                || (ValoraNetwork.ethernet ? qsTr("Ethernet") : qsTr("Offline"))
            statusActive: ValoraNetwork.wifiConnected || ValoraNetwork.ethernet
            onTriggered: ValoraState.showRadioPicker("wifi", root.Window.window?.screen?.name ?? "", ValoraConfig.barHeight)
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.leftMargin: 7
            Layout.rightMargin: 7
            implicitHeight: 1
            color: ValoraTheme.borderFaint
        }

        StatusTile {
            icon: ValoraAudio.muted ? "volume_off" : "volume_up"
            label: qsTr("Audio")
            value: ValoraAudio.muted ? qsTr("Muted") : Math.round(ValoraAudio.volume * 100) + "%"
            statusActive: !ValoraAudio.muted && ValoraAudio.volume > 0
            onTriggered: ValoraState.togglePrimary("controlCenter")
        }
    }

    component StatusTile: ValoraSurface {
        id: tile

        required property string icon
        required property string label
        required property string value
        required property bool statusActive
        signal triggered()

        Layout.fillHeight: true
        Layout.fillWidth: true
        surfaceRadius: ValoraTheme.radiusSmall
        showSheen: false
        showInnerRim: false
        interactive: true
        transparentIdle: true
        hovered: hit.containsMouse
        pressed: hit.pressed
        Accessible.role: Accessible.Button
        Accessible.name: label
        Accessible.description: value
        Accessible.onPressAction: if (!ValoraState.screenLocked) tile.triggered()

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 7
            anchors.rightMargin: 7
            spacing: 7
            ValoraIcon {
                text: tile.icon
                iconSize: 18
                fill: tile.statusActive ? 1 : 0
                color: tile.statusActive || tile.hovered ? ValoraTheme.accent : ValoraTheme.textMuted
            }

            Text {
                font.family: ValoraTheme.interfaceFont
                text: tile.label
                font.pixelSize: root.compact ? 12 : 13
                color: ValoraTheme.textMuted
            }

            Text {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                horizontalAlignment: Text.AlignRight
                font.family: ValoraTheme.interfaceFont
                text: tile.value
                textFormat: Text.PlainText
                font.pixelSize: root.compact ? 12 : 13
                font.weight: Font.DemiBold
                color: ValoraTheme.text
                elide: Text.ElideRight
            }
        }

        MouseArea {
            id: hit
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: if (!ValoraState.screenLocked) tile.triggered()
        }
    }
}
