pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root

    property string sectionKey: ""
    property bool sectionReady: false
    property string outputName: ""
    property string wallpaperPreviewUrl: ""
    property string highlightedControl: ""
    property Item revealTarget: null
    onHighlightedControlChanged: if (!highlightedControl) revealTarget = null

    readonly property var pageInfo: ValoraSettingsPageRegistry.page(root.sectionKey)
    readonly property var entries: ValoraSettingsPageRegistry.sectionEntries(root.sectionKey)
        .filter(row => !ValoraSettingsSectionRegistry.previewReplaces(root.sectionKey, row.key))
    readonly property string sectionTitle: ValoraSettingsPageRegistry.sectionTitle(root.sectionKey)
    readonly property string sectionDescription: ValoraSettingsPageRegistry.sectionDescription(root.sectionKey)
    readonly property string extensionSource: ValoraSettingsSectionRegistry.source(root.sectionKey)

    readonly property var extension: ValoraSettingsSectionRegistry.extension(sectionKey)
    readonly property var tabs: extension?.tabs ?? []
    property int subpage: 0
    readonly property int baseTab: extension?.baseTab ?? 0
    readonly property bool inBaseTab: subpage === baseTab

    // Resolve the tab before enabling its loaders. A direct link to an editor
    // should never construct the default section or the tabs it skips.
    function openSection(key: string, control: string): void {
        const changed = root.sectionKey !== key
        if (changed) {
            root.sectionReady = false
            root.sectionKey = key
        }
        if (control !== "")
            root.goTo(control)
        else if (changed)
            root.selectTab(0)
        root.sectionReady = true
    }

    function selectTab(index: int): void {
        highlightTimer.stop()
        root.revealTarget = null
        settingsFlick.cancelFlick()
        subpage = index
        settingsFlick.contentY = 0
        highlightedControl = ""
    }

    function reveal(item): void {
        root.revealTarget = item ?? null
        const editor = item?.row ?? item
        // A deep link must move keyboard activation with the outline. Qt's
        // tab chain can leave a card if all its actions are unavailable.
        if (!editor?.enabled || !editor.visible) {
            settingsFlick.forceActiveFocus(Qt.OtherFocusReason)
        } else if (typeof editor.focusEditor === "function") {
            editor.focusEditor()
        } else {
            const next = editor.activeFocusOnTab ? editor : editor.nextItemInFocusChain(true)
            let ancestor = next
            while (ancestor && ancestor !== editor) ancestor = ancestor.parent
            const target = ancestor === editor ? next : editor
            target.forceActiveFocus(Qt.TabFocusReason)
        }
        sectionColumn.forceLayout()
        root.revealCurrent()
        highlightTimer.restart()
    }

    // A group change populates a Repeater before its surrounding layouts have
    // calculated their heights. Follow that one target through layout changes.
    function revealCurrent(): void {
        const item = root.revealTarget
        if (!item || !item.visible || settingsFlick.moving)
            return
        let target = item
        // At fractional scale or in a short landscape window, a complete
        // card can be taller than the viewport. Keep the actual activated
        // control visible instead of continually aligning the card's title.
        if (item.height > settingsFlick.height) {
            const focus = item.Window.window?.activeFocusItem
            let ancestor = focus
            while (ancestor && ancestor !== item) ancestor = ancestor.parent
            if (ancestor === item && focus && focus.height > 0) target = focus
        }
        const top = target.mapToItem(settingsFlick.contentItem, 0, 0).y
        const bottom = top + target.height
        if (top >= settingsFlick.contentY && bottom <= settingsFlick.contentY + settingsFlick.height)
            return
        const inset = Math.min(ValoraTheme.spacingLarge, Math.max(0, settingsFlick.height - target.height) * 0.5)
        const next = top < settingsFlick.contentY || target.height > settingsFlick.height
            ? top - inset : bottom - settingsFlick.height + inset
        settingsFlick.contentY = Math.max(0, Math.min(settingsFlick.contentHeight - settingsFlick.height, next))
    }

    Connections {
        target: root.revealTarget
        // Keep the focused editor on screen in the same frame as the layout
        // change. A deferred scroll briefly exposes the previous group's row.
        function onYChanged(): void { root.revealCurrent() }
        function onHeightChanged(): void { root.revealCurrent() }
    }

    function goTo(search: string): void {
        const needle = String(search ?? "").trim()
        if (!needle) return
        if (ValoraSettingsSectionRegistry.ownsControl(root.sectionKey, needle)) {
            const preview = ValoraSettingsSectionRegistry.previewOwns(root.sectionKey, needle)
            const group = ValoraSettingsSectionRegistry.controlGroup(root.sectionKey, needle)
            root.selectTab(preview ? root.baseTab : (root.extension?.groupTabs?.[group] ?? (root.tabs.length ? 1 : 0)))
            root.highlightedControl = needle
            Qt.callLater(() => {
                if (root.highlightedControl !== needle) return
                const editor = preview ? previewLoader.item : extensionLoader.item
                const target = typeof editor?.controlTarget !== "function" ? null
                    : preview ? editor.controlTarget(needle) : editor.controlTarget(group, needle)
                root.reveal(target ?? (preview ? previewLoader : extensionHost))
            })
            return
        }
        root.selectTab(root.baseTab)
        const normalized = needle.toLowerCase()
        let index = root.entries.findIndex(entry => entry.key.toLowerCase() === normalized)
        if (index < 0)
            index = root.entries.findIndex(entry => entry.label.toLowerCase().includes(normalized)
                || entry.key.toLowerCase().includes(normalized))
        if (index < 0) return
        const key = root.entries[index].key
        root.highlightedControl = key
        Qt.callLater(() => {
            if (root.highlightedControl !== key) return
            settingsList.forceLayout()
            root.reveal(settingsRows.itemAt(index))
        })
    }

    Timer {
        id: highlightTimer
        interval: 1100
        repeat: false
        onTriggered: {
            root.highlightedControl = ""
            root.revealTarget = null
        }
    }

    component SectionIntro: Column {
        id: heading
        required property string title
        required property string note
        spacing: 4

        Text {
            visible: text !== ""
            width: parent.width - heading.leftPadding - heading.rightPadding
            text: heading.title
            textFormat: Text.PlainText
            color: ValoraTheme.text
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: ValoraTheme.typeTitle
            font.weight: Font.DemiBold
            wrapMode: Text.Wrap
        }
        Text {
            visible: text !== ""
            width: parent.width - heading.leftPadding - heading.rightPadding
            text: heading.note
            textFormat: Text.PlainText
            color: ValoraTheme.textMuted
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: ValoraTheme.typeClock
            wrapMode: Text.Wrap
        }
    }

    ValoraSettingsTabs {
        id: tabBar
        anchors.horizontalCenter: parent.horizontalCenter
        y: 8
        width: Math.min(Math.max(1, parent.width - 24), Math.max(134 * root.tabs.length, preferredTotal + 6))
        visible: root.tabs.length > 0
        labels: root.tabs
        currentIndex: root.subpage
        onChosen: index => root.selectTab(index)
    }

    Flickable {
        id: settingsFlick
        anchors.fill: parent
        anchors.topMargin: tabBar.visible ? tabBar.y + tabBar.height + 4 : 0
        contentWidth: width
        contentHeight: sectionColumn.y + sectionColumn.implicitHeight + ValoraTheme.spacingLarge
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickDeceleration: 2600
        onContentHeightChanged: if (root.revealTarget) root.revealCurrent()
        onHeightChanged: if (root.revealTarget) root.revealCurrent()
        onMovementStarted: root.revealTarget = null

        ScrollBar.vertical: ScrollBar {
            policy: ScrollBar.AsNeeded
            width: 4
            anchors.right: parent.right
            anchors.rightMargin: ValoraTheme.spacingTiny
            contentItem: Rectangle {
                implicitWidth: 4
                radius: 2
                color: ValoraTheme.accent
                opacity: 0.38
            }
        }

        Column {
            id: sectionColumn
            y: ValoraTheme.spacing + 2
            width: ValoraTheme.settingsWidth(settingsFlick.width)
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: ValoraTheme.spacing

            SectionIntro {
                visible: root.inBaseTab && (title !== "" || note !== "")
                width: parent.width
                title: ValoraSettingsPageRegistry.subsections[root.sectionKey]
                    && root.sectionTitle !== root.pageInfo?.name ? root.sectionTitle : ""
                note: root.sectionDescription
            }

            Loader {
                id: previewLoader
                readonly property string preview: ValoraSettingsSectionRegistry.preview(root.sectionKey)
                width: parent.width
                active: root.sectionReady && root.inBaseTab && preview !== ""
                source: active ? Qt.resolvedUrl(preview) : ""
                visible: active && height > 0
                height: item?.implicitHeight ?? 0
                onLoaded: {
                    if (item.hasOwnProperty("inViewport"))
                        item.inViewport = Qt.binding(() => sectionColumn.y + previewLoader.y + previewLoader.height
                            > settingsFlick.contentY)
                    for (const key of ["sectionKey", "outputName", "wallpaperPreviewUrl", "highlightedControl"]) {
                        if (item.hasOwnProperty(key))
                            item[key] = Qt.binding(() => root[key])
                    }
                }
                Connections {
                    target: previewLoader.item
                    ignoreUnknownSignals: true
                    function onEditRequested(key, value) {
                        const index = root.entries.findIndex(entry => entry.key === key)
                        if (index >= 0)
                            settingsRows.itemAt(index)?.row.writeValue(value)
                    }
                }
            }

            ValoraSurface {
                id: settingsSurface
                visible: root.inBaseTab && root.entries.length > 0
                width: parent.width
                height: settingsList.implicitHeight
                surfaceRadius: ValoraTheme.radiusLarge
                raised: false
                showSheen: false
                idleColor: ValoraTheme.surfaceDeep
                showInnerRim: false
                idleBorderColor: ValoraTheme.borderFaint
                clip: true
                Column {
                    id: settingsList
                    width: parent.width
                    spacing: 0

                    Repeater {
                        id: settingsRows
                        model: root.sectionReady && root.inBaseTab ? root.entries : []

                        delegate: Column {
                            id: setting
                            required property var modelData
                            required property int index
                            readonly property alias row: control

                            width: settingsList.width
                            spacing: ValoraTheme.spacingSmall
                            Loader {
                                width: parent.width
                                active: Boolean(setting.modelData.heading)
                                visible: active
                                sourceComponent: SectionIntro {
                                    topPadding: ValoraTheme.spacingLarge
                                    leftPadding: ValoraTheme.panelPadding
                                    rightPadding: ValoraTheme.panelPadding
                                    title: setting.modelData.heading
                                    note: setting.modelData.note
                                }
                            }
                            ValoraSettingsControlRow {
                                id: control
                                width: parent.width
                                entry: setting.modelData
                                lastRow: setting.index >= root.entries.length - 1
                                    || Boolean(root.entries[setting.index + 1]?.heading)
                                highlighted: setting.modelData.key === root.highlightedControl
                            }
                        }
                    }
                }
            }

            Item {
                id: extensionHost
                width: parent.width
                height: extensionLoader.active ? extensionLoader.implicitHeight : 0
                visible: extensionLoader.active
                Loader {
                    id: extensionLoader
                    width: parent.width
                    active: root.sectionReady && root.extensionSource !== "" && (!root.tabs.length || !root.inBaseTab)
                    source: root.extensionSource

                    onLoaded: {
                        if (item && item.hasOwnProperty("subpage"))
                            item.subpage = Qt.binding(() => root.subpage)
                        if (item && item.hasOwnProperty("wallpaperPreviewUrl"))
                            item.wallpaperPreviewUrl = Qt.binding(() => root.wallpaperPreviewUrl)
                        if (item && item.hasOwnProperty("viewport"))
                            item.viewport = settingsFlick
                        if (item && item.hasOwnProperty("highlightedControl"))
                            item.highlightedControl = Qt.binding(() => root.highlightedControl)
                    }
                }
            }
        }
    }
}
