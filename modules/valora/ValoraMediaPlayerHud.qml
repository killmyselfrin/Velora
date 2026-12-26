pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

Item {
    id: root

    property bool lyricsOpen: false
    property bool gamingEdgeMode: false
    property bool mediaAvailable: false
    property bool playing: false
    property bool canSeek: false
    property bool canRaise: false
    property bool canGoPrevious: false
    property bool canTogglePlaying: false
    property bool canGoNext: false
    property bool volumeSupported: false
    property int playerCount: 0
    property real progress: 0
    property real volume: 0
    property color accent: ValoraTheme.accent
    property url artUrl: ""
    property string playerName: ""
    property string title: ""
    property string artist: ""
    property string album: ""
    property string elapsedText: "--:--"
    property string remainingText: "--:--"

    signal cyclePlayerRequested(int step)
    signal seekRequested(real ratio)
    signal lyricsRequested()
    signal launcherRequested()
    signal raiseRequested()
    signal closeRequested()
    signal previousRequested()
    signal togglePlayingRequested()
    signal nextRequested()
    signal volumeRequested(real value)

    implicitHeight: root.lyricsOpen ? 52 : root.gamingEdgeMode ? 90 : 108

    RowLayout {
        anchors.fill: parent
        anchors.margins: 2
        spacing: root.gamingEdgeMode ? 9 : 12

        Item {
            id: artwork
            objectName: "mediaHudArtwork"
            // The lyrics header owns artwork and track information in expanded mode.
            visible: !root.lyricsOpen
            readonly property int edge: !root.mediaAvailable ? 60 : root.gamingEdgeMode ? 76 : 90
            Layout.preferredWidth: edge
            Layout.preferredHeight: edge
            Layout.alignment: Qt.AlignVCenter

            Rectangle {
                anchors.fill: parent
                radius: root.mediaAvailable ? 16 : 13
                color: ValoraTheme.surfaceSubtle
                gradient: Gradient {
                    GradientStop {
                        position: 0
                        color: Qt.tint(ValoraTheme.surfaceSubtle,
                            Qt.rgba(root.accent.r, root.accent.g, root.accent.b, cover.visible ? 0.18 : 0.25))
                    }
                    GradientStop { position: 1; color: ValoraTheme.surfaceSubtle }
                }
                border.width: 1
                border.color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.32)
            }

            Image {
                id: cover
                objectName: "mediaHudCover"
                anchors.fill: parent
                anchors.margins: root.mediaAvailable ? 5 : 4
                source: root.mediaAvailable && artwork.visible ? root.artUrl : ""
                sourceSize: Qt.size(2 * artwork.edge, 2 * artwork.edge)
                fillMode: Image.PreserveAspectCrop
                clip: true
                asynchronous: true
                cache: false
                visible: status === Image.Ready
            }

            ValoraIcon {
                objectName: "mediaHudCoverFallback"
                anchors.centerIn: parent
                visible: !cover.visible
                text: "music_note"
                color: root.mediaAvailable ? root.accent : ValoraTheme.textMuted
                iconSize: !root.mediaAvailable ? 24 : root.gamingEdgeMode ? 28 : 32
                fill: root.playing ? 1 : 0
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.fillHeight: true
            spacing: 1

            Item { visible: !root.mediaAvailable; Layout.fillHeight: true }

            RowLayout {
                visible: root.mediaAvailable
                Layout.fillWidth: true
                Layout.preferredHeight: root.gamingEdgeMode ? 14 : root.lyricsOpen ? 26 : 18
                spacing: 5

                Rectangle {
                    width: 5
                    height: 5
                    radius: 3
                    color: root.playing ? root.accent : ValoraTheme.textFaint
                }

                Text {
                    font.family: ValoraTheme.interfaceFont
                    textFormat: Text.PlainText
                    Layout.fillWidth: true
                    text: root.playerName || qsTr("Media player")
                    color: ValoraTheme.textMuted
                    font.pixelSize: root.gamingEdgeMode ? 10 : 11
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }

                MiniButton {
                    visible: root.lyricsOpen && !root.gamingEdgeMode && root.canRaise
                    icon: "open_in_new"
                    tooltip: qsTr("Open player")
                    onClicked: root.raiseRequested()
                }

                MiniButton {
                    visible: !root.gamingEdgeMode && root.playerCount > 1
                    icon: "chevron_left"
                    tooltip: qsTr("Previous player")
                    onClicked: root.cyclePlayerRequested(-1)
                }

                MiniButton {
                    visible: !root.gamingEdgeMode && root.playerCount > 1
                    icon: "chevron_right"
                    tooltip: qsTr("Next player")
                    onClicked: root.cyclePlayerRequested(1)
                }
            }

            Text {
                objectName: "mediaHudTrackTitle"
                visible: !root.lyricsOpen
                font.family: ValoraTheme.interfaceFont
                textFormat: Text.PlainText
                Layout.fillWidth: true
                text: root.mediaAvailable ? (root.title || qsTr("Unknown track")) : qsTr("Media player")
                color: ValoraTheme.text
                font.pixelSize: root.gamingEdgeMode ? 14 : 18
                font.weight: Font.DemiBold
                elide: Text.ElideRight
                HoverHandler { id: titleHover }
                ValoraHint { visible: titleHover.hovered && parent.truncated; text: parent.text }
            }

            Text {
                Layout.fillWidth: true
                textFormat: Text.PlainText
                font.family: ValoraTheme.interfaceFont
                text: root.mediaAvailable ? root.artist : qsTr("Play a track to begin")
                visible: !root.lyricsOpen && text.length > 0
                color: ValoraTheme.textMuted
                font.pixelSize: root.gamingEdgeMode ? 11 : 13
                font.weight: Font.Medium
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                textFormat: Text.PlainText
                font.family: ValoraTheme.interfaceFont
                visible: !root.gamingEdgeMode && !root.lyricsOpen
                    && root.mediaAvailable && root.album.length > 0 && root.album !== root.title
                text: root.album
                color: ValoraTheme.textMuted
                font.pixelSize: 11
                elide: Text.ElideRight
            }

            Item { Layout.fillHeight: true }

            RowLayout {
                visible: root.mediaAvailable && (root.canSeek || root.elapsedText !== "--:--")
                Layout.fillWidth: true
                Layout.preferredHeight: 16
                spacing: root.gamingEdgeMode ? 4 : 6

                Text {
                    Layout.preferredWidth: root.gamingEdgeMode ? 31 : 35
                    text: root.elapsedText
                    font.family: ValoraTheme.interfaceFont
                    color: ValoraTheme.textMuted
                    font.pixelSize: root.gamingEdgeMode ? 10 : 11
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: 9
                    horizontalAlignment: Text.AlignLeft
                }

                ValoraSlider {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 15
                    objectName: "mediaHudProgress"
                    Accessible.name: qsTr("Track position")
                    fillColor: root.accent
                    from: 0
                    to: 1
                    stepSize: 0.001
                    value: root.progress
                    enabled: root.mediaAvailable && root.canSeek
                    showHandle: hovered || activeFocus
                    trackHeight: root.gamingEdgeMode ? 3 : 4
                    onMoved: ratio => root.seekRequested(ratio)
                }

                Text {
                    Layout.preferredWidth: root.gamingEdgeMode ? 35 : 40
                    text: root.remainingText
                    font.family: ValoraTheme.interfaceFont
                    color: ValoraTheme.textMuted
                    font.pixelSize: root.gamingEdgeMode ? 10 : 11
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: 9
                    horizontalAlignment: Text.AlignRight
                }
            }
        }

        ColumnLayout {
            Layout.preferredWidth: !root.mediaAvailable ? 68 : root.gamingEdgeMode ? 118 : 142
            Layout.fillHeight: true
            spacing: 2

            Item { visible: !root.mediaAvailable; Layout.fillHeight: true }

            RowLayout {
                Layout.fillWidth: true
                objectName: "mediaHudActions"
                visible: !root.lyricsOpen
                Layout.preferredHeight: 28
                spacing: 3

                MiniButton {
                    visible: root.mediaAvailable
                    icon: "subtitles"
                    tooltip: qsTr("Lyrics")
                    onClicked: root.lyricsRequested()
                }

                MiniButton {
                    visible: !root.mediaAvailable
                    icon: "search"
                    tooltip: qsTr("Open launcher")
                    onClicked: root.launcherRequested()
                }

                MiniButton {
                    visible: !root.gamingEdgeMode && root.canRaise && root.mediaAvailable
                    icon: "open_in_new"
                    tooltip: qsTr("Open player")
                    onClicked: root.raiseRequested()
                }

                Item { Layout.fillWidth: true }

                MiniButton {
                    icon: "close"
                    tooltip: qsTr("Close")
                    onClicked: root.closeRequested()
                }
            }

            Item { visible: !root.lyricsOpen; Layout.fillHeight: true }

            RowLayout {
                objectName: "mediaHudTransport"
                visible: root.mediaAvailable
                Layout.fillWidth: true
                Layout.preferredHeight: 42
                spacing: root.gamingEdgeMode ? 3 : 5

                MainButton {
                    icon: "skip_previous"
                    Accessible.name: qsTr("Previous track")
                    enabled: root.canGoPrevious
                    compact: root.gamingEdgeMode
                    onClicked: root.previousRequested()
                }

                MainButton {
                    icon: root.playing ? "pause" : "play_arrow"
                    Accessible.name: root.playing ? qsTr("Pause") : qsTr("Play")
                    enabled: root.canTogglePlaying
                    emphasized: true
                    compact: root.gamingEdgeMode
                    onClicked: root.togglePlayingRequested()
                }

                MainButton {
                    icon: "skip_next"
                    Accessible.name: qsTr("Next track")
                    enabled: root.canGoNext
                    compact: root.gamingEdgeMode
                    onClicked: root.nextRequested()
                }
            }

            RowLayout {
                visible: !root.gamingEdgeMode && !root.lyricsOpen && root.volumeSupported && root.mediaAvailable
                Layout.fillWidth: true
                Layout.preferredHeight: visible ? 20 : 0
                spacing: 5

                ValoraIcon {
                    text: root.volume <= 0.01 ? "volume_off" : "volume_up"
                    iconSize: 12
                    color: ValoraTheme.textMuted
                }

                ValoraSlider {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 18
                    Accessible.name: qsTr("Volume")
                    from: 0
                    to: 1
                    stepSize: 0.01
                    value: root.volume
                    showHandle: hovered || activeFocus
                    trackHeight: 3
                    onMoved: value => root.volumeRequested(value)
                }
            }
        }
    }

    component MiniButton: ValoraIconButton {
        id: mini
        property string tooltip: ""
        Accessible.name: tooltip
        ValoraHint { visible: mini.hovered && mini.visible; text: mini.tooltip }
        buttonSize: 28
        iconSize: 17
        transparentIdle: true
        showSheen: false
        hoverScale: 1
        pressedScale: 1
    }

    component MainButton: ValoraIconButton {
        id: control
        property bool compact: false
        buttonSize: control.compact
            ? (control.emphasized ? 36 : 32)
            : (control.emphasized ? 40 : 36)
        iconSize: control.compact
            ? (control.emphasized ? 18 : 16)
            : (control.emphasized ? 20 : 17)
        surfaceRadius: control.emphasized ? 13 : 11
        showSheen: false
        hoverScale: 1
        pressedScale: 1
    }
}
