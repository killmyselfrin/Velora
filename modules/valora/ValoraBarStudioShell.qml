pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.modules.valora.config
import qs.modules.valora.services

Item {
    id: root
    property string wallpaperPreviewUrl: ""
    property string highlightedControl: ""
    property int subpage: -1

    implicitHeight: shellColumn.implicitHeight
    property string selectedOutput: ""
    readonly property var modules: editor.moduleEditor
    readonly property bool staging: modules?.previewOnly ?? false
    readonly property var choices: subpage === 2 ? [{ id: "", label: qsTr("Shared layout"), icon: "devices" }]
        .concat(Quickshell.screens.map(s => ({ id: s.name, label: s.name, icon: "monitor" }))) : []
    onChoicesChanged: {
        if (selectedOutput && !choices.some(option => option.id === selectedOutput))
            selectedOutput = ""
    }

    function previewUrl(): string {
        if (!selectedOutput) return wallpaperPreviewUrl
        const path = ValoraConfig.wallpaperPathForScreen(selectedOutput) || ValoraPaths.defaultWallpaperPath
        return ValoraWallpapers.isVideo(path) ? ValoraWallpapers.generatedVideoPosterUrl(path) : ValoraPaths.fileUrl(path)
    }

    function controlTarget(group: string, key: string): var {
        return editor.controlTarget(group, key)
    }

    ColumnLayout {
        id: shellColumn
        width: parent.width
        spacing: 12

        RowLayout {
            visible: root.subpage === 2
            Layout.fillWidth: true
            spacing: 6
            ValoraSettingsChoice {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                enabled: !root.modules?.draft
                Accessible.name: qsTr("Display")
                model: root.choices
                currentIndex: model.findIndex(option => option.id === root.selectedOutput)
                onActivated: index => root.selectedOutput = model[index].id
            }
            ValoraActionButton {
                label: root.staging ? qsTr("Cancel") : qsTr("Preview")
                icon: root.staging ? "close" : "visibility"
                enabled: !!root.modules
                onTriggered: {
                    root.modules.draft = null
                    root.modules.previewOnly = !root.staging
                }
            }
            ValoraActionButton {
                visible: root.staging
                label: qsTr("Apply")
                icon: "check"
                enabled: !!root.modules?.draft
                onTriggered: root.modules.applyDraft()
            }
        }

        Loader {
            Layout.fillWidth: true
            active: root.subpage === 1 || root.subpage === 2
            visible: active
            sourceComponent: ValoraBarPreview {
                orientation: editor.orientation
                previewLayout: root.modules?.layout ?? null
                wallpaper: root.previewUrl()
            }
        }

        ValoraBarStudio {
            id: editor
            moduleOutput: root.selectedOutput
            subpage: root.subpage
            wallpaperPreviewUrl: root.wallpaperPreviewUrl
            highlightedControl: root.highlightedControl
            Layout.fillWidth: true
            Layout.preferredHeight: implicitHeight
        }
    }
}
