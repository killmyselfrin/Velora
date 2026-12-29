pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.modules.valora.config

Item {
    id: root

    property string outputName: ""
    property string wallpaperPreviewUrl: ""
    property int tab: 0
    property string highlightedControl: ""
    readonly property var widgets: ValoraDesktopWidgetRegistry.definitions()
    readonly property int enabledCount: root.widgets.filter(widget => ValoraConfig[widget.key]).length
    readonly property var layouts: ValoraDesktopWidgetRegistry.layouts
    readonly property var controls: ValoraSettingsPageRegistry.sectionEntries("widgets")
    readonly property var switches: [setting("desktopWidgetsEnabled"), ...root.widgets.map(widget => ({
        key: widget.key, type: "toggle", label: widget.title, detail: widget.detail,
        icon: widget.icon, vela: widget.id === "vela"
    }))]
    readonly property var sliders: [setting("desktopWidgetsScale"), setting("desktopWidgetsOpacity")]

    function setting(key: string): var {
        return root.controls.find(entry => entry.key === key)
    }

    function reveal(item): void {
        if (!item || !item.visible) return
        if (item instanceof ValoraSettingsControlRow) item.focusEditor()
        studioColumn.forceLayout()
        const top = item.mapToItem(list.contentItem, 0, 0).y
        if (top < list.contentY || top + item.height > list.contentY + list.height)
            list.contentY = Math.max(0, Math.min(top - ValoraTheme.spacing, list.contentHeight - list.height))
    }

    function goTo(control: string): void {
        const layout = ["desktopWidgetComposition", "desktopWidgetsLayout", "desktopWidgetsCompact"]
        root.tab = layout.includes(control) ? 1 : control === "desktopWidgetStyles" ? 2 : 0
        root.highlightedControl = control
        Qt.callLater(root.revealTarget)
        pulse.restart()
    }

    function revealTarget(): void {
        const key = root.highlightedControl
        if (!key) return
        const i = root.switches.findIndex(entry => entry.key === key)
        const j = root.sliders.findIndex(entry => entry.key === key)
        if (i !== -1) root.reveal(choices.itemAt(i))
        else if (j !== -1) root.reveal(sizes.itemAt(j))
        else if (key === "desktopWidgetComposition") root.reveal(positions)
        else if (key === "desktopWidgetsCompact") root.reveal(compact)
        else list.contentY = 0
    }

    onTabChanged: {
        list.cancelFlick()
        list.contentY = 0
        root.highlightedControl = ""
    }
    Timer { id: pulse; interval: 1300; onTriggered: root.highlightedControl = "" }

    ValoraSettingsTabs {
        id: tabs
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(ValoraTheme.settingsWidth(parent.width), 610)
        y: 8
        labels: [qsTr("Library"), qsTr("Placement"), qsTr("Styles")]
        currentIndex: root.tab
        onChosen: index => root.tab = index
    }

    Flickable {
        id: list
        anchors.fill: parent
        anchors.topMargin: tabs.y + tabs.height + 2
        onHeightChanged: {
            if (root.tab === 1 && contentY > 0 && ValoraConfig.desktopWidgetsLayout === "free")
                Qt.callLater(root.reveal, positions)
        }
        contentWidth: width
        contentHeight: studioColumn.implicitHeight + 24
        onContentHeightChanged: if (!moving && root.highlightedControl !== "")
            Qt.callLater(root.revealTarget)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        Column {
            id: studioColumn
            y: 10
            width: ValoraTheme.settingsWidth(list.width)
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: ValoraTheme.spacing

            GridLayout {
                id: library
                visible: root.tab === 0
                width: parent.width
                columns: width < 550 ? 1 : 2
                columnSpacing: ValoraTheme.spacingSmall
                rowSpacing: ValoraTheme.spacingSmall

                Repeater {
                    id: choices
                    model: root.tab === 0 ? root.switches : []
                    delegate: Setting {
                        required property var modelData
                        readonly property bool master: modelData.key === "desktopWidgetsEnabled"
                        Layout.columnSpan: master || modelData.key === "desktopWidgetTimer" ? library.columns : 1
                        entry: master ? Object.assign({}, modelData, {
                            detail: ValoraConfig.desktopWidgetsEnabled
                                ? qsTr("Selected widgets · %1 of %2").arg(root.enabledCount).arg(root.widgets.length)
                                : qsTr("Widgets are hidden. Your layout is saved.")
                        }) : modelData
                        idleColor: master ? ValoraTheme.surfaceRaised : ValoraTheme.surfaceDeep
                        leading: modelData.vela ? mark : null

                        Component {
                            id: mark
                            ValoraDesktopVelaWidget { enabled: false; flutter: shine.running }
                        }
                        Timer { id: shine; interval: 950 }
                        onHoveredChanged: if (modelData.vela && hovered && ValoraMotion.transformMotionEnabled) shine.restart()
                    }
                }
                Repeater {
                    id: sizes
                    model: root.tab === 0 ? root.sliders : []
                    delegate: Setting {
                        required property var modelData
                        entry: modelData
                    }
                }
            }

            GridLayout {
                id: layoutsSection
                visible: root.tab === 1
                width: parent.width
                columns: width >= 624 ? 4 : width >= 318 ? 2 : 1
                columnSpacing: ValoraTheme.spacingSmall
                rowSpacing: ValoraTheme.spacingSmall
                Repeater {
                    model: root.tab === 1 ? root.layouts : []
                    delegate: ValoraStyleCard {
                        id: preset
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.minimumWidth: 0
                        Layout.preferredHeight: 103
                        title: modelData.title
                        detail: modelData.detail
                        selected: ValoraConfig.desktopWidgetsLayout === modelData.key
                        compact: true
                        wallpaper: root.wallpaperPreviewUrl
                        onChosen: ValoraConfig.editGroup({ desktopWidgetsLayout: modelData.key })

                        // Draw one small footprint per group, without loading
                        // running widgets or subscribing to their services.
                        Item {
                            id: diagram
                            anchors.centerIn: parent
                            width: Math.max(1, Math.min(parent.width - 16, 106))
                            height: 44
                            Repeater {
                                model: 4
                                delegate: Rectangle {
                                    required property int index
                                    readonly property string layout: preset.modelData.key
                                    readonly property bool free: layout === "free"
                                    readonly property bool primary: index < 2
                                    readonly property real fraction: free ? [0.02, 0.56, 0.36, 0.97][index]
                                        : layout === "right" || (layout === "balanced" && !primary) ? 1 : 0
                                    x: Math.round(fraction * (diagram.width - width))
                                    y: free ? [0, 3, 25, 30][index] : layout === "balanced"
                                        ? [0, 16, 16, 32][index] : index * 12
                                    width: Math.round(diagram.width * (primary ? 0.36 : 0.27))
                                    height: free ? (primary ? 16 : 12) : layout === "balanced" ? 12 : 8
                                    radius: 3
                                    color: primary ? ValoraTheme.accent : ValoraTheme.text
                                    border.color: Qt.alpha(ValoraTheme.background, 0.4)
                                }
                            }
                        }
                    }
                }
            }

            Setting {
                id: compact
                visible: root.tab === 1
                width: parent.width
                entry: root.setting("desktopWidgetsCompact")
            }

            Loader {
                id: positions
                active: root.tab === 1
                visible: active
                width: parent.width
                sourceComponent: ValoraConfig.desktopWidgetsLayout === "free" ? freeEditor : railEditor
                onLoaded: Qt.callLater(root.revealTarget)
                Component { id: railEditor; ValoraDesktopWidgetLayoutStudio {} }
                Component {
                    id: freeEditor
                    ValoraFreeWidgetStudio {
                        outputName: root.outputName
                        viewportHeight: list.height
                    }
                }
            }

            Loader {
                active: root.tab === 2
                visible: active
                width: parent.width
                sourceComponent: ValoraDesktopWidgetStyleStudio {
                    wallpaperPreviewUrl: root.wallpaperPreviewUrl
                }
            }
        }
    }

    component Setting: ValoraSettingsControlRow {
        id: row
        objectName: entry?.key ?? ""
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.preferredHeight: implicitHeight
        standalone: true
        highlighted: root.highlightedControl === objectName
        onActiveFocusChanged: if (activeFocus) root.reveal(row)
    }
}
