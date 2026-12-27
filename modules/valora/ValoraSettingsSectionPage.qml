pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root

    property string sectionKey: ""
    property bool sectionReady: false
    property bool settingsEntered: false
    property bool extensionEntered: false
    property string highlightedControl: ""

    readonly property var pageInfo: ValoraSettingsPageRegistry.page(root.sectionKey)
    readonly property var entries: ValoraSettingsPageRegistry.sectionEntries(root.sectionKey)
    readonly property string sectionTitle: ValoraSettingsPageRegistry.sectionTitle(root.sectionKey)
    readonly property string sectionDescription: ValoraSettingsPageRegistry.sectionDescription(root.sectionKey)
    readonly property string extensionSource: ValoraSettingsSectionRegistry.source(root.sectionKey)
    readonly property bool compactLayout: width < 700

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
        if (changed)
            root.replayEntrance()
    }

    function selectTab(index: int): void {
        subpage = index
        settingsFlick.contentY = 0
        highlightedControl = ""
    }

    function reveal(item): void {
        if (!item || !item.visible)
            return
        sectionColumn.forceLayout()
        const top = item.mapToItem(sectionColumn, 0, 0).y + sectionColumn.y
        settingsFlick.contentY = Math.max(0, Math.min(settingsFlick.contentHeight - settingsFlick.height,
            top - ValoraTheme.spacingLarge))
    }

    function replayEntrance(): void {
        settingsEntered = false
        extensionEntered = false
        settingsTimer.restart()
        extensionTimer.restart()
    }

    function goTo(search: string): void {
        const needle = String(search ?? "").trim()
        if (needle === "")
            return
        if (ValoraSettingsSectionRegistry.ownsControl(root.sectionKey, needle)) {
            const group = ValoraSettingsSectionRegistry.controlGroup(root.sectionKey, needle)
            root.selectTab(root.extension?.groupTabs?.[group] ?? (root.tabs.length ? 1 : 0))
            root.highlightedControl = needle
            Qt.callLater(() => {
                if (root.highlightedControl !== needle)
                    return
                const editor = extensionLoader.item
                const target = typeof editor?.controlTarget === "function" ? editor.controlTarget(group) : null
                root.reveal(target ?? extensionHost)
                highlightTimer.restart()
            })
            return
        }
        root.selectTab(root.baseTab)
        const normalized = needle.toLowerCase()
        let index = root.entries.findIndex(entry => entry.key.toLowerCase() === normalized)
        if (index < 0)
            index = root.entries.findIndex(entry => entry.label.toLowerCase().includes(normalized)
                || entry.key.toLowerCase().includes(normalized))
        if (index < 0)
            return
        const key = root.entries[index].key
        root.highlightedControl = key
        Qt.callLater(() => {
            if (root.highlightedControl !== key)
                return
            settingsList.forceLayout()
            root.reveal(settingsRows.itemAt(index))
            highlightTimer.restart()
        })
    }


    Timer {
        id: highlightTimer
        interval: 1100
        repeat: false
        onTriggered: root.highlightedControl = ""
    }

    Timer {
        id: settingsTimer
        interval: Math.max(1, ValoraMotion.staggerStep)
        repeat: false
        onTriggered: root.settingsEntered = true
    }

    Timer {
        id: extensionTimer
        interval: Math.max(1, ValoraMotion.staggerStep * 2)
        repeat: false
        onTriggered: root.extensionEntered = true
    }

    component SectionIntro: Column {
        id: heading
        required property string title
        required property string note
        spacing: 4

        Text {
            visible: text !== ""
            width: parent.width
            text: heading.title
            color: ValoraTheme.text
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: 13
            font.weight: Font.DemiBold
            wrapMode: Text.WordWrap
        }
        Text {
            visible: text !== ""
            width: parent.width
            text: heading.note
            color: ValoraTheme.textMuted
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: 11
            wrapMode: Text.WordWrap
        }
    }

    ValoraSettingsTabs {
        id: tabBar
        anchors.horizontalCenter: parent.horizontalCenter
        y: 8
        width: Math.min(parent.width - 24, 134 * root.tabs.length)
        visible: root.tabs.length > 0
        labels: root.tabs
        currentIndex: root.subpage
        onChosen: index => root.selectTab(index)
    }

    Flickable {
        id: settingsFlick
        anchors.fill: parent
        anchors.topMargin: tabBar.visible ? 52 : 0
        contentWidth: width
        contentHeight: sectionColumn.implicitHeight + ValoraTheme.panelPadding * 3
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickDeceleration: 2600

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
            y: ValoraTheme.spacing
            width: Math.min(
                Math.max(0, settingsFlick.width - (root.compactLayout ? ValoraTheme.panelPadding * 2 : 52)),
                root.compactLayout ? 680 : 1080
            )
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
                width: parent.width
                active: ["notifications", "lockscreen", "weather", "wellbeing"].includes(root.sectionKey)
                visible: active
                sourceComponent: ValoraSettingsPreview { sectionKey: root.sectionKey }
            }

            Loader {
                readonly property string preview: root.sectionKey === "desktop" ? "ValoraDesktopPreview.qml"
                    : root.extension?.previewSource ?? ""
                width: parent.width
                active: root.sectionReady && root.inBaseTab && preview !== ""
                source: active ? Qt.resolvedUrl(preview) : ""
                visible: active
                height: item ? item.implicitHeight : 0
            }

            ValoraSurface {
                id: settingsSurface
                visible: root.inBaseTab
                width: parent.width
                height: settingsList.implicitHeight
                surfaceRadius: ValoraTheme.radiusLarge
                raised: false
                showSheen: false
                transparentIdle: true
                showInnerRim: false
                border.color: "transparent"
                clip: true
                opacity: root.settingsEntered ? 1 : 0

                transform: Translate {
                    y: root.settingsEntered || !ValoraMotion.transformMotionEnabled ? 0 : 10
                    Behavior on y {
                        NumberAnimation {
                            duration: ValoraMotion.relaxed
                            easing.type: ValoraMotion.easeEmphasized
                        }
                    }
                }

                Behavior on opacity {
                    NumberAnimation {
                        duration: ValoraMotion.standard
                        easing.type: ValoraMotion.easeStandard
                    }
                }

                Column {
                    id: settingsList
                    width: parent.width
                    spacing: 5

                    Repeater {
                        id: settingsRows
                        model: root.sectionReady && root.inBaseTab ? root.entries : []

                        delegate: Column {
                            id: setting
                            required property var modelData
                            required property int index

                            width: settingsList.width
                            spacing: ValoraTheme.spacingSmall
                            Loader {
                                width: parent.width
                                active: Boolean(setting.modelData.heading)
                                visible: active
                                sourceComponent: SectionIntro {
                                    topPadding: ValoraTheme.spacing
                                    title: setting.modelData.heading
                                    note: setting.modelData.note
                                }
                            }
                            ValoraSettingsControlRow {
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
                opacity: root.extensionEntered ? 1 : 0

                transform: Translate {
                    y: root.extensionEntered || !ValoraMotion.transformMotionEnabled ? 0 : 10
                    Behavior on y {
                        NumberAnimation {
                            duration: ValoraMotion.relaxed
                            easing.type: ValoraMotion.easeEmphasized
                        }
                    }
                }

                Behavior on opacity {
                    NumberAnimation {
                        duration: ValoraMotion.standard
                        easing.type: ValoraMotion.easeStandard
                    }
                }

                Loader {
                    id: extensionLoader
                    width: parent.width
                    active: root.sectionReady && root.extensionSource !== "" && (!root.tabs.length || !root.inBaseTab)
                    source: root.extensionSource

                    onLoaded: {
                        if (item && item.hasOwnProperty("subpage"))
                            item.subpage = Qt.binding(() => root.subpage)
                    }
                }
            }
        }
    }
}
