pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: root

    property bool loading: false
    property bool instrumental: false
    property bool available: false
    property string errorText: ""
    property color accent: ValoraTheme.accent

    visible: root.loading || root.instrumental || !root.available

    Column {
        anchors.centerIn: parent
        visible: root.loading
        spacing: 8

        ValoraIcon {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "subtitles"
            iconSize: 28
            color: root.accent
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: qsTr("Looking for lyrics…")
            color: ValoraTheme.textMuted
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: 12
        }
    }

    Column {
        anchors.centerIn: parent
        width: Math.min(parent.width - 44, 440)
        visible: !root.loading && root.instrumental
        spacing: 7

        ValoraIcon {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "graphic_eq"
            iconSize: 30
            color: root.accent
        }

        Text {
            width: parent.width
            text: qsTr("Instrumental track")
            color: ValoraTheme.text
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: 12
            font.weight: Font.DemiBold
            horizontalAlignment: Text.AlignHCenter
        }

        Text {
            width: parent.width
            text: qsTr("No vocal lyrics are expected for this recording.")
            color: ValoraTheme.textMuted
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: 11
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
        }
    }

    Column {
        anchors.centerIn: parent
        width: Math.min(parent.width - 44, 440)
        visible: !root.loading && !root.available && !root.instrumental
        spacing: 7

        ValoraIcon {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "subtitles"
            iconSize: 28
            color: ValoraTheme.textFaint
        }

        Text {
            width: parent.width
            textFormat: Text.PlainText
            text: root.errorText.length > 0
                ? root.errorText
                : qsTr("Lyrics are not available yet")
            color: ValoraTheme.textMuted
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: 11
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
        }
    }
}
