pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.modules.valora.config
import qs.modules.valora.services

ColumnLayout {
    id: root
    property string wallpaperPreviewUrl: ""
    property string highlightedControl: ""
    property Flickable viewport
    spacing: 10
    readonly property bool gamingActive: ValoraScenes.gaming
    readonly property var positionOptions: [
        { value: "top-left", label: qsTr("Top left") },
        { value: "top-right", label: qsTr("Top right") },
        { value: "bottom-left", label: qsTr("Bottom left") },
        { value: "bottom-right", label: qsTr("Bottom right") }
    ]
    readonly property var autoHideOptions: [
        { value: 0, label: qsTr("Off") },
        { value: 4, label: qsTr("%1 s").arg(4) },
        { value: 8, label: qsTr("%1 s").arg(8) },
        { value: 15, label: qsTr("%1 s").arg(15) }
    ]

    function controlTarget(group: string, key: string): Item {
        if (key === "mediaOverlayGamingAutoHideSeconds") return hideChoice
        if (key === "mediaOverlayGamingPosition") return gamingCard
        if (group === "lyrics") return lyrics
        if (group === "effects") return lyricEffects
        return desktopCard
    }

    function previewPlayer(): void {
        if (!ValoraConfig.mediaOverlayEnabled) return
        ValoraState.setPrimaryOpen("settings", false)
        ValoraState.mediaOverlayOpen = true
    }

    ValoraSettingsSummary {
        id: player
        Layout.fillWidth: true
        icon: root.gamingActive ? "sports_esports" : "picture_in_picture"
        title: qsTr("Player position") + "  ·  " + (root.gamingActive ? qsTr("Gaming active") : qsTr("Desktop active"))
        detail: ValoraConfig.mediaOverlayEnabled
            ? qsTr("Choose a corner for each scene. The player follows the active scene.")
            : qsTr("Media overlay is off")
        actions: ValoraSettingsAction {
            objectName: "preview-player"
            icon: "play_arrow"
            label: qsTr("Open player")
            enabled: ValoraConfig.mediaOverlayEnabled
            onTriggered: root.previewPlayer()
        }
    }

    GridLayout {
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        columns: root.width < 525 ? 1 : 2
        columnSpacing: 10
        rowSpacing: 10

        PositionCard {
            id: desktopCard
            title: qsTr("Desktop")
            value: ValoraConfig.mediaOverlayPosition
            activePolicy: !root.gamingActive
            highlight: root.highlightedControl === "mediaOverlayPosition"
            onSelected: position => ValoraConfig.editGroup({ mediaOverlayPosition: position })
        }
        PositionCard {
            id: gamingCard
            title: qsTr("Gaming")
            value: ValoraConfig.mediaOverlayGamingPosition
            activePolicy: root.gamingActive
            highlight: root.highlightedControl === "mediaOverlayGamingPosition"
            onSelected: position => ValoraConfig.editGroup({ mediaOverlayGamingPosition: position })
        }
    }

    ValoraSettingsControlRow {
        id: hideChoice
        Layout.fillWidth: true
        standalone: true
        lastRow: true
        highlighted: root.highlightedControl === entry.key
        entry: ({ type: "choice", key: "mediaOverlayGamingAutoHideSeconds", icon: "timer",
            label: qsTr("Gaming auto-hide"), detail: qsTr("Close the compact player automatically after interaction"),
            options: root.autoHideOptions })
    }

    ValoraSurface {
        id: lyrics
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        implicitHeight: lyricBody.implicitHeight + 24
        idleColor: ValoraTheme.surfaceDeep
        border.color: root.highlightedControl === "widgetLyricMode" ? ValoraTheme.accent : ValoraTheme.borderFaint
        showSheen: false
        showInnerRim: false
        surfaceRadius: ValoraTheme.radiusLarge

        ColumnLayout {
            id: lyricBody
            width: parent.width - 26
            anchors.centerIn: parent
            spacing: 7

            Text {
                Layout.fillWidth: true
                text: qsTr("Desktop lyrics") + (ValoraLyrics.available ? "  ·  " + ValoraLyrics.providerName : "")
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeBody
                font.weight: Font.DemiBold
                color: ValoraTheme.text
                elide: Text.ElideRight
            }

            ValoraDesktopLyricModes {
                id: modes
                Layout.fillWidth: true
                labelled: true
            }

            Text {
                Layout.fillWidth: true
                text: modes.description
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeClock
                color: ValoraTheme.textMuted
                wrapMode: Text.Wrap
            }

            Loader {
                id: sample
                readonly property real offset: {
                    if (!root.viewport) return 0
                    const scroll = root.viewport.contentY
                    return lyrics.mapToItem(root.viewport.contentItem, 0, 0).y - scroll
                }
                readonly property bool inView: !root.viewport || (offset + lyrics.height >= 0 && offset < root.viewport.height)
                Layout.fillWidth: true
                Layout.preferredHeight: 98
                visible: ValoraLyrics.displayLines.length > 0 && ValoraMedia.available
                active: visible && inView
                sourceComponent: ValoraDesktopLyrics {}
            }
            Text {
                Layout.fillWidth: true
                visible: !sample.visible
                text: qsTr("Local lyrics in %1").arg(ValoraPaths.join(ValoraPaths.configDirectory, "lyrics"))
                    + "  ·  " + qsTr("Artist - Title.lrc or .txt")
                textFormat: Text.PlainText
                wrapMode: Text.WrapAnywhere
                color: ValoraTheme.textMuted
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeClock
            }
        }
    }

    ValoraSettingsControlRow {
        id: lyricEffects
        Layout.fillWidth: true
        standalone: true
        lastRow: true
        highlighted: root.highlightedControl === entry.key
        entry: ({ type: "choice", key: "lyricEffectMode", icon: "animation",
            label: qsTr("Lyric effects"), detail: qsTr("One quiet effect near a meaningful word. Disabled while paused or gaming."),
            options: [
                { value: "off", label: qsTr("Off") },
                { value: "gentle", label: qsTr("Gentle") },
                { value: "expressive", label: qsTr("Expressive") }
            ] })
    }

    component PositionCard: ValoraSurface {
        id: card
        required property string title
        required property string value
        required property bool activePolicy
        required property bool highlight
        signal selected(string position)
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Layout.preferredWidth: 1
        implicitHeight: 166
        surfaceRadius: ValoraTheme.radiusLarge
        idleColor: ValoraTheme.surfaceDeep
        border.color: highlight ? ValoraTheme.accent : activePolicy ? ValoraTheme.accentBorder : ValoraTheme.borderFaint
        raised: false
        showInnerRim: false
        showSheen: false

        RowLayout {
            id: header
            anchors { top: parent.top; left: parent.left; right: parent.right; margins: 10 }
            spacing: 8
            ValoraIcon {
                visible: card.activePolicy
                text: "check_circle"
                iconSize: 16
                color: ValoraTheme.accent
            }
            Text {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: card.title
                color: ValoraTheme.text
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeClock
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            ValoraSettingsChoice {
                Layout.preferredWidth: Math.min(196, card.width * 0.62)
                model: root.positionOptions
                Accessible.name: card.title
                currentIndex: model.findIndex(option => option.value === card.value)
                onActivated: index => card.selected(model[index].value)
            }
        }

        ValoraPreviewFrame {
            id: picture
            anchors { top: header.bottom; left: parent.left; right: parent.right; bottom: parent.bottom; margins: 10 }
            resolution: 480
            shade: 0.38
            wallpaper: root.wallpaperPreviewUrl

            ValoraSurface {
                id: chip
                x: card.value.endsWith("-left") ? 8 : parent.width - width - 8
                y: card.value.startsWith("top-") ? 8 : parent.height - height - 8
                width: Math.min(parent.width * 0.64, 164)
                height: 34
                surfaceRadius: ValoraTheme.radiusSmall
                idleColor: ValoraTheme.backgroundElevated
                showSheen: false
                showInnerRim: false
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 7
                    spacing: 6
                    ValoraIcon {
                        text: ValoraMedia.isPlaying ? "pause" : "play_arrow"
                        fill: 1
                        iconSize: 16
                        color: ValoraTheme.accent
                    }
                    Text {
                        Layout.fillWidth: true
                        text: ValoraMedia.title || qsTr("Media player")
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        font.family: ValoraTheme.interfaceFont
                        font.pixelSize: ValoraTheme.typeClock
                        color: ValoraTheme.text
                    }
                }
                Behavior on x {
                    enabled: ValoraMotion.transformMotionEnabled
                    NumberAnimation { duration: ValoraMotion.standard; easing.type: ValoraMotion.easeStandard }
                }
                Behavior on y {
                    enabled: ValoraMotion.transformMotionEnabled
                    NumberAnimation { duration: ValoraMotion.standard; easing.type: ValoraMotion.easeStandard }
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => card.selected((mouse.y < height / 2 ? "top-" : "bottom-")
                    + (mouse.x < width / 2 ? "left" : "right"))
            }
        }
    }
}
