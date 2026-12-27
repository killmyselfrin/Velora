pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.modules.valora.services

// Two system-dashboard faces using already resident data sources only.
// CPU/GPU labels and RAM snapshot are hardware information, not fabricated
// usage percentages. Network connectivity and volume react to live services.
ValoraWidgetSurface {
    id: root

    faceStyle: "minimal"

    readonly property bool online: ValoraNetwork.wifiConnected || ValoraNetwork.ethernet
    readonly property string connectionName: ValoraNetwork.networkName
        || (ValoraNetwork.ethernet ? qsTr("Ethernet") : qsTr("Offline"))
    readonly property string audioLabel: ValoraAudio.muted
        ? qsTr("Muted") : Math.round(ValoraAudio.volume * 100) + "%"

    implicitHeight: compact ? 122 : 142

    Rectangle {
        anchors.fill: parent
        visible: root.aurora
        radius: root.surfaceRadius
        opacity: 0.22 * root.materialOpacity
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: ValoraTheme.accentSoft }
            GradientStop { position: 1; color: ValoraTheme.surfaceDeep }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: root.compact ? 11 : 14
        spacing: 7

        RowLayout {
            Layout.fillWidth: true
            spacing: 7

            ValoraIcon {
                text: root.aurora ? "monitor_heart" : "memory"
                iconSize: 15
                color: ValoraTheme.accent
            }

            Text {
                text: root.aurora ? qsTr("AURORA SYSTEM") : qsTr("SYSTEM STATUS")
                color: ValoraTheme.textMuted
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeCaption
                font.weight: Font.DemiBold
                font.letterSpacing: 1
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                width: 7
                height: 7
                radius: 4
                color: root.online ? ValoraTheme.success : ValoraTheme.textFaint
            }

            Text {
                text: root.online ? qsTr("Online") : qsTr("Offline")
                color: root.online ? ValoraTheme.success : ValoraTheme.textFaint
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeCaption
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 6

            InfoTile {
                Layout.fillWidth: true
                title: qsTr("NETWORK")
                info: root.connectionName
                glyph: ValoraNetwork.materialSymbol
                active: root.online
            }

            InfoTile {
                Layout.fillWidth: true
                title: qsTr("SOUND")
                info: root.audioLabel
                glyph: ValoraAudio.muted ? "volume_off" : "volume_up"
                active: !ValoraAudio.muted
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: ValoraSystemInfo.cpu || qsTr("CPU information unavailable")
                color: ValoraTheme.textMuted
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeCaption
                elide: Text.ElideRight
            }

            Text {
                text: ValoraSystemInfo.memory || qsTr("RAM —")
                color: root.aurora ? ValoraTheme.accent : ValoraTheme.textFaint
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeCaption
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
        }
    }

    component InfoTile: ValoraSurface {
        id: tile

        required property string glyph
        required property string title
        required property string info

        Layout.fillHeight: true
        Layout.minimumWidth: 0
        surfaceRadius: ValoraTheme.radiusSmall
        raised: false
        showSheen: false
        idleColor: ValoraTheme.surfaceSubtle
        idleBorderColor: ValoraTheme.borderFaint

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 7
            spacing: 2

            RowLayout {
                Layout.fillWidth: true

                ValoraIcon {
                    text: tile.glyph
                    iconSize: 13
                    color: tile.active ? ValoraTheme.accent : ValoraTheme.textMuted
                }

                Text {
                    Layout.fillWidth: true
                    text: tile.title
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: ValoraTheme.typeCaption
                    color: ValoraTheme.textFaint
                    elide: Text.ElideRight
                }
            }

            Item { Layout.fillHeight: true }

            Text {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: tile.info
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: 11
                font.weight: Font.DemiBold
                color: ValoraTheme.text
                elide: Text.ElideRight
            }
        }
    }
}
