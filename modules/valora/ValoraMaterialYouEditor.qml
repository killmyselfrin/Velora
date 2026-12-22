pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Dialogs
import QtQuick.Layouts
import qs.modules.valora.config
import qs.modules.valora.services

Item {
    id: root
    property string selectedMode: ValoraTheme.dark ? "dark" : "light"
    property string selectedRole: "primary"
    property string roleFilter: ""

    readonly property var groups: [
        { title: qsTr("Primary"), roles: ["primary", "on_primary", "primary_container", "on_primary_container", "primary_fixed", "primary_fixed_dim", "on_primary_fixed", "on_primary_fixed_variant"] },
        { title: qsTr("Secondary"), roles: ["secondary", "on_secondary", "secondary_container", "on_secondary_container", "secondary_fixed", "secondary_fixed_dim", "on_secondary_fixed", "on_secondary_fixed_variant"] },
        { title: qsTr("Tertiary"), roles: ["tertiary", "on_tertiary", "tertiary_container", "on_tertiary_container", "tertiary_fixed", "tertiary_fixed_dim", "on_tertiary_fixed", "on_tertiary_fixed_variant"] },
        { title: qsTr("Surfaces"), roles: ["background", "on_background", "surface", "on_surface", "surface_variant", "on_surface_variant", "surface_dim", "surface_bright", "surface_container_lowest", "surface_container_low", "surface_container", "surface_container_high", "surface_container_highest"] },
        { title: qsTr("Status & borders"), roles: ["error", "on_error", "error_container", "on_error_container", "outline", "outline_variant", "inverse_surface", "inverse_on_surface", "inverse_primary", "scrim", "shadow", "surface_tint"] }
    ]

    readonly property var overrides: ValoraConfig.sanitizeStyle(ValoraConfig.style).materialOverrides
    readonly property int overrideCount: Object.keys(root.overrides).length

    function focusSource(): void {
        scroller.contentY = 0
        adaptiveSwitch.forceActiveFocus()
    }

    function filteredRoles(roles: var): var {
        const query = root.roleFilter.trim().toLowerCase()
        return query.length === 0
            ? roles
            : roles.filter(role => role.replace(/_/g, " ").toLowerCase().includes(query))
    }
    function colorFor(role: string): color {
        const manual = root.overrides[role]
        if (manual) return manual
        const palette = ValoraConfig.wallpaperAdaptivePalette
        const modePalette = palette && palette[root.selectedMode] ? palette[root.selectedMode] : ({})
        if (ValoraConfig.wallpaperAdaptiveTheme && modePalette[role])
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

    Component.onCompleted: {
        if (ValoraConfig.wallpaperPaletteProvider !== "matugen")
            ValoraConfig.wallpaperPaletteProvider = "matugen"
    }

    component RoleAction: ValoraIconButton {
        required property string title
        Accessible.role: Accessible.Button
        Accessible.name: title
        Accessible.onPressAction: clicked()
        Controls.ToolTip.visible: hovered
        Controls.ToolTip.delay: 450
        Controls.ToolTip.text: title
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
        contentHeight: page.implicitHeight + 40
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: page
            width: parent.width
            spacing: ValoraTheme.spacingLarge

            ValoraSurface {
                Layout.fillWidth: true
                Layout.leftMargin: 20
                Layout.rightMargin: 20
                Layout.topMargin: 8
                surfaceRadius: ValoraTheme.radiusLarge
                idleColor: ValoraTheme.surfaceRaised
                border.color: adaptiveSwitch.activeFocus ? ValoraTheme.accent : ValoraTheme.borderFaint
                showSheen: false
                implicitHeight: sourcePanel.implicitHeight + 28

                ColumnLayout {
                    id: sourcePanel
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: ValoraTheme.spacing
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: ValoraTheme.spacing
                        ValoraIcon {
                            text: "palette"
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
                            font.pixelSize: ValoraTheme.typeBody
                            font.weight: Font.DemiBold
                            wrapMode: Text.WordWrap
                        }
                        Text {
                            text: qsTr("MATUGEN")
                            color: ValoraTheme.accent
                            font.letterSpacing: 0.8
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                        }
                        ValoraSwitch {
                            id: adaptiveSwitch
                            checked: ValoraConfig.wallpaperAdaptiveTheme
                            Accessible.role: Accessible.CheckBox
                            Accessible.name: sourceTitle.text
                            Accessible.checked: checked
                            Accessible.onPressAction: toggled(!checked)
                            onToggled: value => ValoraConfig.wallpaperAdaptiveTheme = value
                        }
                    }
                    ValoraShellColors {
                        embedded: true
                        Layout.fillWidth: true
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.leftMargin: 20
                Layout.rightMargin: 20
                radius: 20
                color: ValoraTheme.surfaceRaised
                border.color: ValoraTheme.border
                implicitHeight: preview.implicitHeight + 28
                ColumnLayout {
                    id: preview
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 10
                    GridLayout {
                        id: previewHeader
                        readonly property bool compact: width < 330
                        columns: compact ? 2 : 3
                        columnSpacing: 6
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            Layout.columnSpan: previewHeader.compact ? 2 : 1
                            text: qsTr("Live preview")
                            color: ValoraTheme.text
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                            wrapMode: Text.WordWrap
                        }
                        Repeater {
                            model: ["dark", "light"]
                            delegate: ValoraSurface {
                                id: previewMode
                                required property string modelData
                                Layout.fillWidth: previewHeader.compact
                                implicitWidth: Math.max(84, modeLabel.implicitWidth + 26)
                                implicitHeight: 32
                                surfaceRadius: ValoraTheme.radiusSmall
                                active: root.selectedMode === modelData
                                activeColor: ValoraTheme.accentSoft
                                hovered: modeMouse.containsMouse || activeFocus
                                showSheen: false
                                activeFocusOnTab: true
                                Accessible.role: Accessible.RadioButton
                                Accessible.name: modeLabel.text
                                Accessible.checked: active
                                Accessible.onPressAction: selectMode()
                                Keys.onReturnPressed: selectMode()
                                Keys.onEnterPressed: selectMode()
                                Keys.onSpacePressed: selectMode()
                                function selectMode(): void { root.selectedMode = modelData }
                                Text {
                                    id: modeLabel
                                    anchors.centerIn: parent
                                    text: previewMode.modelData === "dark" ? qsTr("Dark") : qsTr("Light")
                                    font.family: ValoraTheme.interfaceFont
                                    font.pixelSize: ValoraTheme.typeLabel
                                    font.weight: Font.DemiBold
                                    color: previewMode.active ? ValoraTheme.accent : ValoraTheme.text
                                }
                                MouseArea {
                                    id: modeMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: previewMode.selectMode()
                                }
                            }
                        }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 126
                        radius: 16
                        color: root.colorFor("surface")
                        border.color: root.colorFor("outline_variant")
                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 12
                            Rectangle {
                                visible: preview.width >= 390
                                Layout.preferredWidth: 82
                                Layout.fillHeight: true
                                radius: 13
                                color: root.colorFor("primary_container")
                                Column {
                                    anchors.centerIn: parent
                                    spacing: 5
                                    Rectangle { width: 30; height: 5; radius: 3; color: root.colorFor("on_primary_container") }
                                    Rectangle { width: 42; height: 5; radius: 3; color: root.colorFor("on_primary_container"); opacity: 0.55 }
                                }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: qsTr("Your color system"); color: root.colorFor("on_surface"); font.pixelSize: 15; font.weight: Font.DemiBold }
                                Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: qsTr("Surfaces, hierarchy and semantic accents"); color: root.colorFor("on_surface_variant"); font.pixelSize: 11 }
                                RowLayout {
                                    spacing: 6
                                    Repeater {
                                        model: ["primary", "secondary", "tertiary", "error"]
                                        delegate: Rectangle {
                                            required property string modelData
                                            Layout.preferredWidth: preview.width < 390 ? 24 : 30
                                            Layout.preferredHeight: 20
                                            radius: 7
                                            color: root.colorFor(modelData)
                                        }
                                    }
                                }
                            }
                            Rectangle {
                                Layout.preferredWidth: 82
                                Layout.preferredHeight: 36
                                radius: 11
                                color: root.colorFor("primary")
                                Text { anchors.centerIn: parent; text: qsTr("Aa"); color: root.colorFor("on_primary"); font.pixelSize: 11; font.weight: Font.DemiBold }
                            }
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 20
                Layout.rightMargin: 20
                spacing: 12
                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        wrapMode: Text.WordWrap
                        text: qsTr("Semantic color roles")
                        color: ValoraTheme.text
                        font.pixelSize: 16
                        font.weight: Font.DemiBold
                    }
                    Text {
                        visible: root.overrideCount > 0
                        text: qsTr("%1 custom").arg(root.overrideCount)
                        color: ValoraTheme.textMuted
                        font.pixelSize: ValoraTheme.typeLabel
                    }
                    RoleAction {
                        visible: root.overrideCount > 0
                        icon: "restart_alt"
                        title: qsTr("Reset overrides")
                        onClicked: root.writeOverrides({})
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Controls.TextField {
                        id: roleSearch
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        implicitHeight: 36
                        leftPadding: 12
                        rightPadding: 12
                        color: ValoraTheme.text
                        selectedTextColor: ValoraTheme.onAccent
                        selectionColor: ValoraTheme.accent
                        placeholderTextColor: ValoraTheme.textMuted
                        font.family: ValoraTheme.interfaceFont
                        font.pixelSize: ValoraTheme.typeLabel
                        background: Rectangle {
                            radius: ValoraTheme.radiusSmall
                            color: ValoraTheme.surfaceDeep
                            border.color: roleSearch.activeFocus ? ValoraTheme.accent : ValoraTheme.borderFaint
                        }
                        placeholderText: qsTr("Search semantic roles")
                        text: root.roleFilter
                        selectByMouse: true
                        onTextChanged: root.roleFilter = text
                    }
                    RoleAction {
                        visible: root.roleFilter.length > 0
                        icon: "close"
                        title: qsTr("Clear")
                        onClicked: { roleSearch.clear(); roleSearch.forceActiveFocus() }
                    }
                }
                Repeater {
                    model: root.groups
                    delegate: ColumnLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        visible: root.filteredRoles(modelData.roles).length > 0
                        spacing: 8
                        Text { text: modelData.title; color: ValoraTheme.textMuted; font.pixelSize: 11; font.weight: Font.DemiBold }
                        GridLayout {
                            Layout.fillWidth: true
                            columns: root.width < 760 ? 1 : 2
                            columnSpacing: 10
                            rowSpacing: 8
                            Repeater {
                                model: root.filteredRoles(modelData.roles)
                                delegate: Rectangle {
                                    id: roleRow
                                    required property string modelData
                                    readonly property string title: modelData.replace(/_/g, " ")
                                    readonly property bool custom: Boolean(root.overrides[modelData])
                                    readonly property color tone: root.colorFor(modelData)
                                    Layout.fillWidth: true
                                    implicitHeight: 54
                                    radius: 12
                                    color: ValoraTheme.surface
                                    border.color: custom ? ValoraTheme.accent : ValoraTheme.borderFaint
                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.margins: 8
                                        spacing: 8
                                        Rectangle {
                                            Layout.preferredWidth: 34
                                            Layout.preferredHeight: 34
                                            radius: 9
                                            color: roleRow.tone
                                            border.color: ValoraTheme.border
                                        }
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1
                                            Layout.minimumWidth: 0
                                            Text {
                                                Layout.fillWidth: true
                                                elide: Text.ElideRight
                                                text: roleRow.title
                                                color: ValoraTheme.text
                                                font.pixelSize: ValoraTheme.typeLabel
                                                font.weight: Font.Medium
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                elide: Text.ElideRight
                                                text: String(roleRow.tone).toUpperCase()
                                                color: roleRow.custom ? ValoraTheme.accent : ValoraTheme.textMuted
                                                font.pixelSize: ValoraTheme.typeTiny
                                            }
                                        }
                                        RoleAction {
                                            icon: "edit"
                                            title: qsTr("Edit") + " " + roleRow.title
                                            onClicked: {
                                                root.selectedRole = roleRow.modelData
                                                picker.selectedColor = roleRow.tone
                                                picker.open()
                                            }
                                        }
                                        Loader {
                                            active: roleRow.custom
                                            visible: active
                                            sourceComponent: RoleAction {
                                                icon: "undo"
                                                title: qsTr("Reset") + " " + roleRow.title
                                                onClicked: root.clearRoleColor(roleRow.modelData)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
