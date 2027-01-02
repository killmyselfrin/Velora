pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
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

    readonly property var rules: ValoraAppBackgrounds.rules
    readonly property var windows: ToplevelManager.toplevels.values.map(window => String(window.appId ?? ""))
        .filter(id => !!Apps.appId(id)).map(id => ({ runningId: id,
            entry: ValoraSearch.desktopEntry(id) }))
    readonly property var catalog: Apps.catalog(windows, ValoraSearch.applications.map(entry => ({entry: entry})))
    readonly property var suggestions: Apps.matches(searching ? catalog
        : catalog.filter(item => (item.supported || Apps.guide(item.appId)) && Apps.indexOf(rules, item.appId) < 0), query.text)
    readonly property bool searching: query.text.trim().length > 0
    property string selected: ""
    property string selectedGuide: ""
    property int highlight: 0
    property int initialPercent: 18
    readonly property bool supported: !current || !!Apps.adapter(current.appId)
    // A native writer can reject an optimistic addition. Keep that missing
    // target distinct from opening the page without an explicit selection.
    readonly property var current: selected ? (rules[Apps.indexOf(rules, selected)] ?? null)
                                            : (rules[0] ?? null)
    onCurrentChanged: {
        if (selected && !current && slider.activeFocus) root.focusSearch()
    }
    readonly property var others: rules.filter(rule => rule.appId !== current?.appId)
    readonly property var app: current ? describe(current.appId) : null
    readonly property int preview: Math.round(slider.shownRatio * slider.to)
    readonly property bool legacy: !!current && !current.background
    readonly property bool full: rules.length >= 64

    function describe(id: string): var {
        return catalog.find(item => Apps.identity(item.appId) === Apps.identity(id))
            ?? { appId: id, icon: "", name: id, running: false }
    }

    function focusSearch(): void {
        root.contentY = 0
        query.forceActiveFocus()
        query.selectAll()
    }

    function goTo(key: string): void {
        if (key !== "toolkits") return
        query.clear()
        Qt.callLater(() => {
            root.contentY = Math.max(0, Math.min(toolkits.y, root.contentHeight - root.height))
            toolkits.focusFirst()
        })
    }

    function select(id: string): void {
        if (!Apps.appId(id)) return
        const index = Apps.indexOf(rules, id)
        if (index < 0) {
            if (Apps.guide(id)) {
                root.showGuide(Apps.guide(id))
                return
            }
            if (root.full || !Apps.adapter(id)) return
            ValoraAppBackgrounds.request(id, initialPercent)
        }
        root.selectedGuide = ""
        root.selected = id
        query.clear()
        root.contentY = 0
        Qt.callLater(() => {
            if (root.selected !== id || root.searching || root.selectedGuide) return
            if (!root.current) root.focusSearch()
            else if (root.supported) slider.forceActiveFocus()
            else clearRule.forceActiveFocus()
        })
    }

    function showGuide(id: string): void {
        if (id !== "zen" && id !== "konsole") return
        selectedGuide = id
        query.clear()
        contentY = 0
        Qt.callLater(() => {
            guideClose.forceActiveFocus(Qt.TabFocusReason)
            root.reveal(guidePanel)
        })
    }

    function closeGuide(): void {
        selectedGuide = ""
        focusSearch()
    }

    function setPercent(value: int): void {
        if (!current) initialPercent = value
        else if (supported && (legacy || current.percent !== value))
            ValoraAppBackgrounds.request(current.appId, value)
    }

    function remove(id: string): void {
        ValoraAppBackgrounds.request(id, -1)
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
        x: (root.width - width) / 2
        y: 10
        width: ValoraTheme.settingsWidth(root.width)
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
                    ValoraInputPulse { field: query }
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

        Caption {
            visible: !!ValoraAppBackgrounds.error
            text: ValoraAppBackgrounds.error
        }
        Caption {
            visible: !root.current || root.searching
            text: qsTr("Automatic background controls: Kitty, foot, Ghostty, Alacritty, Rio and simple WezTerm configurations. Other apps may have their own native controls.")
        }

        ValoraSurface {
            id: sample
            visible: !root.searching && root.selectedGuide === ""
            Layout.fillWidth: true
            implicitHeight: Math.max(142, editor.implicitHeight + 28)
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
                    visible: sample.width > 450 && root.supported
                    clip: true
                    Image {
                        anchors.fill: parent
                        id: previewWall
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
                        objectName: "backgroundPreview"
                        color: Qt.alpha(ValoraTheme.presetSurfaceDeep, 1 - root.preview / 100)
                        border.color: Qt.alpha(ValoraTheme.borderStrong, 1 - root.preview / 100)
                        Column {
                            anchors.centerIn: parent
                            width: parent.width - 18
                            spacing: 5
                            Row {
                                opacity: 1 - root.preview / 100
                                spacing: 4
                                Repeater {
                                    model: 3
                                    Rectangle { width: 5; height: 5; radius: 3; color: ValoraTheme.accent }
                                }
                            }
                            Rectangle { width: parent.width; height: 1; color: ValoraTheme.borderStrong; opacity: 1 - root.preview / 100 }
                            Row {
                                spacing: 6
                                Image {
                                    objectName: "opaquePreviewImage"
                                    width: 26; height: 26
                                    source: previewWall.source
                                    fillMode: Image.PreserveAspectCrop
                                    sourceSize: Qt.size(76, 76)
                                    asynchronous: true
                                }
                                Text {
                                    objectName: "opaquePreviewText"
                                    text: "Aa"
                                    font.family: ValoraTheme.interfaceFont
                                    font.weight: Font.DemiBold
                                    font.pixelSize: 20
                                    color: ValoraTheme.text
                                }
                            }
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
                            visible: root.supported
                            text: root.preview + "%"
                            color: ValoraTheme.accent
                            font.family: ValoraTheme.interfaceFont
                            font.weight: Font.DemiBold
                            font.pixelSize: 15
                        }
                        ValoraIconButton {
                            id: activate
                            icon: "check"
                            visible: root.legacy && root.supported
                            Accessible.name: qsTr("Apply to the background only")
                            ValoraHint { visible: activate.hovered && activate.visible; text: activate.Accessible.name }
                            onClicked: root.setPercent(root.current.percent)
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
                        text: !root.supported ? qsTr("Inactive. This app has no separate background control in Valora.")
                            : root.legacy ? qsTr("Old rule paused. Press the check mark to apply it to the background only.")
                            : !root.app ? qsTr("Set the amount, then choose an app.")
                            : ValoraAppBackgrounds.busy ? qsTr("Saving background…")
                            : qsTr("Reopen the app to see changes. Removing this rule restores the previous setting.")
                    }
                    ValoraSlider {
                        id: slider
                        visible: root.supported
                        objectName: "appTransparencySlider"
                        Layout.fillWidth: true
                        Layout.topMargin: 5
                        from: 0
                        to: 100
                        stepSize: 1
                        wheelEnabled: false
                        value: root.current?.percent ?? root.initialPercent
                        Accessible.name: qsTr("Background transparency")
                        onActiveFocusChanged: if (activeFocus) root.reveal(sample)
                        onCommitted: value => root.setPercent(value)
                    }
                    ValoraActionButton {
                        objectName: "backgroundOnly"
                        visible: root.supported
                        Layout.fillWidth: true
                        label: root.preview === 100 ? qsTr("Restore solid background") : qsTr("Hide background")
                        icon: root.preview === 100 ? "layers" : "layers_clear"
                        onTriggered: root.setPercent(root.preview === 100 ? 0 : 100)
                    }
                }
            }
        }

        ValoraSurface {
            id: guidePanel
            objectName: "nativeTransparencyGuide"
            Layout.fillWidth: true
            visible: !root.searching && root.selectedGuide !== ""
            implicitHeight: guideBody.implicitHeight + 22
            surfaceRadius: ValoraTheme.radiusLarge
            idleColor: ValoraTheme.surfaceDeep
            showSheen: false
            showInnerRim: false
            ColumnLayout {
                id: guideBody
                anchors.centerIn: parent
                width: Math.max(0, parent.width - 22)
                spacing: 9
                RowLayout {
                    Layout.fillWidth: true
                    ValoraIcon {
                        text: "help"
                        iconSize: 24
                        color: ValoraTheme.accent
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.selectedGuide === "zen" ? "Zen Browser" : "Konsole"
                        color: ValoraTheme.text
                        wrapMode: Text.Wrap
                        font.family: ValoraTheme.interfaceFont
                        font.pixelSize: ValoraTheme.typeTitle
                        font.weight: Font.DemiBold
                    }
                    ValoraIconButton {
                        id: guideClose
                        objectName: "nativeTransparencyGuideClose"
                        icon: "close"
                        Accessible.name: qsTr("Close guide")
                        onClicked: root.closeGuide()
                    }
                }
                Caption {
                    text: qsTr("Native settings only. Valora does not read or modify this application's profile.")
                }
                Caption {
                    objectName: "nativeTransparencyInstructions"
                    text: root.selectedGuide === "zen"
                        ? qsTr("In Zen, open about:config and enable zen.widget.linux.transparency. This changes browser chrome, not the opacity of text and images. Keep browser.tabs.allow_transparent_browser off if website backgrounds must remain unchanged.")
                        : qsTr("In Konsole, open Settings → Edit Current Profile → Appearance, edit the active color scheme and adjust background transparency. Save the profile inside Konsole.")
                    color: ValoraTheme.text
                }
                Caption {
                    text: root.selectedGuide === "zen"
                        ? qsTr("This is an on/off browser setting, not a percentage slider. Some themes and websites remain opaque. To undo, reset the preference in Zen.")
                        : qsTr("To undo, restore the previous color scheme or transparency in Konsole.")
                }
                ValoraActionButton {
                    Layout.alignment: Qt.AlignRight
                    icon: "open_in_new"
                    label: qsTr("Official documentation")
                    onTriggered: Qt.openUrlExternally(root.selectedGuide === "zen"
                        ? "https://docs.zen-browser.app/guides/about-config-flags"
                        : "https://docs.kde.org/stable_kf6/en/konsole/konsole/profiles.html")
                }
            }
        }

        Caption {
            visible: !root.searching && root.suggestions.length > 0
            text: qsTr("Available backgrounds")
        }
        Repeater {
            id: offers
            model: root.suggestions
            delegate: AppRow {
                required property var modelData
                required property int index
                app: modelData
                highlighted: query.activeFocus && root.highlight === index
                description: Apps.guide(modelData.appId) ? qsTr("Native guide")
                    : !modelData.supported ? qsTr("Background unavailable")
                    : modelData.running ? qsTr("Open now") : qsTr("Background only")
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
                description: rule?.background ? qsTr("Background only") : qsTr("Paused")
                onChosen: root.select(app.appId)
            }
        }
        Caption {
            visible: !root.searching && root.selectedGuide === ""
            text: qsTr("App-native guides")
        }
        GridLayout {
            visible: !root.searching && root.selectedGuide === ""
            Layout.fillWidth: true
            columns: width < 380 ? 1 : 2
            columnSpacing: 7
            rowSpacing: 7
            ValoraActionButton {
                objectName: "guideZen"
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                label: "Zen Browser"
                icon: "help"
                onTriggered: root.showGuide("zen")
            }
            ValoraActionButton {
                objectName: "guideKonsole"
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                label: "Konsole"
                icon: "help"
                onTriggered: root.showGuide("konsole")
            }
        }
        ValoraToolkitSettings {
            id: toolkits
            visible: !root.searching
            Layout.fillWidth: true
            Layout.topMargin: ValoraTheme.spacing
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
        enabled: !!existing || !!Apps.guide(app.appId) || (!root.full && !!Apps.adapter(app.appId))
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
                text: !row.enabled || Apps.guide(row.app.appId) ? "info" : row.existing ? "tune" : "add"
                color: ValoraTheme.accent
                iconSize: 20
            }
        }
    }
}
