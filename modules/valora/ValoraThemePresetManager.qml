pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Dialogs
import QtQuick.Layouts
import QtQuick.Controls

import qs.modules.valora.config
import qs.modules.valora.services

ValoraSurface {
    id: root

    property string presetName: ""
    property string confirmation: ""
    readonly property string wantedId: "user-" + root.slug(presetName)
    readonly property bool existing: ValoraThemeLibrary.userPresets.some(item => item.id === root.wantedId)
    onPresetNameChanged: confirmation = ""
    onActivePresetChanged: confirmation = ""
    function focusName(): void { presetNameInput.forceActiveFocus() }
    property var pendingExportPreset: null

    readonly property var activePreset: ValoraTheme.activePreset
    readonly property bool activeIsUser: String(activePreset?.source ?? "") === "user"
    readonly property int userPresetCount: ValoraThemeLibrary.userPresets.length

    implicitHeight: managerColumn.implicitHeight + 28
    surfaceRadius: ValoraTheme.radiusLarge
    raised: false
    showSheen: false
    border.color: ValoraTheme.borderFaint

    function slug(value: string): string {
        const clean = String(value ?? "")
            .toLowerCase()
            .replace(/[^\x00-\x7f]/gu, c => "-u" + c.codePointAt(0).toString(16) + "-")
            .replace(/[^a-z0-9]+/g, "-")
            .replace(/^-+|-+$/g, "")
        return clean.length > 0 ? clean : "custom-theme"
    }

    function colorString(value): string {
        return String(value)
    }

    function currentPreset(): var {
        const name = root.presetName.trim().length > 0 ? root.presetName.trim() : qsTr("Custom theme")
        return {
            id: "user-" + root.slug(name),
            name: name,
            description: qsTr("Saved from the current Valora palette"),
            tone: ValoraTheme.dark ? qsTr("Custom · Dark") : qsTr("Custom · Light"),
            dark: ValoraTheme.dark,
            source: "user",
            background: root.colorString(ValoraTheme.background),
            backgroundElevated: root.colorString(ValoraTheme.backgroundElevated),
            surface: root.colorString(ValoraTheme.surface),
            surfaceRaised: root.colorString(ValoraTheme.surfaceRaised),
            surfaceDeep: root.colorString(ValoraTheme.surfaceDeep),
            surfaceSubtle: root.colorString(ValoraTheme.surfaceSubtle),
            surfaceHover: root.colorString(ValoraTheme.surfaceHover),
            surfacePressed: root.colorString(ValoraTheme.surfacePressed),
            border: root.colorString(ValoraTheme.border),
            borderStrong: root.colorString(ValoraTheme.borderStrong),
            borderFaint: root.colorString(ValoraTheme.borderFaint),
            highlight: root.colorString(ValoraTheme.highlight),
            text: root.colorString(ValoraTheme.text),
            textMuted: root.colorString(ValoraTheme.textMuted),
            textFaint: root.colorString(ValoraTheme.textFaint),
            accent: root.colorString(ValoraTheme.accent),
            accentSecondary: root.colorString(ValoraTheme.accentSecondary),
            accentBlue: root.colorString(ValoraTheme.accentBlue),
            success: root.colorString(ValoraTheme.success),
            warning: root.colorString(ValoraTheme.warning),
            critical: root.colorString(ValoraTheme.critical),
            info: root.colorString(ValoraTheme.info)
        }
    }

    function exportActive(): void {
        root.pendingExportPreset = root.activePreset
        ValoraDialogs.show(exportDialog, "settings")
    }

    Connections {
        target: ValoraThemePresets

        function onCompleted(operation: string, success: bool, themeId: string, path: string): void {
            if (!success)
                return
            ValoraThemeLibrary.refresh()
            root.confirmation = ""
        }
    }

    FileDialog {
        id: importDialog
        title: qsTr("Import Valora theme")
        fileMode: FileDialog.OpenFile
        currentFolder: ValoraPaths.fileUrl(ValoraPaths.downloads || ValoraPaths.home)
        nameFilters: [qsTr("Valora theme (*.json)"), qsTr("JSON files (*.json)"), qsTr("All files (*)")]
        onAccepted: ValoraThemePresets.importTheme(selectedFile)
    }

    FileDialog {
        id: exportDialog
        title: qsTr("Export Valora theme")
        fileMode: FileDialog.SaveFile
        currentFolder: ValoraPaths.fileUrl(ValoraPaths.downloads || ValoraPaths.home)
        defaultSuffix: "json"
        nameFilters: [qsTr("Valora theme (*.json)"), qsTr("JSON files (*.json)"), qsTr("All files (*)")]
        onAccepted: {
            if (root.pendingExportPreset)
                ValoraThemePresets.exportPreset(root.pendingExportPreset, selectedFile)
            root.pendingExportPreset = null
        }
        onRejected: root.pendingExportPreset = null
    }

    ColumnLayout {
        id: managerColumn
        x: 14
        y: 14
        width: parent.width - 28
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 9
            TextField {
                id: presetNameInput
                ValoraInputPulse { field: presetNameInput }
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredHeight: 36
                objectName: "preset-name"
                placeholderText: qsTr("Preset name")
                Accessible.name: placeholderText
                maximumLength: 64
                leftPadding: 12
                color: ValoraTheme.text
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeBody
                placeholderTextColor: ValoraTheme.textMuted
                selectionColor: ValoraTheme.accent
                selectedTextColor: ValoraTheme.accentInk
                background: Rectangle {
                    color: ValoraTheme.surfaceDeep
                    radius: ValoraTheme.radiusSmall
                    border.color: presetNameInput.activeFocus ? ValoraTheme.accent : ValoraTheme.borderStrong
                }
                onTextChanged: root.presetName = text
                onAccepted: if (save.enabled) save.triggered()
            }
            ValoraActionButton {
                id: save
                objectName: "save-theme"
                icon: "bookmark_add"
                label: root.confirmation === "replace" ? qsTr("Replace preset") : qsTr("Save current")
                emphasized: true
                enabled: !ValoraThemePresets.busy && root.presetName.trim().length > 0
                onTriggered: {
                    if (root.existing && root.confirmation !== "replace") {
                        root.confirmation = "replace"
                        return
                    }
                    root.confirmation = ""
                    ValoraThemePresets.savePreset(root.currentPreset())
                }
            }
        }

        Flow {
            Layout.fillWidth: true
            spacing: 8

            ValoraActionButton {
                icon: "file_open"
                label: qsTr("Import")
                enabled: !ValoraThemePresets.busy
                onTriggered: ValoraDialogs.show(importDialog, "settings")
            }
            ValoraActionButton {
                icon: "ios_share"
                label: qsTr("Export selected")
                enabled: !ValoraThemePresets.busy && !!root.activePreset
                onTriggered: root.exportActive()
            }
            ValoraActionButton {
                visible: root.activeIsUser
                enabled: !ValoraThemePresets.busy
                icon: "delete"
                destructive: true
                label: root.confirmation === "remove" ? qsTr("Confirm removal") : qsTr("Remove")
                onTriggered: {
                    if (root.confirmation !== "remove") {
                        root.confirmation = "remove"
                        return
                    }
                    root.confirmation = ""
                    ValoraThemePresets.removePreset(root.activePreset.id)
                }
            }
        }

        Text {
            Layout.fillWidth: true
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: ValoraTheme.typeClock
            textFormat: Text.PlainText
            color: ValoraTheme.textMuted
            wrapMode: Text.Wrap
            text: root.confirmation === "remove" ? qsTr("Remove %1 from your library?").arg(root.activePreset.name)
                : root.confirmation === "replace" ? qsTr("This name already exists. Confirm to replace the saved palette.")
                : ValoraThemePresets.statusMessage || qsTr("%1 custom").arg(root.userPresetCount)
        }
    }
}
