pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

ValoraSurface {
    id: root

    property bool compact: false
    property bool mediaAvailable: false
    property bool playing: false
    property bool canGoPrevious: false
    property bool canTogglePlaying: false
    property bool canGoNext: false
    property bool hasDuration: false
    property bool canSeek: false
    property real progress: 0
    property url artUrl: ""
    property string playerName: ""
    property string title: qsTr("Nothing playing")
    property string subtitle: qsTr("Media controls")
    property string elapsedText: "--:--"
    property string totalText: "—"

    signal openRequested()
    signal seekRequested(real ratio)
    signal previousRequested()
    signal togglePlayingRequested()
    signal nextRequested()

    readonly property real clampedProgress: Math.max(0, Math.min(1, Number(root.progress) || 0))

    // Put the timeline below both the cover and metadata. Longer titles can
    // use a second line without pushing the artist away from the title.
    readonly property bool narrow: width < 260
    readonly property int artSize: compact ? 38 : !mediaAvailable ? 48 : narrow ? 54 : 76
    implicitHeight: content.implicitHeight + 2 * content.anchors.margins
    surfaceRadius: ValoraTheme.radiusHero
    idleColor: ValoraTheme.surfaceSubtle
    hoverColor: ValoraTheme.surfaceHover
    idleBorderColor: ValoraTheme.borderFaint
    hoverBorderColor: ValoraTheme.borderStrong
    showStateRail: false
    showSheen: false
    interactive: root.mediaAvailable
    hovered: root.mediaAvailable && (summaryMouse.containsMouse || summaryMouse.activeFocus)
    pressed: root.mediaAvailable && summaryMouse.pressed

    GridLayout {
        id: content
        anchors.fill: parent
        anchors.margins: root.compact ? ValoraTheme.spacingSmall : ValoraTheme.spacing
        columns: root.compact ? 2 : 1
        columnSpacing: ValoraTheme.spacingSmall
        rowSpacing: ValoraTheme.spacingSmall

        RowLayout {
            visible: root.mediaAvailable && !root.compact
            Layout.fillWidth: true
            spacing: ValoraTheme.spacingSmall

            Text {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: root.playing ? qsTr("Now playing") : qsTr("Paused")
                color: root.playing ? ValoraTheme.accent : ValoraTheme.textMuted
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeMicro
                font.weight: Font.DemiBold
                font.letterSpacing: 0.6
                elide: Text.ElideRight
            }
            Text {
                visible: root.playerName.length > 0 && root.playerName !== root.subtitle
                    && root.playerName !== root.title
                Layout.minimumWidth: 0
                Layout.maximumWidth: root.width * 0.36
                text: root.playerName
                textFormat: Text.PlainText
                color: ValoraTheme.textMuted
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeMicro
                elide: Text.ElideRight
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: 0
            implicitHeight: Math.max(root.artSize, metadata.implicitHeight)

            RowLayout {
                anchors.fill: parent
                spacing: ValoraTheme.spacing

                Rectangle {
                    Layout.preferredWidth: root.artSize
                    Layout.preferredHeight: root.artSize
                    radius: ValoraTheme.radiusLarge
                    color: ValoraTheme.surfaceDeep
                    border.color: summaryMouse.activeFocus ? ValoraTheme.accent : ValoraTheme.borderFaint

                    ValoraIcon {
                        anchors.centerIn: parent
                        visible: !mediaArt.imageReady
                        text: "music_note"
                        iconSize: root.mediaAvailable ? 28 : 22
                        fill: root.playing ? 1 : 0
                        color: root.playing ? ValoraTheme.accent : ValoraTheme.textFaint
                    }
                    ValoraPreviewFrame {
                        id: mediaArt
                        anchors.fill: parent
                        anchors.margins: 2
                        rounding: parent.radius - 2
                        shade: 0
                        wallpaper: root.mediaAvailable && root.visible ? root.artUrl : ""
                        resolution: root.artSize * 2
                        visible: imageReady
                        zoom: root.transformMotionAllowed && root.hovered ? 1.055 : 1
                        Behavior on zoom {
                            enabled: mediaArt.visible && root.transformMotionAllowed
                            NumberAnimation { duration: ValoraMotion.panelEnterDuration; easing.type: ValoraMotion.easeEnter }
                        }
                    }
                }

                ColumnLayout {
                    id: metadata
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: ValoraTheme.spacingTiny

                    Text {
                        id: track
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: root.title
                        textFormat: Text.PlainText
                        color: ValoraTheme.text
                        font.family: ValoraTheme.interfaceFont
                        font.pixelSize: ValoraTheme.typeBody
                        font.weight: Font.DemiBold
                        wrapMode: Text.Wrap
                        maximumLineCount: root.compact ? 1 : 2
                        elide: Text.ElideRight
                    }

                    Text {
                        id: artist
                        visible: text.length > 0 && text !== root.title
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: root.subtitle
                        textFormat: Text.PlainText
                        color: ValoraTheme.textMuted
                        font.family: ValoraTheme.interfaceFont
                        font.pixelSize: ValoraTheme.typeCaption
                        elide: Text.ElideRight
                    }
                }
            }

            MouseArea {
                id: summaryMouse
                anchors.fill: parent
                hoverEnabled: root.mediaAvailable
                enabled: root.mediaAvailable
                activeFocusOnTab: enabled
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Open player")
                Accessible.description: root.title + (artist.visible ? " · " + root.subtitle : "")
                Accessible.onPressAction: if (enabled && visible) root.openRequested()
                onClicked: root.openRequested()
                Keys.onPressed: event => {
                    if ([Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space].includes(event.key)) {
                        if (!event.isAutoRepeat) root.openRequested()
                        event.accepted = true
                    }
                }
                ValoraHint {
                    visible: summaryMouse.visible && root.hovered && (track.truncated || artist.truncated)
                    text: summaryMouse.Accessible.description
                }
            }
        }

        RowLayout {
            visible: !root.compact && root.mediaAvailable && root.hasDuration
            Layout.fillWidth: true
            spacing: ValoraTheme.spacingSmall
            Text {
                text: root.elapsedText
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeMicro
                color: ValoraTheme.textMuted
            }
            ValoraSlider {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                trackHeight: 5
                handleSize: 12
                value: root.clampedProgress
                enabled: root.mediaAvailable && root.hasDuration && root.canSeek
                wheelEnabled: false
                showHandle: enabled && (hovered || activeFocus)
                stepSize: 0.001
                Accessible.name: qsTr("Track position")
                onCommitted: ratio => root.seekRequested(ratio)
            }
            Text {
                text: root.totalText
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeMicro
                color: ValoraTheme.textMuted
            }
        }

        ValoraPlaybackControls {
            visible: root.mediaAvailable
            Layout.alignment: Qt.AlignHCenter
            buttonSize: root.narrow || root.compact ? 32 : 36
            playing: root.playing
            canGoPrevious: root.canGoPrevious
            canTogglePlaying: root.canTogglePlaying
            canGoNext: root.canGoNext
            onPreviousRequested: root.previousRequested()
            onTogglePlayingRequested: root.togglePlayingRequested()
            onNextRequested: root.nextRequested()
        }
    }
}
