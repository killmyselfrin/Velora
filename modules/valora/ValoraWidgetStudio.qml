pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.modules.valora.config

Item {
    id: root

    property string wallpaperPreviewUrl: ""
    property int tab: 0
    property string highlightedControl: ""
    readonly property var widgets: ValoraDesktopWidgetRegistry.definitions()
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
        width: Math.min(parent.width - 32, 540)
        y: 8
        labels: [qsTr("Library"), qsTr("Placement"), qsTr("Styles")]
        currentIndex: root.tab
        onChosen: index => root.tab = index
    }

    Flickable {
        id: list
        anchors.fill: parent
        anchors.topMargin: tabs.y + tabs.height + 2
        contentWidth: width
        contentHeight: studioColumn.implicitHeight + 24
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        Column {
            id: studioColumn
            y: 10
            width: Math.min(parent.width - 32, 900)
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: ValoraTheme.spacing

            GridLayout {
                visible: root.tab === 0
                width: parent.width
                columns: width < 550 ? 1 : 2
                columnSpacing: ValoraTheme.spacingSmall
                rowSpacing: ValoraTheme.spacingSmall

                Repeater {
                    id: choices
                    model: root.switches
                    delegate: Setting {
                        required property var modelData
                        entry: modelData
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
                    model: root.sliders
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
                columns: width >= 735 ? 4 : width >= 348 ? 2 : 1
                columnSpacing: ValoraTheme.spacingSmall
                rowSpacing: ValoraTheme.spacingSmall
                Repeater {
                    model: root.layouts
                    delegate: ValoraSurface {
                        id: preset
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.preferredHeight: 78
                        active: ValoraConfig.desktopWidgetsLayout === modelData.key
                        interactive: true
                        hovered: pointer.hovered || activeFocus
                        pressed: tap.pressed
                        showSheen: false
                        showInnerRim: false
                        idleColor: ValoraTheme.surfaceDeep
                        border.color: activeFocus ? ValoraTheme.accent : active ? ValoraTheme.accentBorder : ValoraTheme.borderFaint
                        activeFocusOnTab: true
                        Accessible.role: Accessible.RadioButton
                        Accessible.name: modelData.title
                        Accessible.description: modelData.detail
                        Accessible.checked: active
                        Accessible.onPressAction: choose()
                        function choose(): void { ValoraConfig.desktopWidgetsLayout = modelData.key }
                        Keys.onSpacePressed: choose()
                        Keys.onReturnPressed: choose()
                        Keys.onEnterPressed: choose()
                        HoverHandler { id: pointer; cursorShape: Qt.PointingHandCursor }
                        TapHandler { id: tap; onTapped: preset.choose() }

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 8
                            ValoraIcon {
                                text: preset.modelData.icon
                                iconSize: 18
                                color: preset.active ? ValoraTheme.accent : ValoraTheme.textMuted
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                spacing: 3
                                Text {
                                    Layout.fillWidth: true
                                    text: preset.modelData.title
                                    color: ValoraTheme.text
                                    font.family: ValoraTheme.interfaceFont
                                    font.pixelSize: ValoraTheme.typeBody
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: preset.modelData.detail
                                    color: ValoraTheme.textMuted
                                    font.family: ValoraTheme.interfaceFont
                                    font.pixelSize: ValoraTheme.typeLabel
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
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
                Component { id: freeEditor; ValoraFreeWidgetStudio {} }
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
        Layout.preferredHeight: numberRow ? 84 : 62
        standalone: true
        highlighted: root.highlightedControl === objectName
        onActiveFocusChanged: if (activeFocus) root.reveal(row)
    }
}
