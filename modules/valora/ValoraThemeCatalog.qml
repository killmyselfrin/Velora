pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.modules.valora.config

Flickable {
    id: root

    property string darkId: "valora-dark"
    property string lightId: "paper"
    property bool editingPresets: false
    property var pendingDesign: null
    property string outputName: ""
    readonly property string themeQuery: filter.text.trim().toLowerCase()
    readonly property var themes: !themeQuery ? ValoraTheme.presets
        : ValoraTheme.presets.filter(theme => [theme.name, theme.tone, theme.description, theme.source]
            .some(value => String(value ?? "").toLowerCase().includes(themeQuery)))

    contentWidth: width
    contentHeight: content.implicitHeight + 28
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

    function choose(theme): void {
        if (!theme) return
        if (theme.appearance) {
            root.pendingDesign = theme
            Qt.callLater(() => root.contentY = Math.max(0, Math.min(root.contentHeight - root.height,
                confirmation.mapToItem(content, 0, 0).y)))
            return
        }
        root.pendingDesign = null
        root.apply(theme)
    }

    function apply(theme): void {
        if (theme.appearance) {
            // File watchers may refresh a shared preset while confirmation is
            // open. Never combine an obsolete appearance with the new palette.
            const current = ValoraTheme.presets.find(item => item.id === theme.id)
            if (!current || JSON.stringify(ValoraThemeLibrary.sanitizePreset(current)) !== JSON.stringify(ValoraThemeLibrary.sanitizePreset(theme))) {
                root.pendingDesign = current?.appearance ? current : null
                return
            }
        }
        if (theme.dark) root.darkId = theme.id
        else root.lightId = theme.id
        ValoraThemeLibrary.applyPreset(theme)
        root.pendingDesign = null
    }

    function selectMode(dark: bool): void {
        if (dark === ValoraTheme.dark) return
        if (ValoraTheme.dark) darkId = ValoraTheme.activePreset.id
        else lightId = ValoraTheme.activePreset.id
        const preferred = ValoraTheme.presets.find(theme => theme.id === (dark ? darkId : lightId))
        root.choose(preferred ?? ValoraTheme.presets.find(theme => theme.dark === dark))
    }

    function goTo(key: string): void {
        if (key !== "userThemes") return
        root.editingPresets = true
        Qt.callLater(() => {
            root.contentY = Math.max(0, Math.min(root.contentHeight - root.height, manager.y))
            manager.item?.focusName()
        })
    }

    ColumnLayout {
        id: content
        width: ValoraTheme.settingsWidth(root.width)
        x: (root.width - width) / 2
        y: 10
        spacing: ValoraTheme.spacing + 2

        RowLayout {
            Layout.fillWidth: true
            spacing: 9
            ValoraIcon {
                text: ValoraTheme.dark ? "dark_mode" : "light_mode"
                iconSize: 21
                color: ValoraTheme.accent
            }
            Text {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: ValoraTheme.presetName
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: ValoraTheme.text
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeTitle
                font.weight: Font.DemiBold
            }
            ValoraSettingsTabs {
                Layout.preferredWidth: Math.min(content.width * 0.52, 232)
                labels: [qsTr("Light"), qsTr("Dark")]
                currentIndex: ValoraTheme.dark ? 1 : 0
                Accessible.name: qsTr("Shell color mode")
                onChosen: index => root.selectMode(index === 1)
            }
        }

        ValoraShellColors {
            Layout.fillWidth: true
            showEditorLink: true
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            ValoraSettingsFilter {
                id: filter
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                objectName: "theme-filter"
                placeholderText: qsTr("Search themes")
                onAccepted: if (root.themes.length > 0) root.choose(root.themes[0])
            }

            ValoraActionButton {
                Layout.minimumWidth: 0
                Layout.preferredWidth: Math.min(140, content.width * 0.46)
                objectName: "theme-management"
                icon: "bookmarks"
                label: qsTr("Theme Studio")
                emphasized: root.editingPresets
                onTriggered: root.editingPresets = !root.editingPresets
            }
        }

        Loader {
            id: manager
            Layout.fillWidth: true
            active: root.editingPresets
            visible: active
            sourceComponent: ValoraThemePresetManager {
                outputName: root.outputName
                scrollY: root.contentY
                viewportOffset: content.y + manager.y
                viewportHeight: root.height
            }
        }

        ValoraSettingsSummary {
            id: confirmation
            Layout.fillWidth: true
            visible: !!root.pendingDesign
            title: qsTr("Apply fixed design %1").arg(root.pendingDesign?.name ?? "")
            detail: qsTr("This design stops wallpaper color updates and replaces manual color overrides. You can undo the selection from Settings.")
            icon: "palette"
            actions: GridLayout {
                columns: content.width < 340 ? 1 : 2
                rowSpacing: 6
                columnSpacing: 6
                ValoraActionButton {
                    objectName: "theme-apply-fixed"
                    Layout.fillWidth: true
                    icon: "check"
                    label: qsTr("Apply")
                    emphasized: true
                    onTriggered: if (root.pendingDesign) root.apply(root.pendingDesign)
                }
                ValoraActionButton {
                    Layout.fillWidth: true
                    label: qsTr("Cancel")
                    onTriggered: root.pendingDesign = null
                }
            }
        }

        Text {
            visible: root.themes.length === 0
            Layout.alignment: Qt.AlignHCenter
            text: qsTr("No results")
            font.family: ValoraTheme.interfaceFont
            color: ValoraTheme.textMuted
        }

        GridLayout {
            id: choices
            Layout.fillWidth: true
            columns: content.width >= 810 ? 4 : content.width >= 590 ? 3 : content.width >= 338 ? 2 : 1
            columnSpacing: ValoraTheme.spacing
            rowSpacing: ValoraTheme.spacing
            uniformCellWidths: true

            Repeater {
                model: root.themes

                delegate: AbstractButton {
                    id: themeCard
                    required property var modelData
                    readonly property bool selected: ValoraTheme.activePreset.id === modelData.id
                    objectName: "theme-" + modelData.id
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 1
                    implicitHeight: 105
                    padding: 12
                    text: String(modelData.name)
                    Accessible.name: themeCard.modelData.appearance ? qsTr("Apply fixed design %1").arg(text) : text
                    Accessible.role: Accessible.RadioButton
                    Accessible.checked: selected
                    focusPolicy: Qt.StrongFocus
                    hoverEnabled: true
                    Keys.onReturnPressed: click()
                    Keys.onEnterPressed: click()
                    onClicked: root.choose(modelData)
                    HoverHandler { cursorShape: Qt.PointingHandCursor }

                    background: Rectangle {
                        radius: ValoraTheme.radiusLarge
                        color: themeCard.modelData.surfaceRaised
                        border.width: themeCard.selected || themeCard.visualFocus ? 2 : 1
                        border.color: themeCard.visualFocus ? themeCard.modelData.text
                            : themeCard.selected ? themeCard.modelData.accent
                            : themeCard.hovered ? themeCard.modelData.textMuted : themeCard.modelData.border
                    }

                    contentItem: ColumnLayout {
                        spacing: 3
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Text {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: themeCard.text
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                font.family: ValoraTheme.interfaceFont
                                font.pixelSize: ValoraTheme.typeBody
                                font.weight: Font.DemiBold
                                color: themeCard.modelData.text
                            }
                            ValoraIcon {
                                text: themeCard.selected ? "check_circle" : themeCard.modelData.dark ? "dark_mode" : "light_mode"
                                fill: themeCard.selected ? 1 : 0
                                color: themeCard.selected ? themeCard.modelData.accent : themeCard.modelData.textMuted
                                iconSize: 17
                            }
                        }
                        Text {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            text: themeCard.modelData.appearance
                                ? qsTr("Fixed design · %1").arg(themeCard.modelData.tone) : themeCard.modelData.tone
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            font.family: ValoraTheme.interfaceFont
                            font.pixelSize: ValoraTheme.typeClock
                            color: themeCard.modelData.textMuted
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.topMargin: 6
                            spacing: 4
                            Repeater {
                                model: [themeCard.modelData.background, themeCard.modelData.accent,
                                    themeCard.modelData.accentSecondary, themeCard.modelData.accentBlue]
                                Rectangle {
                                    required property int index
                                    required property color modelData
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: index === 1 ? 2 : 1
                                    Layout.preferredHeight: 22
                                    radius: ValoraTheme.radiusTiny
                                    color: modelData
                                    border.color: themeCard.modelData.border
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
