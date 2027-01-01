pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

Item {
    id: root
    property bool warning: false
    property int pending: -1
    property int highlighted: -1
    readonly property var actions: [
        { key: "lock", title: qsTr("Lock"), icon: "lock", ms: 550 },
        { key: "sleep", title: qsTr("Sleep"), icon: "bedtime", ms: 1100 },
        { key: "hibernate", title: qsTr("Hibernate"), icon: "downloading", ms: 825 },
        { key: "logout", title: qsTr("Logout"), icon: "logout", ms: 1375, danger: true },
        { key: "reboot", title: qsTr("Reboot"), icon: "restart_alt", ms: 1375, danger: true },
        { key: "shutdown", title: qsTr("Shutdown"), icon: "power_settings_new", ms: 2000, danger: true }
    ]
    readonly property var selected: actions[pending >= 0 ? pending : highlighted] ?? null
    signal execute(string key)
    // Keep the action row on the same baseline throughout a hold. Only a
    // confirmation needs a dedicated line above the two decision buttons.
    implicitHeight: pending >= 0 ? 78 : 50

    function cancel(): void {
        const previous = pending
        timeout.stop()
        pending = -1
        highlighted = -1
        if (previous >= 0 && enabled && visible)
            buttons.itemAt(previous)?.focusButton()
    }
    function focusActions(): void {
        if (pending >= 0)
            cancelButton.forceActiveFocus()
        else
            buttons.itemAt(0).focusButton()
    }
    function request(index: int): void {
        if (!enabled || pending >= 0 || !actions[index]) return
        const action = actions[index]
        if (action.danger) {
            pending = index
            timeout.restart()
            cancelButton.forceActiveFocus()
        } else {
            execute(action.key)
        }
    }
    onEnabledChanged: if (!enabled) cancel()
    onVisibleChanged: if (!visible) cancel()

    // Directions only move focus. A hold must start on its own button.
    function moveFocus(index: int, step: int): void {
        if (pending >= 0 || !enabled) return
        buttons.itemAt((index + step + buttons.count) % buttons.count)?.focusButton()
    }
    Timer { id: timeout; interval: 8000; onTriggered: root.cancel() }

    Text {
        visible: root.pending >= 0
        anchors.top: parent.top
        anchors.topMargin: 5
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        color: ValoraTheme.critical
        font.family: ValoraTheme.interfaceFont
        font.pixelSize: ValoraTheme.typeLabel
        text: root.warning ? qsTr("Updates or downloads in progress") : qsTr("Confirm %1").arg(root.selected?.title ?? "")
    }
    // Keep power apart from lock and suspend without giving all six
    // controls the same visual urgency as a shutdown.
    Repeater {
        model: 2
        delegate: Rectangle {
            required property int index
            anchors.bottom: parent.bottom
            x: index * (width + actionRow.spacing)
            width: Math.max(0, (root.width - actionRow.spacing) / 2)
            height: actionRow.height
            radius: ValoraTheme.radiusLarge
            visible: root.pending < 0
            color: ValoraTheme.surfaceSubtle
            border.color: ValoraTheme.borderFaint
        }
    }

    RowLayout {
        id: actionRow
        anchors.bottom: parent.bottom
        width: parent.width
        height: 50
        spacing: 5
        visible: root.pending < 0
        Repeater {
            id: buttons
            model: root.actions
            delegate: ValoraSurface {
                id: tile
                required property var modelData
                required property int index
                function focusButton(): void { input.forceActiveFocus(Qt.TabFocusReason) }
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.minimumWidth: 0
                Layout.fillHeight: true
                readonly property bool danger: modelData.danger === true
                readonly property bool shutdown: modelData.key === "shutdown"
                readonly property bool pointed: root.highlighted === index && (input.containsMouse || input.activeFocus)
                surfaceRadius: ValoraTheme.radiusLarge
                hovered: pointed
                pressed: input.charging
                showSheen: false
                showInnerRim: false
                transparentIdle: !shutdown
                idleColor: shutdown ? Qt.alpha(ValoraTheme.critical, 0.13) : "transparent"
                idleBorderColor: Qt.alpha(ValoraTheme.critical, 0.2)
                hoverColor: danger ? Qt.alpha(ValoraTheme.critical, 0.16) : ValoraTheme.accentSoft
                hoverBorderColor: input.ink
                pressedColor: hoverColor
                ValoraHint {
                    visible: tile.visible && tile.hovered && root.highlighted === tile.index && root.pending < 0
                    delay: input.activeFocus || input.charging ? 0 : 160
                    text: input.Accessible.name
                }
                ValoraIcon {
                    anchors.centerIn: parent
                    iconSize: 20
                    text: tile.modelData.icon
                    fill: tile.pointed ? 1 : 0
                    color: tile.pointed || tile.shutdown ? input.ink : ValoraTheme.text
                    scale: input.animateFill ? 1 - input.progress * 0.13 : 1
                }
                ValoraHoldArea {
                    id: input
                    anchors.fill: parent
                    corner: tile.surfaceRadius
                    holdMs: tile.modelData.ms
                    ink: tile.modelData.danger ? ValoraTheme.critical : ValoraTheme.accent
                    animateFill: ValoraMotion.panelTransformEnabled
                    activeFocusOnTab: true
                    Accessible.role: Accessible.Button
                    Accessible.name: tile.modelData.title + " · " + qsTr("Hold for %1 s").arg(holdMs / 1000)
                    onEntered: root.highlighted = tile.index
                    onExited: if (!activeFocus && root.highlighted === tile.index) root.highlighted = -1
                    onActiveFocusChanged: {
                        if (activeFocus) root.highlighted = tile.index
                        else if (!containsMouse && root.highlighted === tile.index) root.highlighted = -1
                    }
                    Keys.onLeftPressed: root.moveFocus(tile.index, -1)
                    Keys.onRightPressed: root.moveFocus(tile.index, 1)
                    onCommitted: root.request(tile.index)
                }
            }
        }
    }
    RowLayout {
        anchors.bottom: parent.bottom
        width: parent.width
        height: 50
        spacing: 8
        visible: root.pending >= 0
        ValoraActionButton {
            id: cancelButton
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.fillHeight: true
            label: qsTr("Cancel")
            icon: "close"
            onTriggered: root.cancel()
            KeyNavigation.right: confirmButton
        }
        ValoraActionButton {
            id: confirmButton
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.fillHeight: true
            label: root.selected?.title ?? ""
            icon: root.selected?.icon ?? ""
            destructive: true
            idleColor: Qt.alpha(ValoraTheme.critical, 0.14)
            KeyNavigation.left: cancelButton
            onTriggered: {
                if (!root.enabled || root.pending < 0) return
                const key = root.selected.key
                root.cancel()
                root.execute(key)
            }
        }
    }
}
