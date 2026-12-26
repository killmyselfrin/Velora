pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.modules.valora.config
import qs.modules.valora.services
import "config/AppTransparency.js" as Apps

Flickable {
    id: root
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    contentWidth: width
    contentHeight: body.implicitHeight + 22
    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

    readonly property var rules: ValoraConfig.appTransparency
    readonly property var windows: ToplevelManager.toplevels.values.map(window => String(window.appId ?? ""))
        .filter(id => !!Apps.appId(id)).map(id => ({ runningId: id,
            entry: DesktopEntries.byId(id) ?? DesktopEntries.heuristicLookup(id) }))
    readonly property var catalog: Apps.catalog(windows, ValoraSearch.applications.map(entry => ({entry: entry})))
    readonly property var suggestions: Apps.matches(searching ? catalog
        : catalog.filter(item => item.running && Apps.indexOf(rules, item.appId) < 0), query.text)
    readonly property bool searching: query.text.trim().length > 0
    property string selected: ""
    property int highlight: 0
    property int initialPercent: 18
    property bool edited: false
    readonly property var current: rules[Apps.indexOf(rules, selected)] ?? rules[0] ?? null
    readonly property var others: rules.filter(rule => rule.appId !== current?.appId)
    readonly property var app: current ? describe(current.appId) : null
    readonly property int preview: Math.round(slider.shownRatio * slider.to)
    readonly property int status: ValoraConfig.hyprlandApplyStatus
    readonly property bool full: rules.length >= 64

    function describe(id: string): var {
        return catalog.find(item => item.appId.toLowerCase() === id.toLowerCase())
            ?? { appId: id, icon: "", name: id, running: false }
    }

    function focusSearch(): void {
        root.contentY = 0
        query.forceActiveFocus()
        query.selectAll()
    }

    function select(id: string): void {
        if (!Apps.appId(id)) return
        if (Apps.indexOf(rules, id) < 0) {
            if (root.full) return
            ValoraConfig.appTransparency = Apps.sanitize([{appId: id, percent: root.initialPercent}].concat(rules))
            root.edited = true
        }
        root.selected = id
        query.clear()
        root.contentY = 0
        slider.forceActiveFocus()
    }

    function setPercent(value: int): void {
        if (!current) {
            initialPercent = value
            return
        }
        if (current.percent === value) return
        const id = current.appId
        ValoraConfig.appTransparency = rules.map(rule => rule.appId === id
            ? { appId: id, percent: value } : rule)
        root.edited = true
    }

    function remove(id: string): void {
        ValoraConfig.appTransparency = rules.filter(rule => rule.appId !== id)
        root.edited = true
        if (selected === id) selected = ""
        root.focusSearch()
    }

    function reveal(item): void {
        if (!item) return
        const pos = item.mapToItem(body, 0, 0).y + body.y
        if (pos < contentY) contentY = Math.max(0, pos - 4)
        else if (pos + item.height > contentY + height)
            contentY = Math.max(0, pos + item.height - height + 4)
    }

    onSuggestionsChanged: highlight = 0
    ColumnLayout {
        id: body
        x: 14
        y: 6
        width: Math.max(1, root.width - 28)
        spacing: 9

        ValoraSurface {
            Layout.fillWidth: true
            implicitHeight: 42
            idleColor: ValoraTheme.surfaceDeep
            border.color: query.activeFocus ? ValoraTheme.accent : ValoraTheme.border
            showSheen: false
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 6
                spacing: 9
                ValoraIcon { text: "search"; iconSize: 19; color: query.activeFocus ? ValoraTheme.accent : ValoraTheme.textMuted }
                TextField {
                    id: query
                    objectName: "appTransparencySearch"
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.fillHeight: true
                    background: null
                    leftPadding: 0
                    rightPadding: 0
                    selectByMouse: true
                    maximumLength: 128
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: 13
                    color: ValoraTheme.text
                    selectionColor: ValoraTheme.accent
                    selectedTextColor: ValoraTheme.onAccent
                    placeholderText: qsTr("Search by app name or window class")
                    placeholderTextColor: ValoraTheme.textMuted
                    Accessible.name: placeholderText
                    onActiveFocusChanged: if (activeFocus) root.contentY = 0
                    onAccepted: if (root.suggestions.length) root.select(root.suggestions[root.highlight].appId)
                    Keys.onPressed: event => {
                        const count = root.suggestions.length
                        if (count && (event.key === Qt.Key_Down || event.key === Qt.Key_Up)) {
                            root.highlight = (root.highlight + (event.key === Qt.Key_Down ? 1 : -1) + count) % count
                            root.reveal(offers.itemAt(root.highlight))
                            event.accepted = true
                        } else if (event.key === Qt.Key_Escape && text.length) {
                            clear()
                            event.accepted = true
                        }
                    }
                }
                ValoraIconButton {
                    icon: "close"
                    visible: query.text.length > 0
                    transparentIdle: true
                    Accessible.name: qsTr("Clear search")
                    onClicked: { query.clear(); root.focusSearch() }
                }
            }
        }

        ValoraSurface {
            id: sample
            visible: !root.searching
            Layout.fillWidth: true
            implicitHeight: Math.max(124, editor.implicitHeight + 28)
            showSheen: false
            showInnerRim: false
            border.color: ValoraTheme.borderFaint
            RowLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 18
                Item {
                    id: previewTile
                    Layout.preferredWidth: Math.min(170, sample.width * 0.33)
                    Layout.fillHeight: true
                    visible: sample.width > 450
                    clip: true
                    Image {
                        anchors.fill: parent
                        readonly property string wallpaper: ValoraConfig.wallpaperPath
                        source: previewTile.visible ? ValoraPaths.fileUrl(wallpaper && !ValoraWallpapers.isVideo(wallpaper)
                            ? wallpaper : ValoraPaths.defaultWallpaperPath) : ""
                        sourceSize: Qt.size(360, 224)
                        asynchronous: true
                        fillMode: Image.PreserveAspectCrop
                    }
                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width * 0.76
                        height: parent.height * 0.72
                        radius: ValoraTheme.radiusSmall
                        opacity: 1 - root.preview / 100
                        color: ValoraTheme.presetSurfaceDeep
                        border.color: ValoraTheme.borderStrong
                        Column {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 7
                            Row {
                                spacing: 4
                                Repeater {
                                    model: 3
                                    Rectangle { width: 5; height: 5; radius: 3; color: ValoraTheme.accent }
                                }
                            }
                            Rectangle { width: parent.width; height: 1; color: ValoraTheme.borderStrong }
                            Rectangle { width: parent.width * 0.65; height: 4; radius: 2; color: ValoraTheme.accent }
                            Rectangle { width: parent.width * 0.86; height: 3; radius: 2; color: ValoraTheme.textMuted }
                            Rectangle { width: parent.width * 0.48; height: 3; radius: 2; color: ValoraTheme.textFaint }
                        }
                    }
                }

                ColumnLayout {
                    id: editor
                    Layout.fillWidth: true
                    spacing: 4
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        ValoraAdaptiveIcon {
                            visible: !!root.app
                            iconSource: root.app?.icon ?? ""
                            iconSize: 23
                            fallbackColor: ValoraTheme.accent
                        }
                        Text {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            text: root.app?.name ?? qsTr("Window preview")
                            textFormat: Text.PlainText
                            font.family: ValoraTheme.interfaceFont
                            font.pixelSize: 15
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                            color: ValoraTheme.text
                        }
                        Text {
                            text: root.preview + "%"
                            color: ValoraTheme.accent
                            font.family: ValoraTheme.interfaceFont
                            font.weight: Font.DemiBold
                            font.pixelSize: 15
                        }
                        ValoraIconButton {
                            id: clearRule
                            objectName: "removeCurrentRule"
                            visible: !!root.app
                            icon: "delete_outline"
                            transparentIdle: true
                            Accessible.name: qsTr("Remove rule for %1").arg(root.app?.name ?? "")
                            ValoraHint { visible: clearRule.hovered && clearRule.visible; text: clearRule.Accessible.name }
                            onClicked: if (root.current) root.remove(root.current.appId)
                        }
                    }
                    Caption {
                        text: root.app ? (root.app.name.toLowerCase() !== root.app.appId.toLowerCase()
                            ? root.app.appId : qsTr("All windows of this app"))
                            : qsTr("Choose an app above to apply this transparency.")
                    }
                    ValoraSlider {
                        id: slider
                        objectName: "appTransparencySlider"
                        Layout.fillWidth: true
                        Layout.topMargin: 5
                        from: 0
                        to: 70
                        stepSize: 1
                        wheelEnabled: false
                        value: root.current?.percent ?? root.initialPercent
                        Accessible.name: qsTr("App transparency")
                        onActiveFocusChanged: if (activeFocus) root.reveal(sample)
                        onCommitted: value => root.setPercent(value)
                    }
                }
            }
        }

        Caption {
            visible: !root.searching && (root.rules.length || root.edited)
                && (ValoraConfig.applyingHyprland || root.status !== 0)
            text: ValoraConfig.applyingHyprland ? qsTr("Applying window rules…")
                : root.status === 2 ? qsTr("Could not save the settings file.")
                : root.status === 3 ? qsTr("Hyprland integration is missing. Run the Valora installer to enable it.")
                : root.status === 4 ? qsTr("Saved. Rules take effect in your next Hyprland session.")
                : qsTr("Hyprland could not apply the window rules.")
        }
        Caption {
            visible: !root.searching && root.suggestions.length > 0
            text: qsTr("Open windows")
        }
        Repeater {
            id: offers
            model: root.suggestions
            delegate: AppRow {
                required property var modelData
                required property int index
                app: modelData
                highlighted: query.activeFocus && root.highlight === index
                description: modelData.manual ? qsTr("Use this window class")
                    : modelData.running ? qsTr("Open now") : modelData.appId
                onChosen: root.select(modelData.appId)
            }
        }
        Caption {
            visible: root.searching && root.suggestions.length === 0
            text: qsTr("No match. Open the app to pick its exact window class.")
        }
        Caption {
            visible: root.full
            text: qsTr("Remove a rule before adding another app.")
        }

        Caption {
            visible: !root.searching && root.others.length > 0
            text: qsTr("Other saved apps")
        }
        Repeater {
            model: root.searching ? 0 : root.others.length
            delegate: AppRow {
                required property int index
                readonly property var rule: root.others[index]
                app: root.describe(rule?.appId ?? "")
                saved: true
                highlighted: false
                description: app.name.toLowerCase() !== app.appId.toLowerCase() ? app.appId : ""
                onChosen: root.select(app.appId)
            }
        }
    }

    component Caption: Text {
        Layout.fillWidth: true
        textFormat: Text.PlainText
        color: ValoraTheme.textMuted
        font.family: ValoraTheme.interfaceFont
        font.pixelSize: 12
        wrapMode: Text.Wrap
    }

    component AppRow: ValoraSurface {
        id: row
        required property var app
        required property bool highlighted
        required property string description
        property bool saved: false
        readonly property var existing: root.rules[Apps.indexOf(root.rules, app.appId)]
        signal chosen()
        Layout.fillWidth: true
        implicitHeight: 44
        active: highlighted
        enabled: !!existing || !root.full
        hovered: hit.containsMouse || activeFocus
        border.color: activeFocus ? ValoraTheme.accent : active ? ValoraTheme.accentBorder : "transparent"
        showSheen: false
        activeFocusOnTab: enabled
        Accessible.role: Accessible.Button
        Accessible.name: app.name + " · " + description
        Accessible.onPressAction: chosen()
        onActiveFocusChanged: if (activeFocus) root.reveal(row)
        Keys.onReturnPressed: chosen()
        Keys.onEnterPressed: chosen()
        Keys.onSpacePressed: chosen()
        MouseArea {
            id: hit
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: row.chosen()
        }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 8
            spacing: 10
            ValoraAdaptiveIcon { iconSource: row.app.icon; iconSize: 22 }
            Text {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: row.app.name
                textFormat: Text.PlainText
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: 13
                font.weight: Font.Medium
                color: ValoraTheme.text
                elide: Text.ElideRight
            }
            Caption {
                visible: !!row.description && row.description.toLowerCase() !== row.app.name.toLowerCase()
                Layout.fillWidth: false
                Layout.maximumWidth: row.width * 0.38
                wrapMode: Text.NoWrap
                elide: Text.ElideRight
                text: row.description
            }
            Text {
                visible: !!row.existing
                text: (row.existing?.percent ?? 0) + "%"
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: 13
                color: ValoraTheme.accent
            }
            ValoraIconButton {
                id: removeAction
                visible: row.saved
                icon: "delete_outline"
                transparentIdle: true
                Accessible.name: qsTr("Remove rule for %1").arg(row.app.name)
                ValoraHint { visible: removeAction.hovered && removeAction.visible; text: removeAction.Accessible.name }
                onClicked: root.remove(row.app.appId)
            }
            ValoraIcon {
                visible: !row.saved
                text: row.existing ? "tune" : "add"
                color: ValoraTheme.accent
                iconSize: 20
            }
        }
    }
}
