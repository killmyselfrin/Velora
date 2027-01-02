pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.modules.valora.config
import qs.modules.valora.services
import "config/LockComposition.js" as Composition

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
        lockWallpaperDim: ValoraConfig.lockWallpaperDim,
        lockOutputCompositions: ValoraConfig.lockOutputCompositions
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
    readonly property string displayKey: selectedScreen?.name ?? ""
    readonly property var displayComposition: Composition.forScreen(shownValues.lockOutputCompositions, displayKey)
    readonly property bool separateStyle: displayComposition.style !== undefined
    readonly property string shownStyle: separateStyle ? displayComposition.style : shownValues.lockStyle
    readonly property real shownDim: separateStyle ? displayComposition.dim : shownValues.lockWallpaperDim
    property string selectedWidget: ""
    onDisplayKeyChanged: selectedWidget = ""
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

    function editDisplay(entry): void {
        if (stale || !displayKey) return
        const next = Object.assign({}, shownValues.lockOutputCompositions)
        next[displayKey] = entry
        stageValue("lockOutputCompositions", Composition.sanitize(next))
    }

    function toggleSeparateStyle(enabled): void {
        const entry = Object.assign({}, displayComposition)
        if (enabled) {
            entry.style = shownValues.lockStyle
            entry.dim = shownValues.lockWallpaperDim
        } else {
            delete entry.style
            delete entry.dim
        }
        editDisplay(entry)
    }

    function setDisplayStyle(key, value): void {
        if (separateStyle) {
            const entry = Object.assign({}, displayComposition)
            entry[key] = value
            editDisplay(entry)
        } else {
            stageValue(key === "style" ? "lockStyle" : "lockWallpaperDim", value)
        }
    }

    function moveWidget(key, x, y): bool {
        if (!displayKey || stale || !Composition.keys.includes(key) || !Number.isFinite(x) || !Number.isFinite(y))
            return false
        const positions = Object.assign({}, displayComposition.positions)
        positions[key] = { x: Composition.coordinate(x), y: Composition.coordinate(y) }
        const layout = stage.compositionFor(positions)
        if (!layout.valid || !layout.active.includes(key)) return false
        const entry = Object.assign({}, displayComposition, { positions })
        editDisplay(entry)
        return true
    }

    function nudgeWidget(key, x, y, dx, dy): void {
        // A default clock starts in the protected centre. Arrow navigation
        // finds the next legal position rather than trapping the user there.
        for (let i = 1; i <= 70; ++i) {
            const nx = x + dx * i
            const ny = y + dy * i
            if (nx < 0 || nx > 1 || ny < 0 || ny > 1) return
            if (moveWidget(key, nx, ny)) return
        }
    }

    function resetPositions(): void {
        const entry = Object.assign({}, displayComposition)
        delete entry.positions
        editDisplay(entry)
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
                objectName: "lockEditorCanvas"
                readonly property real availableWidth: Math.max(1, parent.width - 20)
                readonly property real idealHeight: availableWidth * root.screenHeight / root.screenWidth
                implicitHeight: Math.max(1, Math.min(idealHeight, root.enlarged ? 420 : 240))
                height: implicitHeight
                width: Math.min(availableWidth, implicitHeight * root.screenWidth / root.screenHeight)
                anchors.centerIn: parent
                wallpaper: root.previewWallpaper
                resolution: Math.max(300, Math.min(820, Math.round(width * 2)))
                shadeGradient: ValoraLockTint { dim: root.shownDim }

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
                    previewLayout: root.shownStyle
                    previewPrivate: root.shownValues.lockPrivate
                    previewDim: root.shownDim
                    previewPositions: root.displayComposition.positions ?? ({})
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

                // Separate from the disabled stage. Only visual widget handles
                // receive input, never media actions or authentication controls.
                Repeater {
                    model: Composition.keys
                    delegate: Item {
                        id: handle
                        required property string modelData
                        readonly property rect box: stage.handleRect(modelData)
                        readonly property string title: modelData === "clock" ? qsTr("Clock")
                            : modelData === "information" ? qsTr("System information") : qsTr("Notifications")
                        objectName: "lockMove-" + modelData
                        visible: root.inViewport && !!root.displayKey && box.width > 0 && box.height > 0
                            && (modelData === "clock" || stage.sidesReady && (stage.customMode || stage.reveal >= 0.999))
                        enabled: !root.stale
                        x: (canvas.width - stage.width * stage.scale) / 2 + box.x * stage.scale
                        y: (canvas.height - stage.height * stage.scale) / 2 + box.y * stage.scale
                        width: box.width * stage.scale
                        height: box.height * stage.scale

                        Rectangle {
                            anchors.fill: parent
                            radius: Math.min(7, height / 3)
                            color: "transparent"
                            border.color: pointer.pressed || pointer.containsMouse || handle.activeFocus
                                || root.selectedWidget === handle.modelData ? ValoraTheme.accent : ValoraTheme.borderStrong
                        }
                        Rectangle {
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.margins: 2
                            width: 18; height: 18; radius: 5
                            color: ValoraTheme.surfaceRaised
                            visible: pointer.containsMouse || handle.activeFocus || root.selectedWidget === handle.modelData
                            ValoraIcon {
                                anchors.centerIn: parent
                                text: "drag_indicator"
                                iconSize: 13
                                color: ValoraTheme.accent
                            }
                        }
                        MouseArea {
                            id: pointer
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                            preventStealing: true
                            property point grabOffset
                            property string dragDisplay
                            onPressed: mouse => {
                                dragDisplay = root.displayKey
                                root.selectedWidget = handle.modelData
                                handle.forceActiveFocus()
                                const point = pointer.mapToItem(canvas, mouse.x, mouse.y)
                                grabOffset = Qt.point(point.x - handle.x - handle.width / 2,
                                                      point.y - handle.y - handle.height / 2)
                            }
                            onPositionChanged: mouse => {
                                if (!pressed || dragDisplay !== root.displayKey) return
                                const point = pointer.mapToItem(canvas, mouse.x, mouse.y)
                                root.moveWidget(handle.modelData, (point.x - grabOffset.x) / canvas.width,
                                                (point.y - grabOffset.y) / canvas.height)
                            }
                        }
                        activeFocusOnTab: enabled
                        Accessible.role: Accessible.Button
                        Accessible.name: title
                        Accessible.description: qsTr("Drag or use the arrow keys to move")
                        Keys.onPressed: event => {
                            const step = event.modifiers & Qt.ShiftModifier ? 0.05 : 0.015
                            const dx = event.key === Qt.Key_Left ? -step : event.key === Qt.Key_Right ? step : 0
                            const dy = event.key === Qt.Key_Up ? -step : event.key === Qt.Key_Down ? step : 0
                            if (!dx && !dy) return
                            root.selectedWidget = handle.modelData
                            root.nudgeWidget(handle.modelData,
                                             (handle.x + handle.width / 2) / canvas.width,
                                             (handle.y + handle.height / 2) / canvas.height, dx, dy)
                            event.accepted = true
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            ValoraLabel {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                color: stage.composition.valid ? ValoraTheme.textMuted : ValoraTheme.error
                text: !stage.composition.valid ? qsTr("Saved positions do not fit this display. Using the default layout.")
                    : qsTr("Drag the clock and side cards on this display. The unlock area stays fixed.")
            }
            ValoraActionButton {
                label: qsTr("Reset positions")
                icon: "restart_alt"
                enabled: !root.stale && !!root.displayComposition.positions
                Layout.maximumWidth: Math.max(100, root.width * 0.45)
                onTriggered: root.resetPositions()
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
                        wrapMode: Text.Wrap
                        text: qsTr("Separate display style")
                    }
                    ValoraSwitch {
                        checked: root.separateStyle
                        enabled: !!root.displayKey && !root.stale
                        Accessible.role: Accessible.CheckBox
                        Accessible.name: qsTr("Separate display style")
                        Accessible.checked: checked
                        Accessible.onPressAction: if (enabled) toggled(!checked)
                        onToggled: value => root.toggleSeparateStyle(value)
                    }
                }
                ValoraLabel {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    color: ValoraTheme.textMuted
                    text: qsTr("Style and dimming follow global settings unless a separate display style is enabled. Privacy applies to every display.")
                }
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
                        currentIndex: model.findIndex(option => option.id === root.shownStyle)
                        onActivated: index => root.setDisplayStyle("style", model[index].id)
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
                        value: root.shownDim
                        enabled: !root.stale
                        Accessible.name: qsTr("Dimming")
                        onMoved: value => root.setDisplayStyle("dim", value)
                    }
                    ValoraLabel {
                        text: Math.round(root.shownDim * 100) + "%"
                        color: ValoraTheme.textMuted
                    }
                }

                ValoraLabel {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    text: root.stale ? qsTr("Settings changed elsewhere. Discard this preview to continue.")
                        : root.dirty ? qsTr("Preview only. Apply to save display positions and style.")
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
