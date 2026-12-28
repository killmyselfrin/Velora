pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Dialogs
import QtQuick.Layouts
import "ValoraColor.js" as ColorUtils
import qs.modules.valora.config
import qs.modules.valora.services

Item {
    id: root
    property string preview: ""
    readonly property string selectedMode: preview && hasBothSchemes ? preview : ValoraTheme.dark ? "dark" : "light"
    readonly property var schemes: ValoraConfig.wallpaperAdaptivePalette ?? ({})
    readonly property bool hasBothSchemes: ValoraConfig.wallpaperAdaptiveTheme
        && !!schemes.dark?.primary && !!schemes.dark?.surface && !!schemes.light?.primary && !!schemes.light?.surface
    property string selectedRole: "primary"
    property alias roleFilter: search.text
    property int groupIndex: 0
    readonly property bool searching: roleFilter.trim().length > 0
    readonly property var activeRoles: searching
        ? filteredRoles(groups.reduce((roles, group) => roles.concat(group.roles), [])) : groups[groupIndex].roles
    readonly property var names: ({
        primary: qsTr("Main accent"),
        on_primary: qsTr("Text on accent"),
        primary_container: qsTr("Accent surface"),
        on_primary_container: qsTr("Text on accent surface"),
        secondary: qsTr("Second accent"),
        on_secondary: qsTr("Text on second accent"),
        secondary_container: qsTr("Secondary surface"),
        on_secondary_container: qsTr("Text on secondary surface"),
        tertiary: qsTr("Third accent"),
        on_tertiary: qsTr("Text on third accent"),
        tertiary_container: qsTr("Tertiary surface"),
        on_tertiary_container: qsTr("Text on tertiary surface"),
        background: qsTr("Background"),
        on_background: qsTr("Text on background"),
        surface: qsTr("Surface"),
        on_surface: qsTr("Text on surface"),
        surface_variant: qsTr("Alternate surface"),
        on_surface_variant: qsTr("Secondary text"),
        surface_dim: qsTr("Dim surface"),
        surface_bright: qsTr("Bright surface"),
        surface_container_lowest: qsTr("Base layer"),
        surface_container_low: qsTr("Low layer"),
        surface_container: qsTr("Middle layer"),
        surface_container_high: qsTr("High layer"),
        surface_container_highest: qsTr("Top layer"),
        error: qsTr("Error"),
        on_error: qsTr("Text on error"),
        error_container: qsTr("Error surface"),
        on_error_container: qsTr("Text on error surface"),
        outline: qsTr("Outline"),
        outline_variant: qsTr("Soft outline"),
        inverse_surface: qsTr("Inverted surface"),
        inverse_on_surface: qsTr("Inverted text"),
        inverse_primary: qsTr("Inverted accent"),
        scrim: qsTr("Dimming layer"),
        shadow: qsTr("Shadow"),
        surface_tint: qsTr("Surface tint"),
        primary_fixed: qsTr("Fixed first accent"),
        primary_fixed_dim: qsTr("Dim fixed first accent"),
        on_primary_fixed: qsTr("Text on fixed first accent"),
        on_primary_fixed_variant: qsTr("Muted text on first accent"),
        secondary_fixed: qsTr("Fixed second accent"),
        secondary_fixed_dim: qsTr("Dim fixed second accent"),
        on_secondary_fixed: qsTr("Text on fixed second accent"),
        on_secondary_fixed_variant: qsTr("Muted text on second accent"),
        tertiary_fixed: qsTr("Fixed third accent"),
        tertiary_fixed_dim: qsTr("Dim fixed third accent"),
        on_tertiary_fixed: qsTr("Text on fixed third accent"),
        on_tertiary_fixed_variant: qsTr("Muted text on third accent")
    })
    readonly property var pairBases: ["primary", "secondary", "tertiary", "surface", "error"]
    readonly property string fillRole: pairBases[groupIndex]
    readonly property color sampleFill: colorFor(fillRole)
    readonly property color sampleText: colorFor("on_" + fillRole)
    readonly property real contrast: ColorUtils.contrastRatio(sampleText, sampleFill)
    property bool confirmReset: false
    onOverridesChanged: confirmReset = false

    function edit(role: string): void {
        root.selectedRole = role
        picker.selectedColor = root.colorFor(role)
        ValoraSettingsRouter.showDialog(picker)
    }

    function reveal(item): void {
        if (!item) return
        const pos = item.mapToItem(page, 0, 0).y + page.y
        if (pos < scroller.contentY) scroller.contentY = Math.max(0, pos - 4)
        else if (pos + item.height > scroller.contentY + scroller.height)
            scroller.contentY = Math.max(0, pos + item.height - scroller.height + 8)
    }

    readonly property var groups: [
        { title: qsTr("Primary"), roles: ["primary", "on_primary", "primary_container", "on_primary_container", "primary_fixed", "primary_fixed_dim", "on_primary_fixed", "on_primary_fixed_variant"] },
        { title: qsTr("Secondary"), roles: ["secondary", "on_secondary", "secondary_container", "on_secondary_container", "secondary_fixed", "secondary_fixed_dim", "on_secondary_fixed", "on_secondary_fixed_variant"] },
        { title: qsTr("Tertiary"), roles: ["tertiary", "on_tertiary", "tertiary_container", "on_tertiary_container", "tertiary_fixed", "tertiary_fixed_dim", "on_tertiary_fixed", "on_tertiary_fixed_variant"] },
        { title: qsTr("Surfaces"), roles: ["background", "on_background", "surface", "on_surface", "surface_variant", "on_surface_variant", "surface_dim", "surface_bright", "surface_container_lowest", "surface_container_low", "surface_container", "surface_container_high", "surface_container_highest"] },
        { title: qsTr("Status & borders"), roles: ["error", "on_error", "error_container", "on_error_container", "outline", "outline_variant", "inverse_surface", "inverse_on_surface", "inverse_primary", "scrim", "shadow", "surface_tint"] }
    ]

    readonly property var overrides: ValoraConfig.style.materialOverrides ?? ({})
    readonly property int overrideCount: Object.keys(root.overrides).length

    function focusSource(): void {
        scroller.contentY = 0
        adaptiveSwitch.forceActiveFocus()
    }

    function filteredRoles(roles: var): var {
        const query = root.roleFilter.trim().toLowerCase().replace(/_/g, " ")
        return query.length === 0
            ? roles
            : roles.filter(role => role.replace(/_/g, " ").includes(query)
                || (root.names[role] ?? "").toLowerCase().includes(query)
                || (query.startsWith("#") && String(root.colorFor(role)).toLowerCase().startsWith(query)))
    }
    function colorFor(role: string): color {
        const manual = root.overrides[role]
        if (manual) return manual
        const palette = ValoraConfig.wallpaperAdaptivePalette
        const modePalette = palette && palette[root.selectedMode] ? palette[root.selectedMode] : ({})
        if (ValoraConfig.wallpaperAdaptiveTheme && modePalette.primary && modePalette.surface && modePalette[role])
            return modePalette[role]
        // Use the same fallback as the shell when a generated role is absent.
        const token = role.replace(/_([a-z])/g, (_, letter) => letter.toUpperCase())
        const aliases = {
            primary: "accent", on_primary: "onAccent", secondary: "accentSecondary",
            on_secondary: "onAccentSecondary", tertiary: "accentBlue", on_tertiary: "onAccentBlue",
            on_surface: "text", on_surface_variant: "textMuted", surface_variant: "surfaceSubtle",
            outline: "borderStrong", outline_variant: "borderFaint", surface_tint: "accent",
            shadow: "surfaceDeep", scrim: "surfaceDeep"
        }
        return ValoraTheme[aliases[role] ?? token] ?? ValoraTheme.text
    }
    function writeOverrides(next): void {
        const style = Object.assign({}, ValoraConfig.style, { materialOverrides: next })
        ValoraConfig.style = ValoraConfig.sanitizeStyle(style)
    }
    function setRoleColor(role: string, value: string): void {
        const hex = String(value ?? "")
        if (!/^#[0-9a-fA-F]{6}$/.test(hex)) return
        const next = Object.assign({}, root.overrides)
        next[role] = hex.toLowerCase()
        root.writeOverrides(next)
    }
    function clearRoleColor(role: string): void {
        const next = Object.assign({}, root.overrides)
        delete next[role]
        root.writeOverrides(next)
    }

    ColorDialog {
        id: picker
        title: qsTr("Edit Material You color")
        onAccepted: root.setRoleColor(root.selectedRole, selectedColor.toString())
    }

    Flickable {
        id: scroller
        anchors.fill: parent
        contentWidth: width
        contentHeight: page.implicitHeight + 28
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Controls.ScrollBar.vertical: Controls.ScrollBar { policy: Controls.ScrollBar.AsNeeded }

        ColumnLayout {
            id: page
            width: ValoraTheme.settingsWidth(scroller.width)
            x: (scroller.width - width) / 2
            y: 10
            spacing: ValoraTheme.spacing

            ValoraSurface {
                Layout.fillWidth: true
                surfaceRadius: ValoraTheme.radiusLarge
                idleColor: ValoraTheme.surfaceDeep
                border.color: adaptiveSwitch.activeFocus ? ValoraTheme.accent : ValoraTheme.borderFaint
                showSheen: false
                implicitHeight: sourcePanel.implicitHeight + 22

                ColumnLayout {
                    id: sourcePanel
                    width: parent.width - 28
                    anchors.centerIn: parent
                    spacing: 6
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: ValoraTheme.spacing
                        ValoraIcon {
                            text: "wallpaper"
                            color: ValoraTheme.accent
                            iconSize: 20
                        }
                        Text {
                            id: sourceTitle
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            text: qsTr("Wallpaper adaptive theme")
                            color: ValoraTheme.text
                            font.family: ValoraTheme.interfaceFont
                            font.pixelSize: ValoraTheme.typeBody + 1
                            font.weight: Font.DemiBold
                            wrapMode: Text.Wrap
                        }
                        Text {
                            visible: sourcePanel.width > 385
                            text: qsTr("MATUGEN")
                            color: adaptiveSwitch.checked ? ValoraTheme.accent : ValoraTheme.textMuted
                            font.family: ValoraTheme.interfaceFont
                            font.letterSpacing: 0.6
                            font.pixelSize: ValoraTheme.typeLabel
                            font.weight: Font.DemiBold
                        }
                        ValoraSwitch {
                            id: adaptiveSwitch
                            objectName: "matugen-switch"
                            checked: ValoraConfig.wallpaperAdaptiveTheme
                            Accessible.role: Accessible.CheckBox
                            Accessible.name: sourceTitle.text
                            Accessible.checked: checked
                            Accessible.onPressAction: toggled(!checked)
                            onToggled: value => {
                                root.preview = ""
                                ValoraConfig.wallpaperAdaptiveTheme = value
                            }
                        }
                    }
                    ValoraShellColors {
                        embedded: true
                        showSwatches: false
                        Layout.fillWidth: true
                    }
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: page.width < 404 ? 1 : 2
                columnSpacing: 12
                rowSpacing: 6
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Text {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: qsTr("Semantic color roles")
                        color: ValoraTheme.text
                        wrapMode: Text.Wrap
                        font.family: ValoraTheme.interfaceFont
                        font.pixelSize: ValoraTheme.typeBody + 1
                        font.weight: Font.DemiBold
                    }
                    Text {
                        visible: root.overrideCount > 0
                        text: qsTr("%1 custom").arg(root.overrideCount)
                        color: ValoraTheme.textMuted
                        font.family: ValoraTheme.interfaceFont
                        font.pixelSize: ValoraTheme.typeClock
                    }
                }

                ValoraSettingsTabs {
                    Layout.preferredWidth: Math.min(page.width, 212)
                    visible: root.hasBothSchemes
                    labels: [qsTr("Dark"), qsTr("Light")]
                    Accessible.name: qsTr("Live preview")
                    currentIndex: root.selectedMode === "dark" ? 0 : 1
                    onChosen: index => root.preview = index === 0 ? "dark" : "light"
                }
            }

            // Select a color group directly from its foreground/background pair.
            // These are static swatches, not five instances of the shell.
            GridLayout {
                Layout.fillWidth: true
                columnSpacing: 6
                rowSpacing: 6
                columns: page.width < 480 ? 3 : root.groups.length
                uniformCellWidths: true
                Repeater {
                    id: groupButtons
                    model: root.groups
                    delegate: Controls.AbstractButton {
                        id: group
                        required property int index
                        required property var modelData
                        readonly property color fill: root.colorFor(root.pairBases[index])
                        readonly property color ink: ColorUtils.accessibleForeground(fill, root.colorFor("on_" + root.pairBases[index]))
                        readonly property bool chosen: !root.searching && root.groupIndex === index
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        implicitHeight: 65
                        hoverEnabled: true
                        text: modelData.title
                        Accessible.role: Accessible.RadioButton
                        Accessible.checked: chosen
                        Accessible.name: text
                        objectName: "group-" + root.pairBases[index]
                        KeyNavigation.left: groupButtons.itemAt(index - 1)
                        KeyNavigation.right: groupButtons.itemAt(index + 1)
                        onActiveFocusChanged: if (activeFocus) root.reveal(group)
                        onClicked: {
                            root.groupIndex = index
                            search.clear()
                        }
                        Controls.ToolTip.visible: hovered && groupTitle.truncated
                        Controls.ToolTip.text: text
                        Controls.ToolTip.delay: 450
                        background: Rectangle {
                            color: group.fill
                            radius: ValoraTheme.radius
                            border.width: group.activeFocus || group.chosen ? 2 : 1
                            border.color: group.activeFocus || group.chosen ? group.ink : ValoraTheme.borderFaint
                        }
                        contentItem: ColumnLayout {
                            spacing: 0
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.leftMargin: 10
                                Layout.rightMargin: 8
                                Text {
                                    Layout.fillWidth: true
                                    text: "Aa"
                                    color: group.ink
                                    font.family: ValoraTheme.interfaceFont
                                    font.pixelSize: ValoraTheme.typeTitle + 1
                                    font.weight: Font.DemiBold
                                }
                                ValoraIcon {
                                    text: group.chosen ? "check" : "arrow_forward"
                                    visible: group.chosen || group.hovered || group.activeFocus
                                    iconSize: 16
                                    color: group.ink
                                }
                            }
                            Text {
                                id: groupTitle
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                Layout.leftMargin: 10
                                Layout.rightMargin: 6
                                Layout.bottomMargin: 6
                                text: group.index === 4 && group.width < 164 ? qsTr("Status") : group.text
                                font.family: ValoraTheme.interfaceFont
                                font.pixelSize: ValoraTheme.typeClock
                                font.weight: Font.Medium
                                elide: Text.ElideRight
                                color: group.ink
                            }
                        }
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                visible: !root.searching
                text: root.contrast < 4.5
                    ? qsTr("Contrast %1 · Valora adjusted the preview text for readability.").arg(root.contrast.toFixed(2))
                    : qsTr("%1 · Text contrast %2 to 1").arg(root.groups[root.groupIndex].title).arg(root.contrast.toFixed(2))
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeClock
                color: ValoraTheme.textMuted
                wrapMode: Text.Wrap
            }

            GridLayout {
                Layout.fillWidth: true
                columns: page.width < 430 ? 1 : 2
                columnSpacing: 8
                rowSpacing: 6
                ValoraSettingsFilter {
                    id: search
                    objectName: "color-search"
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    placeholderText: qsTr("Search roles or HEX colors")
                    onActiveFocusChanged: if (activeFocus) root.reveal(search)
                    Keys.onDownPressed: if (roleList.count) roleList.itemAt(0).forceActiveFocus()
                    onAccepted: if (root.activeRoles.length) root.edit(root.activeRoles[0])
                }
                ValoraSettingsAction {
                    visible: root.overrideCount > 0
                    label: root.confirmReset ? qsTr("Confirm reset") : qsTr("Reset overrides")
                    icon: "restart_alt"
                    destructive: root.confirmReset
                    onActiveFocusChanged: if (!activeFocus) root.confirmReset = false
                    onTriggered: {
                        if (root.confirmReset) root.writeOverrides({})
                        else root.confirmReset = true
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                visible: root.activeRoles.length === 0
                text: qsTr("No results")
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeBody
                color: ValoraTheme.textMuted
                horizontalAlignment: Text.AlignHCenter
            }

            GridLayout {
                id: grid
                Layout.fillWidth: true
                columns: page.width < 592 ? 1 : page.width < 958 ? 2 : 3
                uniformCellWidths: true
                columnSpacing: 8
                rowSpacing: 6
                Repeater {
                    id: roleList
                    model: root.activeRoles
                    delegate: Controls.AbstractButton {
                        id: role
                        required property int index
                        required property string modelData
                        readonly property color tone: root.colorFor(modelData)
                        readonly property bool custom: !!root.overrides[modelData]
                        readonly property string hex: "#" + String(tone).slice(-6).toUpperCase()
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        implicitHeight: roleName.lineCount > 1 ? 66 : 55
                        text: root.names[modelData] ?? modelData
                        hoverEnabled: true
                        objectName: "color-" + modelData
                        Accessible.name: qsTr("Edit") + " " + text
                        Accessible.description: hex
                        Keys.onReturnPressed: root.edit(modelData)
                        KeyNavigation.up: index < grid.columns ? search : roleList.itemAt(index - grid.columns)
                        KeyNavigation.down: roleList.itemAt(index + grid.columns)
                        KeyNavigation.left: roleList.itemAt(index - 1)
                        KeyNavigation.right: roleList.itemAt(index + 1)
                        onActiveFocusChanged: if (activeFocus) root.reveal(role)
                        onClicked: root.edit(modelData)
                        Controls.ToolTip.visible: hovered && !undo.hovered
                        Controls.ToolTip.delay: 450
                        Controls.ToolTip.text: text + " · " + modelData
                        background: Rectangle {
                            color: role.hovered || role.activeFocus ? ValoraTheme.surfaceHover : ValoraTheme.surfaceDeep
                            radius: ValoraTheme.radius
                            border.width: role.activeFocus ? 2 : 1
                            border.color: role.activeFocus || role.custom ? ValoraTheme.accent : ValoraTheme.borderFaint
                        }
                        contentItem: RowLayout {
                            spacing: 10
                            Rectangle {
                                Layout.leftMargin: 10
                                Layout.preferredWidth: 32
                                Layout.preferredHeight: 32
                                radius: ValoraTheme.radiusSmall
                                color: role.tone
                                border.color: ValoraTheme.borderStrong
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                spacing: 2
                                Text {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    elide: Text.ElideRight
                                    id: roleName
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 2
                                    text: role.text
                                    color: ValoraTheme.text
                                    font.family: ValoraTheme.interfaceFont
                                    font.pixelSize: ValoraTheme.typeBody
                                    font.weight: Font.Medium
                                }
                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: role.hex
                                    color: role.custom ? ValoraTheme.accent : ValoraTheme.textMuted
                                    font.family: ValoraTheme.interfaceFont
                                    font.pixelSize: ValoraTheme.typeLabel
                                }
                            }
                            ValoraIcon {
                                Layout.rightMargin: 14
                                visible: !role.custom
                                text: "edit"
                                iconSize: 16
                                color: role.hovered || role.activeFocus ? ValoraTheme.accent : ValoraTheme.textMuted
                            }
                            ValoraIconButton {
                                id: undo
                                Layout.rightMargin: 8
                                visible: role.custom
                                buttonSize: 30
                                icon: "undo"
                                Accessible.name: qsTr("Reset") + " " + role.text
                                onClicked: root.clearRoleColor(role.modelData)
                            }
                        }
                    }
                }
            }
        }
    }
}
