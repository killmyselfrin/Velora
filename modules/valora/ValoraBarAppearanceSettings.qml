pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.modules.valora.config

// Only instantiate the rows being edited. The live preview stays directly
// above the active controls, including when Settings opened from search.
ColumnLayout {
    id: root
    spacing: 10
    property int current: 0
    property string target: ""
    readonly property var groups: ValoraSettingsPageRegistry.panelGroups
    readonly property var group: groups[current]
    readonly property bool wide: width >= 758
    readonly property var names: Quickshell.screens.map(screen => String(screen.name))
    readonly property var saved: ValoraConfig.barScreenList ?? []
    readonly property var offline: saved.filter(name => !names.includes(name))

    function controlTarget(group: string, key: string): var {
        current = Math.max(0, groups.findIndex(item => item.id === group))
        if (group === "position" && ["barVertical", "barRight", "barBottom"].includes(key)) return edge
        if (group === "screens") return allDisplays
        const index = root.group.entries.findIndex(entry => entry.key === key)
        return index >= 0 ? rows.itemAt(index) : null
    }

    function choose(index: int, focus: bool): void {
        current = (index + groups.length) % groups.length
        if (focus)
            topics.itemAt(current)?.forceActiveFocus(Qt.TabFocusReason)
    }

    function setEdge(index: int): void {
        const vertical = index === 1 || index === 3
        if (edge.currentIndex === index) return
        ValoraConfig.editGroup({
            barRight: index === 3, barBottom: index === 2, barVertical: vertical, barStylePreset: "custom"
        })
    }

    function toggleMonitor(name: string): void {
        const next = ValoraBarModuleRegistry.toggleScreen(names, saved, name)
        ValoraConfig.editGroup({ barScreenList: next })
    }

    RowLayout {
        Layout.fillWidth: true
        visible: !root.wide
        spacing: 8

        ValoraSettingsChoice {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            model: root.groups
            Accessible.name: qsTr("Panel")
            currentIndex: root.current
            onActivated: index => root.choose(index, false)
        }
        ValoraIconButton {
            icon: "chevron_left"
            Accessible.name: qsTr("Previous group")
            onClicked: root.choose(root.current - 1, false)
        }
        ValoraIconButton {
            icon: "chevron_right"
            Accessible.name: qsTr("Next group")
            onClicked: root.choose(root.current + 1, false)
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 14

        ColumnLayout {
            visible: root.wide
            Layout.alignment: Qt.AlignTop
            Layout.fillWidth: false
            Layout.minimumWidth: Math.min(216, Math.round(root.width * 0.24))
            Layout.maximumWidth: Layout.minimumWidth
            Layout.preferredWidth: Layout.minimumWidth
            spacing: 5
            Repeater {
                id: topics
                model: root.wide ? root.groups : []
                delegate: ValoraActionButton {
                    required property int index
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    alignLeft: true
                    icon: modelData.icon
                    label: modelData.label
                    selected: index === root.current
                    activeFocusOnTab: selected || activeFocus
                    Accessible.role: Accessible.PageTab
                    Accessible.selected: selected
                    Keys.onUpPressed: root.choose(index - 1, true)
                    Keys.onDownPressed: root.choose(index + 1, true)
                    onTriggered: root.choose(index, true)
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            spacing: 9

            ValoraSettingsTabs {
                id: edge
                Layout.fillWidth: true
                visible: root.group.id === "position"
                labels: [qsTr("Top"), qsTr("Left"), qsTr("Bottom"), qsTr("Right")]
                Accessible.name: qsTr("Position")
                currentIndex: ValoraConfig.barVertical ? (ValoraConfig.barRight ? 3 : 1)
                    : ValoraConfig.barBottom ? 2 : 0
                onChosen: index => root.setEdge(index)
            }

            Rectangle {
                visible: root.group.id === "colors"
                Layout.fillWidth: true
                implicitHeight: 28
                radius: ValoraTheme.radiusSmall
                Accessible.name: qsTr("Colors extracted from the currently applied wallpaper")
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: ValoraConfig.wallpaperFlowColorA }
                    GradientStop { position: 1; color: ValoraConfig.wallpaperFlowColorB }
                }
            }

            ValoraSurface {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                visible: root.group.entries.length > 0
                implicitHeight: form.implicitHeight
                surfaceRadius: ValoraTheme.radiusLarge
                idleColor: ValoraTheme.surfaceDeep
                idleBorderColor: ValoraTheme.borderFaint
                raised: false
                showSheen: false
                showInnerRim: false

                Column {
                    id: form
                    width: parent.width
                    Repeater {
                        id: rows
                        model: root.group.entries
                        delegate: ValoraSettingsControlRow {
                            required property int index
                            required property var modelData
                            width: form.width
                            entry: modelData
                            highlighted: root.target === modelData.key
                            lastRow: index === rows.count - 1
                        }
                    }
                }
            }

            ColumnLayout {
                visible: root.group.id === "screens"
                Layout.fillWidth: true
                spacing: 8

                ValoraSettingsSummary {
                    Layout.fillWidth: true
                    icon: "monitor"
                    title: qsTr("Show panel on")
                    detail: root.saved.length && root.saved.length === root.offline.length
                        ? qsTr("Selected displays are offline. The panel follows the active display until they reconnect.")
                        : qsTr("Choose which monitors show the bar. No selection means all displays.")
                }

                ValoraActionButton {
                    id: allDisplays
                    Layout.fillWidth: true
                    alignLeft: true
                    icon: "tv_displays"
                    label: qsTr("All displays")
                    selected: root.saved.length === 0
                    Accessible.role: Accessible.RadioButton
                    Accessible.checked: selected
                    onTriggered: ValoraConfig.editGroup({ barScreenList: [] })
                }

                Repeater {
                    model: root.group.id === "screens" ? root.names.concat(root.offline) : []
                    delegate: ValoraActionButton {
                        required property string modelData
                        Layout.fillWidth: true
                        alignLeft: true
                        icon: selected ? "check_box" : "check_box_outline_blank"
                        label: root.offline.includes(modelData) ? qsTr("%1 · Offline").arg(modelData) : modelData
                        selected: !root.saved.length || root.saved.includes(modelData)
                        Accessible.role: Accessible.CheckBox
                        Accessible.checked: selected
                        onTriggered: root.toggleMonitor(modelData)
                    }
                }
            }
        }
    }
}
