pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import qs.modules.valora.config

Flickable {
    id: root

    contentWidth: width
    contentHeight: content.implicitHeight + 28
    boundsBehavior: Flickable.StopAtBounds
    clip: true
    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

    function setStyle(key: string, value): void {
        ValoraConfig.style = ValoraConfig.sanitizeStyle(Object.assign({}, ValoraConfig.style, { [key]: value }))
    }

    function goTo(key: string): void {
        const target = key === "cursor" ? cursorCard : key === "fish" ? fishCard
            : key === "geometry" ? geometry : fonts
        if (key === "interfaceFont" && !fonts.expanded) fonts.toggle()
        Qt.callLater(() => {
            root.contentY = Math.max(0, Math.min(root.contentHeight - root.height,
                target.mapToItem(content, 0, 0).y))
            if (target === fonts) filterField.forceActiveFocus()
            else target.forceActiveFocus()
        })
    }

    ColumnLayout {
        id: content
        width: ValoraTheme.settingsWidth(root.width)
        x: (root.width - width) / 2
        y: 10
        spacing: ValoraTheme.spacing

        ValoraSettingsSummary {
            Layout.fillWidth: true
            title: ValoraTheme.interfaceFont
            detail: "Aa Bb  ·  Аа Бб  ·  0123456789"
            icon: "text_fields"
            actions: ValoraSettingsAction {
                icon: "restart_alt"
                label: qsTr("Reset style")
                onTriggered: {
                    const defaults = ValoraConfig.defaultStyle()
                    const next = Object.assign({}, ValoraConfig.style, { interfaceFont: defaults.interfaceFont })
                    for (const row of ValoraSettingsPageRegistry.geometryRows) next[row.key] = defaults[row.key]
                    ValoraConfig.style = ValoraConfig.sanitizeStyle(next)
                }
            }
        }

        ValoraSurface {
            id: fonts
            Layout.fillWidth: true
            Layout.preferredHeight: expanded ? 306 : 62
            surfaceRadius: ValoraTheme.radiusSmall
            idleColor: ValoraTheme.surfaceSubtle
            property bool expanded: false
            readonly property var families: {
                if (!expanded) return []
                const preferred = ["Inter", "IBM Plex Sans", "IBM Plex Serif", "IBM Plex Mono",
                    "Ubuntu", "Fira Sans", "Lato", "Roboto", "JetBrains Mono", "Noto Sans", "DejaVu Serif",
                    "Fira Code", "0xProto Nerd Font", "Agave Nerd Font", "InconsolataGo Nerd Font",
                    "DaddyTimeMono Nerd Font", "ComicShannsMono Nerd Font", "OpenDyslexic Nerd Font"]
                const blocked = ["emoji", "symbol", "dingbat", "cursor", "awesome", "icons", ".notdef"]
                const all = Qt.fontFamilies().filter(f => !blocked.some(b => f.toLowerCase().includes(b)))
                const query = filterField.text.trim().toLowerCase()
                return preferred.filter(f => all.includes(f)).concat(all.filter(f => !preferred.includes(f)))
                    .filter(f => f.toLowerCase().includes(query))
            }
            function toggle(): void {
                expanded = !expanded
                filterField.clear()
                if (expanded) filterField.forceActiveFocus()
            }
            FileDialog {
                id: localFont
                title: qsTr("Choose a font file")
                nameFilters: ["Fonts (*.ttf *.otf *.ttc *.woff *.woff2)"]
                onAccepted: {
                    const url = selectedFile.toString()
                    if (url.startsWith("file:")) root.setStyle("interfaceFont", url)
                }
            }
            RowLayout {
                id: fontRow
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
                height: 42
                spacing: 6
                ValoraIcon { visible: fonts.width > 420; text: "font_download"; iconSize: 19; color: ValoraTheme.textMuted }
                Text {
                    visible: fonts.width > 360
                    Layout.fillWidth: true
                    font.family: ValoraTheme.interfaceFont
                    text: qsTr("Interface font")
                    font.pixelSize: ValoraTheme.typeBody
                    color: ValoraTheme.text
                }
                ValoraSurface {
                    Layout.fillWidth: true
                    Layout.preferredWidth: Math.min(290, fonts.width * 0.45)
                    Layout.minimumWidth: 105
                    Layout.preferredHeight: 36
                    surfaceRadius: 9
                    idleColor: ValoraTheme.surfaceRaised
                    hovered: expandMouse.containsMouse || activeFocus
                    activeFocusOnTab: true
                    Keys.onReturnPressed: fonts.toggle()
                    Keys.onSpacePressed: fonts.toggle()
                    Accessible.name: qsTr("Interface font")
                    Accessible.role: Accessible.Button
                    Accessible.onPressAction: fonts.toggle()
                    Text {
                        anchors { fill: parent; leftMargin: 12; rightMargin: 32 }
                        text: ValoraTheme.localFont.status === FontLoader.Error ? qsTr("Font unavailable") : ValoraTheme.interfaceFont
                        font.family: ValoraTheme.interfaceFont
                        color: ValoraTheme.text
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                    }
                    ValoraIcon {
                        anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        text: fonts.expanded ? "expand_less" : "expand_more"
                        iconSize: 18
                        color: ValoraTheme.accent
                    }
                    MouseArea {
                        id: expandMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: fonts.toggle()
                    }
                }
                ValoraIconButton {
                    icon: "folder_open"
                    Accessible.name: qsTr("Choose a font file")
                    onClicked: localFont.open()
                }
                ValoraIconButton {
                    icon: "restart_alt"
                    Accessible.name: qsTr("Reset font")
                    onClicked: root.setStyle("interfaceFont", "")
                }
            }
            TextField {
                id: filterField
                visible: fonts.expanded
                anchors { top: fontRow.bottom; left: parent.left; right: parent.right; margins: 10 }
                height: 36
                color: ValoraTheme.text
                placeholderText: qsTr("Search fonts")
                placeholderTextColor: ValoraTheme.textMuted
                leftPadding: 12
                background: Rectangle { radius: 8; color: ValoraTheme.surfaceDeep; border.color: ValoraTheme.borderStrong }
                onTextChanged: {
                    fontGrid.currentIndex = 0
                    fontGrid.positionViewAtBeginning()
                }
                Keys.onDownPressed: if (fontGrid.count) fontGrid.forceActiveFocus(Qt.TabFocusReason)
                Keys.onEscapePressed: fonts.toggle()
                onAccepted: if (fonts.families.length) root.setStyle("interfaceFont", fonts.families[0])
            }
            GridView {
                id: fontGrid
                keyNavigationEnabled: true
                activeFocusOnTab: visible && count > 0
                Keys.onEscapePressed: filterField.forceActiveFocus()
                Keys.onReturnPressed: if (currentIndex >= 0) root.setStyle("interfaceFont", fonts.families[currentIndex])
                Keys.onEnterPressed: if (currentIndex >= 0) root.setStyle("interfaceFont", fonts.families[currentIndex])
                visible: fonts.expanded
                anchors { left: parent.left; right: parent.right; top: filterField.bottom; bottom: parent.bottom; margins: 10 }
                cellWidth: Math.floor(width / Math.max(1, Math.floor(width / 206)))
                cellHeight: 64
                clip: true
                model: fonts.families
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar {}
                Text {
                    anchors.centerIn: parent
                    visible: fontGrid.count === 0
                    text: qsTr("No results")
                    color: ValoraTheme.textMuted
                }
                delegate: Rectangle {
                    id: choice
                    required property string modelData
                    width: fontGrid.cellWidth - 6
                    height: fontGrid.cellHeight - 6
                    radius: 8
                    color: familyMouse.containsMouse ? ValoraTheme.surfaceHover : ValoraTheme.surfaceRaised
                    border.width: GridView.isCurrentItem && fontGrid.activeFocus ? 2 : 1
                    border.color: modelData === ValoraTheme.interfaceFont || (GridView.isCurrentItem && fontGrid.activeFocus)
                        ? ValoraTheme.accent : "transparent"
                    Accessible.name: modelData
                    Accessible.role: Accessible.Button
                    Accessible.onPressAction: root.setStyle("interfaceFont", modelData)
                    Text {
                        x: 10; y: 7; width: parent.width - 20
                        font.pixelSize: ValoraTheme.typeClock
                        color: ValoraTheme.textMuted
                        text: choice.modelData
                        elide: Text.ElideRight
                    }
                    Text {
                        x: 10; y: 24; width: parent.width - 20
                        text: "Valora  ·  Аа Бб  0123"
                        font.family: choice.modelData
                        font.pixelSize: 17
                        color: ValoraTheme.text
                        elide: Text.ElideRight
                    }
                    MouseArea {
                        id: familyMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.setStyle("interfaceFont", choice.modelData)
                    }
                }
            }
        }
        ValoraCursorPicker {
            id: cursorCard
            Layout.fillWidth: true
        }
        ValoraFishTheme {
            id: fishCard
            Layout.fillWidth: true
        }

        Text {
            id: geometry
            Layout.fillWidth: true
            Layout.topMargin: 6
            text: qsTr("Spacing & shape")
            color: ValoraTheme.text
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: ValoraTheme.typeBody + 1
            font.weight: Font.DemiBold
        }
        ValoraSurface {
            Layout.fillWidth: true
            implicitHeight: geometryList.implicitHeight
            surfaceRadius: ValoraTheme.radiusLarge
            idleColor: ValoraTheme.surfaceDeep
            Column {
                id: geometryList
                width: parent.width
                Repeater {
                    model: ValoraSettingsPageRegistry.geometryRows
                    delegate: ValoraSettingsControlRow {
                        required property int index
                        required property var modelData
                        width: geometryList.width
                        entry: modelData
                        lastRow: index === ValoraSettingsPageRegistry.geometryRows.length - 1
                    }
                }
            }
        }
    }
}
