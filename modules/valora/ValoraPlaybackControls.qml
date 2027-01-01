pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

// The parent decides which player owns the actions. Keep the same focus
// order and command names in the HUD, dashboard, widget and lock screen.
RowLayout {
    id: root

    required property bool playing
    required property bool canGoPrevious
    required property bool canTogglePlaying
    required property bool canGoNext
    property int buttonSize: 36
    property int playSize: buttonSize + 4
    signal previousRequested()
    signal togglePlayingRequested()
    signal nextRequested()

    spacing: ValoraTheme.spacingSmall

    TransportButton {
        icon: "skip_previous"
        Accessible.name: qsTr("Previous track")
        enabled: root.canGoPrevious
        onClicked: root.previousRequested()
    }

    TransportButton {
        icon: root.playing ? "pause" : "play_arrow"
        Accessible.name: root.playing ? qsTr("Pause") : qsTr("Play")
        enabled: root.canTogglePlaying
        emphasized: root.canTogglePlaying
        buttonSize: root.playSize
        iconSize: Math.round(buttonSize * 0.5)
        iconOffset: root.playing ? 0 : 1
        surfaceRadius: Math.round(buttonSize * (root.playing ? 0.33 : 0.5))

        Behavior on surfaceRadius {
            enabled: root.visible && ValoraMotion.transformMotionEnabled
            NumberAnimation { duration: ValoraMotion.micro; easing.type: ValoraMotion.easeStandard }
        }

        onClicked: root.togglePlayingRequested()
    }

    TransportButton {
        icon: "skip_next"
        Accessible.name: qsTr("Next track")
        enabled: root.canGoNext
        onClicked: root.nextRequested()
    }

    component TransportButton: ValoraIconButton {
        buttonSize: root.buttonSize
        iconSize: Math.round(buttonSize * 0.48)
        transparentIdle: !emphasized
        showSheen: false
    }
}
