pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

ValoraSurface {
    id: root

    signal screenshotRequested()
    signal recordingRequested()
    property bool recording: false
    property string elapsed: ""
    signal translatorRequested()
    signal oskRequested()
    signal wallpaperRequested()
    signal clipboardRequested()

    // Six actions fit in three rows normally. On narrow panels give them
    // dedicated rows, and size the surface from the actual row geometry.
    // A fixed 154px card used to clip its third row at default spacing.
    readonly property bool singleColumn: root.width < 224
    readonly property int actionRows: root.singleColumn ? 6 : 3
    readonly property int actionHeight: 44
    readonly property int headerHeight: 24

    implicitHeight: 2 * ValoraTheme.spacing + root.headerHeight
        + ValoraTheme.spacingSmall
        + root.actionRows * root.actionHeight
        + (root.actionRows - 1) * ValoraTheme.spacingSmall
    surfaceRadius: ValoraTheme.radiusHero
    raised: false
    showSheen: true
    showInnerRim: true
    idleColor: ValoraTheme.surfaceSubtle
    idleBorderColor: ValoraTheme.borderFaint

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: ValoraTheme.spacing
        spacing: ValoraTheme.spacingSmall

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: root.headerHeight

            Text {
                text: qsTr("Quick actions")
                color: ValoraTheme.text
                font.pixelSize: ValoraTheme.typeClock
                font.weight: Font.DemiBold
            }

            Item { Layout.fillWidth: true }

            ValoraIcon {
                text: "grid_view"
                iconSize: 13
                color: ValoraTheme.textFaint
            }
        }

        GridLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            columns: root.singleColumn ? 1 : 2
            columnSpacing: ValoraTheme.spacingSmall
            rowSpacing: ValoraTheme.spacingSmall

            ActionButton {
                icon: "screenshot_region"
                label: qsTr("Screenshot")
                onTriggered: root.screenshotRequested()
            }

            ActionButton {
                icon: root.recording ? "stop_circle" : "screen_record"
                label: root.recording ? qsTr("Stop · %1").arg(root.elapsed) : qsTr("Record screen")
                selected: root.recording
                destructive: root.recording
                Accessible.name: root.recording ? qsTr("Stop recording") : label
                onTriggered: root.recordingRequested()
            }

            ActionButton {
                icon: "translate"
                label: qsTr("Translate")
                onTriggered: root.translatorRequested()
            }

            ActionButton {
                icon: "keyboard"
                label: qsTr("Keyboard")
                onTriggered: root.oskRequested()
            }

            ActionButton {
                icon: "wallpaper"
                label: qsTr("Wallpaper")
                onTriggered: root.wallpaperRequested()
            }

            ActionButton {
                icon: "content_paste"
                label: qsTr("Clipboard")
                onTriggered: root.clipboardRequested()
            }
        }
    }

    component ActionButton: ValoraActionButton {
        id: action
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Layout.preferredWidth: 1
        Layout.preferredHeight: root.actionHeight
        Layout.fillHeight: true
        alignLeft: true
        wrapLabel: true
        transparentIdle: !selected
        idleColor: "transparent"
        ValoraHint {
            visible: (action.hovered || action.activeFocus) && action.labelTruncated
            text: action.label
        }
    }
}
