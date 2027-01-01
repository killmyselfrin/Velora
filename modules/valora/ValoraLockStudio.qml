pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.modules.valora.config
import qs.modules.valora.services

// The live designer contains only the shared visual presentation. Drafts never
// touch the installed lock configuration until the user applies them.
Item {
    id: root

    property string outputName: ""
    property string wallpaperPreviewUrl: ""
    property string highlightedControl: ""
    property bool inViewport: true
    property bool enlarged: false

    readonly property var committed: ({
        lockStyle: ValoraConfig.lockStyle,
        lockPrivate: ValoraConfig.lockPrivate,
        lockWallpaperDim: ValoraConfig.lockWallpaperDim
    })
    property var draftBaseline: null
    property var draft: null
    readonly property var shownValues: draft ?? committed
    readonly property bool dirty: draft !== null && JSON.stringify(draft) !== JSON.stringify(draftBaseline)
    readonly property bool stale: draft !== null && JSON.stringify(committed) !== JSON.stringify(draftBaseline)

    property string selectedOutput: ""
    readonly property var screens: Quickshell.screens
    readonly property var selectedScreen: screens.find(screen => screen.name === selectedOutput)
        ?? screens.find(screen => screen.name === outputName) ?? screens[0] ?? null
    readonly property real screenWidth: Math.max(1, selectedScreen?.width || Screen.width || 1920)
    readonly property real screenHeight: Math.max(1, selectedScreen?.height || Screen.height || 1080)
    readonly property bool canZoom: (width - 20) * screenHeight / screenWidth > 265
    readonly property string previewWallpaper: {
        if (!selectedScreen) return wallpaperPreviewUrl
        const path = ValoraConfig.wallpaperPathForScreen(selectedScreen.name) || ValoraPaths.defaultWallpaperPath
        return ValoraWallpapers.isVideo(path)
            ? ValoraWallpapers.generatedVideoPosterUrl(path) : ValoraPaths.fileUrl(path)
    }

    implicitHeight: shellColumn.implicitHeight
    onScreensChanged: {
        if (selectedOutput && !screens.some(screen => screen.name === selectedOutput))
            selectedOutput = ""
    }

    function stageValue(key: string, value: var): void {
        if (stale || !Object.prototype.hasOwnProperty.call(committed, key)) return
        if (key === "lockStyle" && !["dashboard", "cinematic", "minimal"].includes(value)) return
        if (key === "lockPrivate") value = Boolean(value)
        if (key === "lockWallpaperDim") {
            if (!Number.isFinite(Number(value))) return
            value = Math.max(0, Math.min(0.9, Number(value)))
        }
        if (!draft) draftBaseline = Object.assign({}, committed)
        const next = Object.assign({}, draft ?? committed)
        next[key] = value
        if (JSON.stringify(next) === JSON.stringify(draftBaseline)) {
            discard()
            return
        }
        draft = next
    }

    function discard(): void {
        draft = null
        draftBaseline = null
    }

    function applyDraft(): void {
        if (!dirty || stale) return
        const next = Object.assign({}, draft)
        discard()
        ValoraConfig.editGroup(next)
    }

    function controlTarget(key: string): var {
        switch (key) {
        case "lockStyle": return layoutChoice
        case "lockPrivate": return privacySwitch
        case "lockWallpaperDim": return dimSlider
        default: return null
        }
    }

    ColumnLayout {
        id: shellColumn
        width: parent.width
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            ValoraSettingsChoice {
                id: outputChoice
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                enabled: root.screens.length > 0
                Accessible.name: qsTr("Display")
                model: root.screens.map(screen => ({ id: screen.name, label: screen.name, icon: "monitor" }))
                currentIndex: model.findIndex(option => option.id === root.selectedScreen?.name)
                onActivated: index => root.selectedOutput = model[index].id
            }

            ValoraActionButton {
                label: root.enlarged ? qsTr("Shrink preview") : qsTr("Enlarge preview")
                icon: root.enlarged ? "zoom_out" : "zoom_in"
                Layout.maximumWidth: Math.max(90, root.width * 0.52)
                visible: root.canZoom
                onTriggered: root.enlarged = !root.enlarged
            }
        }

        ValoraSurface {
            Layout.fillWidth: true
            implicitHeight: canvas.implicitHeight + 20
            idleColor: ValoraTheme.surfaceDeep
            surfaceRadius: ValoraTheme.radiusLarge
            showInnerRim: false

            ValoraPreviewFrame {
                id: canvas
                readonly property real availableWidth: Math.max(1, parent.width - 20)
                readonly property real idealHeight: availableWidth * root.screenHeight / root.screenWidth
                implicitHeight: Math.max(1, Math.min(idealHeight, root.enlarged ? 420 : 240))
                height: implicitHeight
                width: Math.min(availableWidth, implicitHeight * root.screenWidth / root.screenHeight)
                anchors.centerIn: parent
                wallpaper: root.previewWallpaper
                resolution: Math.max(300, Math.min(820, Math.round(width * 2)))
                shadeGradient: ValoraLockTint { dim: root.shownValues.lockWallpaperDim }

                Behavior on implicitHeight {
                    enabled: canvas.visible && root.inViewport && ValoraMotion.panelTransformEnabled
                    NumberAnimation { duration: ValoraMotion.panelEnterDuration; easing.type: ValoraMotion.easeEmphasized }
                }

                ValoraTimeSource {
                    id: clock
                    running: stage.visible
                }

                ValoraLockStage {
                    id: stage
                    anchors.centerIn: parent
                    viewportWidth: root.screenWidth
                    viewportHeight: root.screenHeight
                    visible: root.inViewport
                    enabled: false
                    preview: true
                    previewLayout: root.shownValues.lockStyle
                    previewPrivate: root.shownValues.lockPrivate
                    entered: true
                    now: clock.now
                    scale: Math.max(0, Math.min(canvas.width / viewportWidth, canvas.height / viewportHeight))
                    controls: [
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 52
                            radius: 14
                            color: ValoraTheme.surfaceHover
                            border.color: ValoraTheme.accentBorder
                            ValoraIcon {
                                anchors.centerIn: parent
                                text: stage.privateMode ? "shield" : "lock"
                                color: ValoraTheme.textMuted
                                iconSize: 24
                            }
                        },
                        Item { Layout.preferredHeight: 32 }
                    ]
                }
            }
        }

        ValoraSurface {
            Layout.fillWidth: true
            implicitHeight: editor.implicitHeight + 24
            idleColor: ValoraTheme.surfaceDeep
            surfaceRadius: ValoraTheme.radiusLarge
            showInnerRim: false

            ColumnLayout {
                id: editor
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: 12
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    ValoraLabel {
                        Layout.fillWidth: true
                        text: qsTr("Lock layout")
                    }
                    ValoraSettingsChoice {
                        id: layoutChoice
                        Layout.preferredWidth: Math.min(170, editor.width * 0.52)
                        enabled: !root.stale
                        Accessible.name: qsTr("Lock layout")
                        model: [
                            { label: qsTr("Dashboard"), id: "dashboard" },
                            { label: qsTr("Cinematic"), id: "cinematic" },
                            { label: qsTr("Minimal"), id: "minimal" }
                        ]
                        currentIndex: model.findIndex(option => option.id === root.shownValues.lockStyle)
                        onActivated: index => root.stageValue("lockStyle", model[index].id)
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    ValoraLabel {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        text: qsTr("Private lock screen")
                    }
                    ValoraSwitch {
                        id: privacySwitch
                        checked: root.shownValues.lockPrivate
                        enabled: !root.stale
                        Accessible.role: Accessible.CheckBox
                        Accessible.name: qsTr("Private lock screen")
                        Accessible.checked: checked
                        Accessible.onPressAction: if (enabled) toggled(!checked)
                        onToggled: value => root.stageValue("lockPrivate", value)
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    ValoraLabel {
                        Layout.fillWidth: true
                        text: qsTr("Dimming")
                    }
                    ValoraSlider {
                        id: dimSlider
                        Layout.preferredWidth: Math.min(160, editor.width * 0.35)
                        from: 0
                        to: 0.9
                        stepSize: 0.05
                        value: root.shownValues.lockWallpaperDim
                        enabled: !root.stale
                        Accessible.name: qsTr("Dimming")
                        onMoved: value => root.stageValue("lockWallpaperDim", value)
                    }
                    ValoraLabel {
                        text: Math.round(root.shownValues.lockWallpaperDim * 100) + "%"
                        color: ValoraTheme.textMuted
                    }
                }

                ValoraLabel {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    text: root.stale ? qsTr("Settings changed elsewhere. Discard this preview to continue.")
                        : root.dirty ? qsTr("Preview only. Apply to use on all displays.")
                        : qsTr("Preview the lock screen without locking your session.")
                    color: root.stale ? ValoraTheme.error : ValoraTheme.textMuted
                }

                RowLayout {
                    Layout.alignment: Qt.AlignRight
                    spacing: 6
                    ValoraActionButton {
                        label: qsTr("Cancel")
                        icon: "close"
                        enabled: root.draft !== null
                        onTriggered: root.discard()
                    }
                    ValoraActionButton {
                        label: qsTr("Apply")
                        icon: "check"
                        emphasized: true
                        enabled: root.dirty && !root.stale
                        onTriggered: root.applyDraft()
                    }
                }
            }
        }
    }
}
