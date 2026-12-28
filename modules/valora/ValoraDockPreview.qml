pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.modules.valora.config
import qs.modules.valora.services

ColumnLayout {
    id: root
    property string wallpaperPreviewUrl: ""
    property bool editing: false
    readonly property var pins: Array.from(ValoraConfig.dockPinnedApps ?? [])
    readonly property int size: ValoraConfig.dockEffectiveIconSize
    readonly property int previewSize: Math.round(size * 0.72)
    readonly property int iconLimit: Math.max(0, Math.floor((width - 100) / (previewSize + 12)) - 2)
    spacing: 9

    function controlTarget(key: string): Item {
        root.editing = key === "dockPinnedApps"
        if (root.editing) Qt.callLater(() => editor.item?.focusSearch())
        return options
    }

    function resolve(id: string): var {
        return DesktopEntries.byId(id) ?? DesktopEntries.heuristicLookup(id) ?? null
    }

    ValoraPreviewFrame {
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        implicitHeight: Math.max(94, previewDock.height + previewDock.anchors.bottomMargin + 24)
        wallpaper: root.wallpaperPreviewUrl
        alignment: Image.AlignBottom
        shade: 0.26

        ValoraSurface {
            id: previewDock
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 7 + Math.round(ValoraConfig.dockBottomMargin * 0.72)
            width: items.implicitWidth + 20
            height: Math.round(ValoraConfig.dockHeight * 0.72)
            surfaceRadius: Math.min(ValoraTheme.radiusHero, height / 2)
            raised: true
            showSheen: false
            border.color: ValoraTheme.borderStrong
            opacity: ValoraConfig.dockEnabled ? 1 : ValoraMotion.disabledOpacity
            Row {
                id: items
                anchors.centerIn: parent
                spacing: 6
                Repeater {
                    model: ["space_dashboard", ValoraConfig.dockPinned ? "keep" : "keep_off"]
                    delegate: ValoraIcon {
                        required property string modelData
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData
                        iconSize: Math.max(16, root.previewSize * 0.62)
                        color: modelData === "keep" ? ValoraTheme.accent : ValoraTheme.text
                    }
                }
                Rectangle {
                    visible: root.pins.length > 0
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1
                    height: root.previewSize
                    color: ValoraTheme.borderStrong
                }
                Repeater {
                    model: root.pins.slice(0, root.iconLimit)
                    delegate: ValoraAdaptiveIcon {
                        required property string modelData
                        readonly property var app: root.resolve(modelData)
                        anchors.verticalCenter: parent.verticalCenter
                        iconSource: app?.icon || modelData
                        iconSize: root.previewSize
                        Accessible.name: app?.name || modelData
                    }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.pins.length > root.iconLimit
                    text: "+" + (root.pins.length - root.iconLimit)
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: ValoraTheme.typeClock
                    color: ValoraTheme.textMuted
                }
            }
        }
    }

    RowLayout {
        id: options
        Layout.fillWidth: true
        spacing: 8

        ValoraSettingsAction {
            id: pinToggle
            icon: selected ? "keep" : "keep_off"
            label: qsTr("Pin dock")
            selected: ValoraConfig.dockPinned
            Accessible.role: Accessible.CheckBox
            Accessible.checked: selected
            onTriggered: ValoraConfig.editGroup({ dockPinned: !selected })
        }

        Text {
            visible: root.width > 562
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            text: root.size === ValoraConfig.dockIconSize
                ? qsTr("%1 px · %2 pinned").arg(root.size).arg(root.pins.length)
                : qsTr("Icons fit to %1 px at this height").arg(root.size)
            color: ValoraTheme.textMuted
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: ValoraTheme.typeClock
            wrapMode: Text.Wrap
        }
        Item { Layout.fillWidth: true; visible: root.width <= 562 }
        ValoraSettingsAction {
            id: appsButton
            Layout.maximumWidth: Math.max(62, root.width - pinToggle.implicitWidth - 16)
            icon: selected ? "expand_less" : "add"
            label: qsTr("Dock applications")
            selected: root.editing
            onTriggered: {
                root.editing = !root.editing
                if (root.editing) editor.item?.focusSearch()
            }
        }
    }

    Loader {
        id: editor
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        active: root.editing
        visible: active
        sourceComponent: ColumnLayout {
            id: picker
            readonly property string query: ValoraSearch.normalized(filter.text.trim())
            readonly property var results: {
                if (!query)
                    return root.pins.map(id => ({ id, name: root.resolve(id)?.name || id, pinned: true }))
                const pinned = new Set(root.pins.map(id => id.toLowerCase()))
                return ValoraSearch.indexedApplications.filter(app => app.haystack.includes(query)).slice(0, 10)
                    .map(app => ({ id: app.entry.id, name: app.entry.name, pinned: pinned.has(app.entry.id.toLowerCase()) }))
            }
            function focusSearch(): void { filter.forceActiveFocus(Qt.TabFocusReason) }
            spacing: 5
            Keys.onEscapePressed: {
                appsButton.forceActiveFocus(Qt.TabFocusReason)
                root.editing = false
            }

            ValoraSettingsFilter {
                id: filter
                Layout.fillWidth: true
                placeholderText: qsTr("Find an app to pin")
                onAccepted: if (picker.query && picker.results.length)
                    ValoraConfig.toggleDockApp(picker.results[0].id)
            }
            Text {
                Layout.fillWidth: true
                visible: !picker.results.length
                text: picker.query ? qsTr("No matching apps") : qsTr("Only running apps will appear in the dock.")
                color: ValoraTheme.textMuted
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeClock
                wrapMode: Text.Wrap
            }
            Repeater {
                model: picker.results
                delegate: ValoraSettingsAction {
                    required property var modelData
                    Layout.fillWidth: true
                    alignLeft: true
                    selected: modelData.pinned
                    icon: selected ? "keep" : "add"
                    label: modelData.name
                    Accessible.role: Accessible.CheckBox
                    Accessible.checked: selected
                    onTriggered: {
                        picker.focusSearch()
                        ValoraConfig.toggleDockApp(modelData.id)
                    }
                }
            }
        }
    }
}
