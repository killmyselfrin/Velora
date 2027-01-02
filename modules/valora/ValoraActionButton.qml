pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

// One keyboard and pointer contract for labelled actions across the shell.
ValoraSurface {
    id: root

    required property string label
    property string icon: ""
    property bool emphasized: false
    property bool selected: false
    property bool alignLeft: false
    property bool wrapLabel: false
    readonly property bool labelTruncated: caption.truncated
    property real trailingInset: 0
    property bool destructive: false
    property bool dense: false
    signal triggered()

    function trigger(): void {
        if (root.enabled && root.visible)
            root.triggered()
    }

    activeFocusOnTab: enabled
    implicitWidth: contents.implicitWidth + (dense ? 18 : 24)
    implicitHeight: dense ? 32 : 36
    surfaceRadius: ValoraTheme.radiusSmall
    opacity: enabled ? 1 : ValoraMotion.disabledOpacity
    raised: false
    interactive: enabled
    hovered: pointer.containsMouse
    pressed: pointer.pressed
    hoverScale: 1
    pressedScale: 1
    showSheen: false
    showInnerRim: false
    showStateRail: false
    active: emphasized || selected
    pressedColor: emphasized ? ValoraTheme.accent : ValoraTheme.surfacePressed
    activeColor: emphasized ? ValoraTheme.accent : ValoraTheme.accentSoft
    idleColor: ValoraTheme.surfaceSubtle
    hoverColor: ValoraTheme.surfaceHover
    border.width: activeFocus ? 2 : 1
    border.color: activeFocus ? (emphasized ? ValoraTheme.accentInk : ValoraTheme.accent)
        : emphasized ? "transparent" : selected ? ValoraTheme.accentBorder : hovered ? ValoraTheme.borderStrong : ValoraTheme.borderFaint
    Accessible.role: Accessible.Button
    Accessible.name: label
    Accessible.onPressAction: root.trigger()

    RowLayout {
        id: contents
        anchors.verticalCenter: parent.verticalCenter
        x: root.alignLeft ? 10 : Math.round((parent.width - width) / 2)
        width: Math.max(0, Math.min(implicitWidth, parent.width - (root.alignLeft ? 20 : 14) - root.trailingInset))
        spacing: 7

        ValoraIcon {
            visible: root.icon !== "" && root.width >= 60
            text: root.icon
            iconSize: 16
            fill: root.selected || root.hovered || root.activeFocus ? 1 : 0
            color: root.selected ? ValoraTheme.accent : caption.color
        }

        Text {
            id: caption
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            text: root.label
            textFormat: Text.PlainText
            maximumLineCount: root.wrapLabel ? 2 : 1
            wrapMode: root.wrapLabel ? Text.WordWrap : Text.NoWrap
            elide: Text.ElideRight
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: ValoraTheme.typeClock
            font.weight: Font.DemiBold
            color: root.emphasized ? ValoraTheme.accentInk
                : root.destructive ? ValoraTheme.error : ValoraTheme.text
        }
    }

    MouseArea {
        id: pointer
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: root.forceActiveFocus(Qt.MouseFocusReason)
        onClicked: root.trigger()
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            event.accepted = true
            if (!event.isAutoRepeat)
                root.trigger()
        }
    }
}
