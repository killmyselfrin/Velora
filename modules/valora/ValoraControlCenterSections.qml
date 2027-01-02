pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

// Compact Control Center entry points. The active section owns the same
// native controls as the expanded dashboard; this is only their navigation.
ValoraSurface {
    id: root
    required property string section
    property int unread: 0
    signal chosen(string section)
    readonly property var sections: [
        { key: "controls", icon: "tune", title: qsTr("System"), label: qsTr("Quick Controls") },
        { key: "media", icon: "play_circle", title: qsTr("Player"), label: qsTr("Media controls") },
        { key: "activity", icon: "notifications", title: qsTr("Alerts"), label: qsTr("Notifications") }
    ]
    readonly property int currentIndex: sections.findIndex(item => item.key === section)
    FontMetrics {
        id: measure
        font.family: ValoraTheme.interfaceFont
        font.pixelSize: ValoraTheme.typeLabel
        font.weight: Font.DemiBold
    }
    readonly property real widest: Math.max(...sections.map(entry =>
        measure.advanceWidth(entry.title) + 32 + (entry.key === "activity" && unread > 0
            ? measure.advanceWidth(unread > 99 ? "99+" : String(unread)) + 12 : 0)))
    readonly property bool iconOnly: (width - 12) / 3 < widest
    implicitHeight: 40
    surfaceRadius: ValoraTheme.radiusLarge
    idleColor: ValoraTheme.surfaceDeep
    idleBorderColor: ValoraTheme.borderFaint
    showSheen: false
    Accessible.role: Accessible.PageTabList

    function choose(index: int): void {
        const next = (index + sections.length) % sections.length
        tabs.itemAt(next)?.forceActiveFocus(Qt.TabFocusReason)
        root.chosen(sections[next].key)
    }

    ValoraSelectionHighlight {
        delegates: tabs
        currentIndex: root.currentIndex
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 3
        spacing: 3
        Repeater {
            id: tabs
            model: root.sections
            delegate: ValoraSurface {
                id: tab
                required property var modelData
                required property int index
                objectName: "controlCenterSection-" + modelData.key
                readonly property bool selected: root.section === modelData.key
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                Layout.minimumWidth: 0
                surfaceRadius: ValoraTheme.radius
                hovered: !selected && hover.hovered
                transparentIdle: true
                interactive: true
                showSheen: false
                showInnerRim: false
                activeFocusOnTab: selected || activeFocus
                Accessible.role: Accessible.PageTab
                Accessible.name: modelData.label
                Accessible.description: modelData.key === "activity" && root.unread > 0
                    ? qsTr("%1 unread").arg(root.unread) : ""
                Accessible.selected: selected
                Accessible.onPressAction: root.choose(index)

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 5
                    spacing: 4
                    Item { Layout.fillWidth: true; visible: root.iconOnly }
                    ValoraIcon {
                        text: tab.modelData.icon
                        iconSize: 17
                        color: tab.selected ? ValoraTheme.accent : ValoraTheme.textMuted
                    }
                    Text {
                        visible: !root.iconOnly
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: tab.modelData.title
                        textFormat: Text.PlainText
                        font.family: ValoraTheme.interfaceFont
                        font.pixelSize: ValoraTheme.typeLabel
                        font.weight: tab.selected ? Font.DemiBold : Font.Medium
                        color: tab.selected ? ValoraTheme.text : ValoraTheme.textMuted
                        elide: Text.ElideRight
                    }
                    Rectangle {
                        visible: tab.modelData.key === "activity" && root.unread > 0
                        Layout.preferredWidth: count.implicitWidth + 8
                        Layout.preferredHeight: 18
                        radius: 9
                        color: ValoraTheme.accent
                        Text {
                            id: count
                            anchors.centerIn: parent
                            text: root.unread > 99 ? "99+" : String(root.unread)
                            color: ValoraTheme.onAccent
                            font.pixelSize: ValoraTheme.typeCaption
                            font.weight: Font.DemiBold
                        }
                    }
                    Item { Layout.fillWidth: true; visible: root.iconOnly }
                }

                ValoraHint { visible: tab.hovered && root.iconOnly; text: tab.modelData.title }
                Rectangle {
                    visible: tab.activeFocus
                    anchors.fill: parent
                    radius: tab.surfaceRadius
                    color: "transparent"
                    border.width: 2
                    border.color: ValoraTheme.accent
                }
                HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: root.choose(tab.index) }
                Keys.onLeftPressed: root.choose(index - 1)
                Keys.onRightPressed: root.choose(index + 1)
                Keys.onPressed: event => {
                    if (event.key !== Qt.Key_Home && event.key !== Qt.Key_End)
                        return
                    root.choose(event.key === Qt.Key_Home ? 0 : root.sections.length - 1)
                    event.accepted = true
                }
                Keys.onSpacePressed: root.choose(index)
                Keys.onReturnPressed: root.choose(index)
                Keys.onEnterPressed: root.choose(index)
            }
        }
    }
}
