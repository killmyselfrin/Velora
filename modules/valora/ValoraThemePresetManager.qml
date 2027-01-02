pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Dialogs
import QtQuick.Layouts
import QtQuick.Controls

import qs.modules.valora.config
import qs.modules.valora.services
import "config/ThemeDesign.js" as ThemeDesign
import "ValoraColor.js" as ColorUtils

ValoraSurface {
    id: root
    objectName: "theme-preset-manager"

    property string presetName: ""
    property string confirmation: ""
    readonly property string wantedId: "user-" + root.slug(presetName)
    readonly property bool existing: ValoraThemeLibrary.userPresets.some(item => item.id === root.wantedId)
    onPresetNameChanged: confirmation = ""
    onActivePresetChanged: confirmation = ""
    function focusName(): void { presetNameInput.forceActiveFocus() }
    property var pendingExportPreset: null
    property string outputName: ""
    property real scrollY: 0
    property real viewportOffset: 0
    property real viewportHeight: 0
    // Draft-only edits: no theme/config changes until save succeeds.
    property var draftPalette: null
    property var draftAppearance: null
    readonly property bool composing: draftPalette !== null && draftAppearance !== null
    property string draftToken: "accent"

    function startDesign(): void {
        const base = ValoraTheme.presetFor(ValoraConfig.themePreset)
        root.draftPalette = Object.assign({}, base)
        root.draftAppearance = ThemeDesign.fromStyle(ValoraConfig.style, ValoraConfig.defaultStyle())
        root.draftToken = "accent"
        root.confirmation = ""
    }
    function cancelDesign(): void {
        root.draftPalette = null
        root.draftAppearance = null
        root.confirmation = ""
    }
    function editColor(token: string, value: string): void {
        if (!root.composing || !ValoraThemeLibrary.requiredTokens.includes(token) || !ValoraThemeLibrary.isColor(value)) return
        root.draftPalette = Object.assign({}, root.draftPalette, { [token]: value.toLowerCase() })
        root.confirmation = ""
    }
    function editAppearance(key: string, value): void {
        root.editAppearanceGroup({[key]: value})
    }
    function editAppearanceGroup(values): void {
        if (!root.composing) return
        const next = ThemeDesign.validated(Object.assign({}, root.draftAppearance, values))
        if (!next) return
        root.draftAppearance = next
        root.confirmation = ""
    }
    function setMaterial(mode: string): void {
        root.editAppearanceGroup({ frostedWallpaper: mode !== "off", liquidGlass: !["off", "blur"].includes(mode),
            glassFinish: ["satin", "grain", "prism"].includes(mode) ? mode : "clear" })
    }
    function designMaterial(): string {
        if (!root.draftAppearance?.frostedWallpaper) return "off"
        return root.draftAppearance.liquidGlass ? root.draftAppearance.glassFinish : "blur"
    }
    function designPreset(): var {
        const name = root.presetName.trim()
        const preset = Object.assign({}, root.draftPalette, {
            id: root.wantedId, name: name, description: qsTr("Fixed Valora design"),
            tone: root.draftPalette.dark ? qsTr("Custom · Dark") : qsTr("Custom · Light"),
            source: "user", appearance: root.draftAppearance
        })
        // Never leak properties from the original catalog entry.
        return ValoraThemeLibrary.sanitizePreset(preset)
    }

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
            if (operation === "save") root.cancelDesign()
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

        ValoraActionButton {
            Layout.fillWidth: true
            objectName: "theme-design-toggle"
            label: root.composing ? qsTr("Discard draft") : qsTr("Create a fixed design")
            icon: root.composing ? "close" : "design_services"
            selected: root.composing
            enabled: !ValoraThemePresets.busy
            onTriggered: root.composing ? root.cancelDesign() : root.startDesign()
        }
        Loader {
            id: designLoader
            Layout.fillWidth: true
            active: root.composing
            enabled: !ValoraThemePresets.busy
            visible: active
            sourceComponent: designEditor
        }
        GridLayout {
            Layout.fillWidth: true
            columns: managerColumn.width < 300 ? 1 : 2
            columnSpacing: 9
            rowSpacing: 7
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
                enabled: !ValoraThemePresets.busy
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
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                label: root.confirmation === "replace" ? qsTr("Replace preset") : root.composing ? qsTr("Save and apply design") : qsTr("Save current")
                emphasized: true
                enabled: !ValoraThemePresets.busy && root.presetName.trim().length > 0
                    && (!root.composing || designLoader.item?.colorValid === true)
                onTriggered: {
                    if (root.existing && root.confirmation !== "replace") {
                        root.confirmation = "replace"
                        return
                    }
                    root.confirmation = ""
                    const preset = root.composing ? root.designPreset() : root.currentPreset()
                    if (preset) ValoraThemePresets.savePreset(preset)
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

    Component {
        id: designEditor
        ColumnLayout {
            id: editor
            spacing: 9
            readonly property var samplePalette: root.draftPalette ?? root.activePreset
            readonly property bool colorValid: hexInput.acceptableInput
            // Keep stable serialization keys separate from translated role names.
            readonly property var roles: ({
                background: qsTr("Background"),
                backgroundElevated: qsTr("Overlay background"),
                surface: qsTr("Surface"),
                surfaceRaised: qsTr("Raised surface"),
                surfaceDeep: qsTr("Inset surface"),
                surfaceSubtle: qsTr("Subtle surface"),
                surfaceHover: qsTr("Hover fill"),
                surfacePressed: qsTr("Pressed fill"),
                border: qsTr("Outline"),
                borderStrong: qsTr("Strong outline"),
                borderFaint: qsTr("Soft outline"),
                highlight: qsTr("Highlight"),
                text: qsTr("Main text"),
                textMuted: qsTr("Secondary text"),
                textFaint: qsTr("Hint text"),
                accent: qsTr("Main accent"),
                accentSecondary: qsTr("Second accent"),
                accentBlue: qsTr("Cool accent"),
                success: qsTr("Success"),
                warning: qsTr("Warning"),
                critical: qsTr("Critical alert"),
                info: qsTr("Information")
            })
            readonly property var style: root.draftAppearance ?? ValoraConfig.defaultStyle()
            readonly property string family: style.interfaceFont || "Sans Serif"
            readonly property var modes: ["off", "blur", "clear", "satin", "grain", "prism"]
            readonly property color ink: samplePalette.text
            readonly property color panelColor: samplePalette.surfaceRaised

            Text {
                Layout.fillWidth: true
                text: qsTr("Preview a fixed design. Saving or choosing it stops wallpaper color updates and replaces manual color overrides. Other settings, including motion, are preserved.")
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeClock
                wrapMode: Text.Wrap
                color: ValoraTheme.textMuted
            }
            Rectangle {
                id: preview
                objectName: "theme-design-preview"
                Layout.fillWidth: true
                Layout.preferredHeight: editor.width < 340 ? 196 : 226
                color: editor.samplePalette.background
                radius: ValoraTheme.radiusHero * editor.style.radiusScale
                border.color: editor.samplePalette.borderStrong
                clip: true
                readonly property real previewTop: root.viewportOffset + managerColumn.y + designLoader.y + preview.y
                readonly property bool inViewport: root.visible && root.viewportHeight > 0
                    && previewTop + height > root.scrollY && previewTop < root.scrollY + root.viewportHeight
                Rectangle {
                    id: pane
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: 9
                    width: Math.min(parent.width - 22, 510)
                    height: parent.height - 56
                    radius: Math.max(4, ValoraTheme.radiusLarge * editor.style.radiusScale)
                    color: lens.item?.ready ? "transparent" : editor.panelColor
                    opacity: editor.style.glassOpacity
                    border.width: Math.max(1, Math.round(editor.style.borderStrength))
                    border.color: editor.samplePalette.borderStrong
                    Loader {
                        id: lens
                        anchors.fill: parent
                        active: preview.inViewport && root.designMaterial() !== "off"
                        sourceComponent: ValoraGlassBackdrop {
                            transientPanel: true
                            outputName: root.outputName
                            paneRadius: pane.radius
                            viewport: Qt.size(preview.width, preview.height)
                            offset: Qt.point(pane.x, pane.y)
                            styleOverride: editor.style
                            backdropTone: editor.samplePalette.backgroundElevated
                            backdropAccent: editor.samplePalette.accent
                            backdropDeep: editor.samplePalette.surfaceDeep
                        }
                    }
                    Rectangle {
                        anchors.fill: parent
                        visible: !!lens.item?.ready
                        radius: pane.radius
                        color: Qt.alpha(editor.panelColor, 0.22)
                        border.width: pane.border.width
                        border.color: pane.border.color
                    }
                }
                // A small miniature of Valora's signature pods and settings panel.
                // Preview colors are draft-only and the bounded wallpaper lens remains
                // the same real material path; no second desktop capture.
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: 8
                    spacing: 6
                    Repeater {
                        model: ["apps", "search", "tune"]
                        delegate: Rectangle {
                            required property int index
                            required property string modelData
                            width: index === 1 ? 64 : 36
                            height: 22
                            radius: Math.min(11, ValoraTheme.radiusHero * editor.style.radiusScale)
                            color: editor.panelColor
                            border.color: editor.samplePalette.borderStrong
                            ValoraIcon {
                                anchors.centerIn: parent
                                text: parent.modelData
                                iconSize: 13
                                color: index === 1 ? editor.samplePalette.accent : editor.samplePalette.textMuted
                            }
                        }
                    }
                }
                ColumnLayout {
                    anchors.fill: pane
                    anchors.margins: Math.max(8, 12 * editor.style.densityScale)
                    spacing: 6 * editor.style.densityScale
                    RowLayout {
                        Layout.fillWidth: true
                        Rectangle {
                            Layout.preferredWidth: 30
                            Layout.preferredHeight: 30
                            radius: Math.max(4, ValoraTheme.radius * editor.style.radiusScale)
                            color: Qt.alpha(editor.samplePalette.accent, 0.18)
                            ValoraIcon { anchors.centerIn: parent; text: "palette"; iconSize: 18; color: editor.samplePalette.accent }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Text {
                                Layout.fillWidth: true
                                text: "Éther · Aa Аа 0123"
                                elide: Text.ElideRight
                                color: editor.ink
                                font.family: editor.family
                                font.pixelSize: 15 * editor.style.densityScale
                                font.weight: Font.DemiBold
                            }
                            Text {
                                Layout.fillWidth: true
                                text: qsTr("Text and accent sample")
                                elide: Text.ElideRight
                                color: editor.samplePalette.textMuted
                                font.family: editor.family
                                font.pixelSize: 11 * editor.style.densityScale
                            }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 6
                        Repeater {
                            model: ["dashboard", "wallpaper", "notifications"]
                            delegate: Rectangle {
                                required property int index
                                required property string modelData
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.preferredWidth: 1
                                radius: Math.max(4, ValoraTheme.radius * editor.style.radiusScale)
                                color: index === 0 ? Qt.alpha(editor.samplePalette.accent, Math.min(0.46, 0.16 * editor.style.accentStrength)) : editor.samplePalette.surfaceDeep
                                border.color: index === 0 ? Qt.alpha(editor.samplePalette.accent, 0.5) : editor.samplePalette.border
                                ValoraIcon {
                                    anchors.centerIn: parent
                                    text: parent.modelData
                                    iconSize: 18
                                    color: index === 0 ? editor.samplePalette.accent : editor.samplePalette.textMuted
                                }
                            }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Rectangle {
                            Layout.preferredWidth: Math.min(68, preview.width * 0.24)
                            Layout.preferredHeight: 14 * editor.style.densityScale
                            radius: Math.max(4, 7 * editor.style.radiusScale)
                            color: editor.samplePalette.accent
                        }
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 4 * editor.style.densityScale
                            radius: height / 2
                            color: Qt.alpha(editor.samplePalette.accent, 0.25)
                            Rectangle {
                                width: parent.width * 0.58
                                height: parent.height
                                radius: parent.radius
                                color: editor.samplePalette.accent
                            }
                        }
                    }
                    Text {
                        Layout.fillWidth: true
                        text: qsTr("Contrast %1:1").arg(ColorUtils.contrastRatio(editor.ink, editor.panelColor).toFixed(1))
                        color: ColorUtils.contrastRatio(editor.ink, editor.panelColor) < 4.5 ? editor.samplePalette.warning : editor.ink
                        font.family: editor.family
                        font.pixelSize: 11 * editor.style.densityScale
                    }
                }
            }
            Text {
                Layout.fillWidth: true
                text: qsTr("The glass preview uses a bounded wallpaper sample and a matte fallback. Contrast estimates solid token colors; the desktop is unchanged until applying.")
                color: ValoraTheme.textMuted
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeClock
                wrapMode: Text.Wrap
            }
            GridLayout {
                Layout.fillWidth: true
                columns: editor.width < 330 ? 1 : 2
                columnSpacing: 8
                rowSpacing: 6
                Text {
                    text: qsTr("Palette token")
                    color: ValoraTheme.text
                    font.family: ValoraTheme.interfaceFont
                }
                ValoraSettingsChoice {
                    id: tokenChoice
                    objectName: "theme-design-token"
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    model: ValoraThemeLibrary.requiredTokens.map(token => ({
                        label: editor.roles[token] ?? token, value: token, color: String(editor.samplePalette[token])
                    }))
                    currentIndex: model.findIndex(option => option.value === root.draftToken)
                    Accessible.name: qsTr("Palette token")
                    onActivated: index => root.draftToken = model[index].value
                }
                TextField {
                    id: hexInput
                    ValoraInputPulse { field: hexInput }
                    color: ValoraTheme.text
                    font.family: ValoraTheme.interfaceFont
                    selectionColor: ValoraTheme.accent
                    selectedTextColor: ValoraTheme.accentInk
                    background: Rectangle {
                        color: ValoraTheme.surfaceDeep
                        radius: ValoraTheme.radiusSmall
                        border.color: !hexInput.acceptableInput ? ValoraTheme.critical
                            : hexInput.activeFocus ? ValoraTheme.accent : ValoraTheme.borderStrong
                    }
                    objectName: "theme-design-color"
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    maximumLength: 9
                    text: String(editor.samplePalette[root.draftToken])
                    Accessible.name: qsTr("Hex color")
                    validator: RegularExpressionValidator { regularExpression: /^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/ }
                    // A valid edit already belongs to the draft, even when
                    // the next action is Save or selecting a different role.
                    onTextEdited: if (acceptableInput) root.editColor(root.draftToken, text)
                    onAccepted: focus = false
                    // A role change must replace unsaved text, even after editing.
                    Connections {
                        target: root
                        function onDraftTokenChanged() { hexInput.text = String(editor.samplePalette[root.draftToken]) }
                    }
                }
                Text {
                    Layout.fillWidth: true
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: ValoraTheme.typeClock
                    wrapMode: Text.Wrap
                    color: editor.colorValid ? ValoraTheme.textMuted : ValoraTheme.critical
                    text: editor.colorValid ? qsTr("Previewing draft color") : qsTr("Enter #RRGGBB or #AARRGGBB")
                }
            }
            ValoraActionButton {
                Layout.fillWidth: true
                label: editor.samplePalette.dark ? qsTr("Dark") : qsTr("Light")
                icon: editor.samplePalette.dark ? "dark_mode" : "light_mode"
                onTriggered: {
                    root.draftPalette = Object.assign({}, root.draftPalette, {dark: !editor.samplePalette.dark})
                    root.confirmation = ""
                }
            }
            Text {
                Layout.fillWidth: true
                text: qsTr("Interface font family")
                color: ValoraTheme.text
                font.family: ValoraTheme.interfaceFont
            }
            TextField {
                id: draftFont
                ValoraInputPulse { field: draftFont }
                objectName: "theme-design-font"
                color: ValoraTheme.text
                placeholderTextColor: ValoraTheme.textMuted
                font.family: ValoraTheme.interfaceFont
                selectionColor: ValoraTheme.accent
                selectedTextColor: ValoraTheme.accentInk
                background: Rectangle {
                    color: ValoraTheme.surfaceDeep
                    radius: ValoraTheme.radiusSmall
                    border.color: draftFont.activeFocus ? ValoraTheme.accent : ValoraTheme.borderStrong
                }
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: editor.style.interfaceFont
                placeholderText: "Sans Serif"
                maximumLength: 128
                Accessible.name: qsTr("Interface font family")
                validator: RegularExpressionValidator { regularExpression: /^[^\\\/:\x00-\x1f\x7f]*$/ }
                onTextEdited: if (acceptableInput) root.editAppearance("interfaceFont", text)
            }
            Text {
                Layout.fillWidth: true
                text: qsTr("Material finish")
                color: ValoraTheme.text
                font.family: ValoraTheme.interfaceFont
            }
            GridLayout {
                Layout.fillWidth: true
                columns: editor.width < 330 ? 2 : 3
                uniformCellWidths: true
                rowSpacing: 6
                columnSpacing: 6
                Repeater {
                    model: [qsTr("Solid"), qsTr("Frosted"), qsTr("Liquid glass"), qsTr("Satin"), qsTr("Sand"), qsTr("Prism")]
                    delegate: ValoraActionButton {
                        required property int index
                        required property string modelData
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        objectName: "theme-design-material-" + editor.modes[index]
                        label: modelData
                        icon: ["layers", "blur_on", "water_drop", "texture", "grain", "change_history"][index]
                        selected: root.designMaterial() === editor.modes[index]
                        onTriggered: root.setMaterial(editor.modes[index])
                    }
                }
            }
            Repeater {
                model: [
                    {key: "radiusScale", title: qsTr("Corner radius")},
                    {key: "densityScale", title: qsTr("Interface density")},
                    {key: "glassOpacity", title: qsTr("Glass opacity")},
                    {key: "borderStrength", title: qsTr("Border strength")},
                    {key: "glassBlur", title: qsTr("Glass blur")},
                    {key: "glassDepth", title: qsTr("Refraction depth")},
                    {key: "glassTint", title: qsTr("Tint strength")},
                    {key: "glassGloss", title: qsTr("Glass gloss")},
                    {key: "glassGrain", title: qsTr("Grain strength")},
                    {key: "accentStrength", title: qsTr("Accent strength")}
                ]
                delegate: RowLayout {
                    id: styleRow
                    required property var modelData
                    Layout.fillWidth: true
                    visible: !modelData.key.startsWith("glass") || modelData.key === "glassOpacity" || root.designMaterial() !== "off"
                    Text {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: styleRow.modelData.title
                        color: ValoraTheme.text
                        wrapMode: Text.Wrap
                        font.family: ValoraTheme.interfaceFont
                        font.pixelSize: ValoraTheme.typeClock
                    }
                    ValoraSlider {
                        objectName: "theme-design-" + styleRow.modelData.key
                        Accessible.name: styleRow.modelData.title
                        Layout.preferredWidth: Math.min(130, editor.width * 0.44)
                        Layout.minimumWidth: 40
                        from: ThemeDesign.ranges[styleRow.modelData.key][0]
                        to: ThemeDesign.ranges[styleRow.modelData.key][1]
                        value: editor.style[styleRow.modelData.key]
                        onMoved: next => root.editAppearance(styleRow.modelData.key, next)
                    }
                    Text {
                        Layout.preferredWidth: 39
                        horizontalAlignment: Text.AlignRight
                        text: Number(editor.style[styleRow.modelData.key]).toFixed(2)
                        color: ValoraTheme.accent
                        font.family: ValoraTheme.interfaceFont
                        font.pixelSize: ValoraTheme.typeClock
                    }
                }
            }
            ValoraActionButton {
                Layout.fillWidth: true
                label: editor.style.sheenEnabled ? qsTr("Surface sheen on") : qsTr("Surface sheen off")
                selected: editor.style.sheenEnabled
                icon: "auto_awesome"
                onTriggered: root.editAppearance("sheenEnabled", !editor.style.sheenEnabled)
            }
            Text {
                Layout.fillWidth: true
                text: qsTr("Qt and GTK styling is optional: open Applications in Appearance to export Qt colors or launch supported apps with a GTK theme. A fixed design never edits application files.")
                color: ValoraTheme.textMuted
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeClock
                wrapMode: Text.Wrap
            }
        }
    }
}
