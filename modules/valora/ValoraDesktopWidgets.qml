pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.modules.valora.config
import "ValoraPanelPlacement.js" as Placement

Item {
    id: root

    property var screen
    property bool shown: true
    property bool ambientMotionAllowed: true
    property int sideClearance: 0

    function railX(right: bool, columnWidth: real): real {
        const margin = right === ValoraConfig.barRight ? Math.max(edge, sideClearance) : edge
        const inset = Placement.railInset(margin, width, railScale)
        return right ? width - columnWidth - inset : inset
    }

    readonly property bool compact: ValoraConfig.desktopWidgetsCompact || width < 1280
    readonly property int edge: compact ? 28 : 44
    readonly property int cardWidth: compact ? 226 : 278
    readonly property string layoutPreset: ValoraConfig.desktopWidgetsLayout
    readonly property string monitorName: String(root.screen?.name ?? "default")
    readonly property var initial: root.layoutPreset === "free"
        ? ValoraDesktopWidgetRegistry.initialLayout(width, height, ValoraConfig) : null
    readonly property bool desktopEditActive: root.shown && root.layoutPreset === "free" && !ValoraState.screenLocked
        && ValoraState.desktopWidgetEditMode
        && ValoraState.desktopWidgetEditScreenName === root.monitorName
    readonly property var editorGeometry: Placement.desktopEditor(width, height,
        ValoraConfig.barVertical, ValoraConfig.barRight, ValoraConfig.barBottom,
        ValoraConfig.barHeight, ValoraConfig.dockEnabled, ValoraConfig.dockHeight)
    readonly property bool flying: root.shown && !ValoraState.screenLocked && ValoraConfig.desktopWidgetVela
        && !root.desktopEditActive && ValoraMotion.transformMotionEnabled
    Loader {
        active: root.flying
        z: 3
        anchors.fill: parent
        scale: 1 / root.scale
        sourceComponent: Item {
            id: sky
            // Keep the landing point while large panels cover the desktop.
            readonly property bool inFlight: visible && root.ambientMotionAllowed && !perch.running && !ValoraStartupState.introVisible
                && !ValoraState.settingsOpen
                && !ValoraState.overviewOpen && !ValoraState.regionSelectorOpen
            readonly property var home: ValoraConfig.desktopWidgetPlacement(root.monitorName, "vela", root.initial)
            readonly property real margin: Math.min(width / 2, height / 2, 60 + 96 * insect.scale)
            property real px: width * (home?.x ?? 0.5)
            property real py: height * (home?.y ?? 0.4)
            property real vx: 0
            property real vy: 0
            // Keep the landing point reachable after a mode change or rotation.
            property real targetU: 0.5
            property real targetV: 0.5
            readonly property real destX: margin + targetU * (width - 2 * margin)
            readonly property real destY: margin + targetV * (height - 2 * margin)
            property real heading: 0
            property real bank: 0
            property real elapsed: 0
            property real rest: 0
            property real glide: 0
            property real burst: 0
            property real speed: 170
            property bool seeking: false

            function fly(dt) {
                if (width <= 0 || height <= 0) return
                elapsed += dt
                rest = Math.max(0, rest - dt)
                glide = Math.max(0, glide - dt)
                burst -= dt
                if (!seeking && !rest) {
                    targetU = Math.random()
                    targetV = Math.random()
                    speed = Math.min(350, Math.max(140, width * 0.17)) * (0.72 + Math.random() * 0.58)
                    seeking = true
                    glide = 0
                    burst = 0.6
                }
                const dx = destX - px, dy = destY - py
                const distance = Math.hypot(dx, dy)
                if (seeking && distance < 24) {
                    seeking = false
                    rest = Math.random() < 0.38 ? 0.8 + Math.random() * 1.8 : 0
                }
                if (burst <= 0) {
                    glide = 0.14 + Math.random() * 0.28
                    burst = glide + 0.45 + Math.random() * 0.72
                }
                // Vary steering across the direction of travel, easing off near a landing.
                const turn = Math.min(1, distance / 140) * (0.48 * Math.sin(elapsed * 4.7) + 0.21 * Math.sin(elapsed * 8.3))
                const rate = seeking ? Math.min(speed, distance * 3.8) / Math.max(1, distance) : 0
                const response = 1 - Math.exp(-dt * (glide && seeking ? 2 : 7))
                vx += ((dx - dy * turn) * rate - vx) * response
                vy += ((dy + dx * turn) * rate + (glide && seeking ? 84 : 0) - vy) * response
                px = Math.max(margin, Math.min(width - margin, px + vx * dt))
                py = Math.max(margin, Math.min(height - margin, py + vy * dt))
                const angle = Math.atan2(vx, -vy) - heading
                const delta = Math.hypot(vx, vy) > 18 ? Math.atan2(Math.sin(angle), Math.cos(angle)) : 0
                heading += delta * (1 - Math.exp(-dt * 8))
                bank += (Math.max(-24, Math.min(24, delta * 32)) - bank) * response
            }

            FrameAnimation {
                running: sky.inFlight
                onTriggered: {
                    sky.fly(Math.min(0.05, frameTime))
                    insect.advanceStroke(frameTime)
                    if (sky.rest > 0 && Math.hypot(sky.vx, sky.vy) < 20)
                        perch.start()
                }
            }
            Timer {
                id: perch
                interval: 6000
                onTriggered: sky.rest = 0
            }
            ValoraDesktopVelaWidget {
                id: insect
                width: 154
                height: 138
                flutter: sky.inFlight
                externalClock: true
                motionAllowed: root.ambientMotionAllowed
                airborne: true
                gliding: sky.glide > 0
                resting: sky.rest > 0
                effort: Math.min(1, Math.hypot(sky.vx, sky.vy) / 280)
                tilt: sky.bank
                scale: (0.5 + 0.07 * effort) * (sky.home?.size ?? 1) * ValoraConfig.desktopWidgetsScale
                // Position stays on screen even when the frame clock is stopped at rest.
                x: Math.max(sky.margin, Math.min(sky.width - sky.margin, sky.px)) - width / 2
                y: Math.max(sky.margin, Math.min(sky.height - sky.margin, sky.py)) - height / 2 - 3 * effort * Math.sin(beat)
                rotation: sky.heading * 180 / Math.PI
            }
        }
    }
    readonly property Item editor: editGridLoader.item
    readonly property int editGridStep: editor?.gridStep ?? 32

    Keys.onPressed: event => {
        if (!root.desktopEditActive || !root.editor) return
        if (event.key === Qt.Key_Escape) {
            if (root.editor.busy) root.editor.selectedItem.editingInteraction = false
            else ValoraState.desktopWidgetEditMode = false
            event.accepted = true
        } else {
            root.editor.handleKey(event)
        }
    }

    readonly property var composition: ValoraConfig.sanitizeDesktopWidgetComposition(ValoraConfig.desktopWidgetComposition)
    readonly property var primaryWidgetIds: root.composition.primary
    readonly property var secondaryWidgetIds: root.composition.secondary

    // Expose exact input geometry to the desktop PanelWindow mask. The mask
    // covers only widgets, so empty wallpaper remains right-clickable.
    readonly property real requestedScale: root.layoutPreset === "free" ? 1 : ValoraConfig.desktopWidgetsScale
    readonly property int railTop: compact ? 68 : 82
    readonly property int railBottom: ValoraConfig.dockEnabled ? (compact ? 96 : 112) : edge
    readonly property real railScale: root.layoutPreset === "free" ? 1 : Placement.fitRails(
        root.requestedScale, root.layoutPreset === "balanced",
        width - edge - Math.max(edge, sideClearance), height - railTop - railBottom,
        primaryColumn.width, primaryColumn.height, secondaryColumn.width, secondaryColumn.height)
    readonly property real railOffsetX: (root.width - root.width * root.railScale) / 2
    readonly property real railOffsetY: (root.height - root.height * root.railScale) / 2
    readonly property bool acceptsInput: shown && visible
    readonly property bool railInput: acceptsInput && layoutPreset !== "free"
    readonly property rect primaryHitRect: Qt.rect(
        root.railOffsetX + primaryColumn.x * root.railScale,
        root.railOffsetY + primaryColumn.y * root.railScale,
        root.railInput ? primaryColumn.width * root.railScale : 0,
        root.railInput ? primaryColumn.height * root.railScale : 0)
    readonly property rect secondaryHitRect: Qt.rect(
        root.railOffsetX + secondaryColumn.x * root.railScale,
        root.railOffsetY + secondaryColumn.y * root.railScale,
        root.railInput ? secondaryColumn.width * root.railScale : 0,
        root.railInput ? secondaryColumn.height * root.railScale : 0)

    function freeHitRect(id: string): rect {
        if (!root.acceptsInput || root.layoutPreset !== "free" || (id === "vela" && root.flying))
            return Qt.rect(0, 0, 0, 0)
        // A face can change height after loading, on a track switch or
        // when lyrics become available. Read the actual delegate so the
        // input region follows its geometry, including fractional scale.
        const index = ValoraDesktopWidgetRegistry.widgetIds.indexOf(id)
        const item = index >= 0 && index < freeWidgets.count ? freeWidgets.itemAt(index) : null
        if (!item || !item.visible || item.height <= 0)
            return Qt.rect(0, 0, 0, 0)
        const zoom = freeLayer.scale
        return Qt.rect(item.x * zoom + freeLayer.x,
            item.y * zoom + freeLayer.y,
            item.width * item.scale * zoom, item.height * item.scale * zoom)
    }

    function showFace(id: string, free: bool): bool {
        return root.shown && (root.layoutPreset === "free") === free
            && !(root.flying && id === "vela")
            && !(id === "context" && ValoraState.mediaOverlayOutput === root.monitorName
                && !root.desktopEditActive)
    }

    function openWidgetContext(widgetId: string, x: real, y: real): void {
        if (root.shown)
            ValoraState.openDesktopMenu(root.screen, x, y, widgetId)
    }

    // The visibility fade belongs to the canvas. The user's opacity applies
    // to the card material, never to the clock, cover art, lyrics or Vela.
    readonly property real cardOpacity: root.desktopEditActive ? 1 : ValoraConfig.desktopWidgetsOpacity
    opacity: shown ? 1 : 0
    // In free mode the global scale is applied per widget, so coordinate
    // clamping still uses the physical monitor bounds, not a scaled canvas.
    scale: root.railScale
    transformOrigin: Item.Center
    // Hide the tree without unloading its faces or resetting Vela's flight.
    visible: opacity > 0 && !ValoraSettingsRouter.covers(monitorName)

    Behavior on opacity {
        enabled: ValoraMotion.enabled
        NumberAnimation {
            duration: ValoraMotion.standard
            easing.type: ValoraMotion.easeStandard
        }
    }

    // Free mode is additive. Keep the rail layout and its saved order intact
    // so returning to Balanced/Left/Right never changes previous preferences.
    Item {
        id: freeLayer
        width: root.width
        height: root.height
        transformOrigin: Item.TopLeft
        scale: root.desktopEditActive ? root.editorGeometry.scale : 1
        x: root.desktopEditActive ? root.editorGeometry.x : 0
        y: root.desktopEditActive ? root.editorGeometry.y : 0
        Behavior on scale {
            enabled: ValoraMotion.panelTransformEnabled
            NumberAnimation { duration: ValoraMotion.panelEnterDuration; easing.type: ValoraMotion.easeEnter }
        }
        Behavior on x {
            enabled: ValoraMotion.panelTransformEnabled
            NumberAnimation { duration: ValoraMotion.panelEnterDuration; easing.type: ValoraMotion.easeEnter }
        }
        Behavior on y {
            enabled: ValoraMotion.panelTransformEnabled
            NumberAnimation { duration: ValoraMotion.panelEnterDuration; easing.type: ValoraMotion.easeEnter }
        }
        visible: root.layoutPreset === "free"

        Repeater {
            id: freeWidgets
            model: ValoraDesktopWidgetRegistry.widgetIds

            delegate: Item {
                id: placedWidget
                required property var modelData

                readonly property string widgetId: String(modelData)
                readonly property var definition: ValoraDesktopWidgetRegistry.definition(widgetId)
                readonly property var placement: ValoraConfig.desktopWidgetPlacement(root.monitorName, widgetId, root.initial)
                readonly property real itemSize: placement?.size ?? 1
                property bool editingInteraction: false
                property real workingX: 0
                property real workingY: 0
                property real workingSize: 1
                property real pointerStartX: 0
                property real pointerStartY: 0
                property real originX: 0
                property real originY: 0
                property real originSize: 1
                property real resizeReferenceWidth: 1
                property real resizeReferenceHeight: 1

                readonly property bool editMode: root.desktopEditActive
                readonly property bool selected: ValoraState.desktopWidgetEditWidgetId === widgetId
                readonly property real renderedScale: (editingInteraction ? workingSize : itemSize)
                    * ValoraConfig.desktopWidgetsScale
                readonly property real travelX: Math.max(0, root.width - width * renderedScale)
                readonly property real travelY: Math.max(0, root.height - height * renderedScale)

                width: Math.max(1, Math.min(
                    (root.width - 32) / Math.max(0.01, renderedScale),
                    definition?.freeWidth ?? 280))
                height: widgetContent.implicitHeight
                scale: renderedScale
                transformOrigin: Item.TopLeft
                readonly property bool snapping: editingInteraction && !resizing && !!root.editor?.gridVisible
                readonly property bool centeredX: snapping && Math.abs(workingX - travelX / 2) <= 8
                readonly property bool centeredY: snapping && Math.abs(workingY - travelY / 2) <= 8
                readonly property real snapX: centeredX ? travelX / 2 : !snapping ? workingX
                    : Math.min(travelX, Math.round(workingX / root.editGridStep) * root.editGridStep)
                readonly property real snapY: centeredY ? travelY / 2 : !snapping ? workingY
                    : Math.min(travelY, Math.round(workingY / root.editGridStep) * root.editGridStep)
                property bool resizing: false
                property var originLayout: null
                onEditingInteractionChanged: if (!editingInteraction) originLayout = null
                x: editingInteraction ? snapX : travelX * (placement?.x ?? 0)
                y: editingInteraction ? snapY : travelY * (placement?.y ?? 0)
                onEditModeChanged: if (!editMode) editingInteraction = false
                z: editMode && selected ? 5 : 1

                function beginInteraction(px: real, py: real): void {
                    ValoraState.desktopWidgetEditWidgetId = widgetId
                    originLayout = ValoraConfig.desktopWidgetFreeLayouts[root.monitorName] ?? null
                    resizing = false
                    workingX = x
                    workingY = y
                    workingSize = itemSize
                    pointerStartX = px
                    pointerStartY = py
                    originX = x
                    originY = y
                    originSize = itemSize
                    resizeReferenceWidth = Math.max(1, width * renderedScale)
                    resizeReferenceHeight = Math.max(1, height * renderedScale)
                    editingInteraction = true
                    root.forceActiveFocus()
                }

                function moveTo(px: real, py: real): void {
                    if (!editingInteraction)
                        return
                    workingX = Math.max(0, Math.min(travelX, originX + px - pointerStartX))
                    workingY = Math.max(0, Math.min(travelY, originY + py - pointerStartY))
                }

                function resizeTo(px: real, py: real): void {
                    if (!editingInteraction)
                        return
                    resizing = true
                    const dx = (px - pointerStartX) / resizeReferenceWidth
                    const dy = (py - pointerStartY) / resizeReferenceHeight
                    const delta = Math.abs(dx) >= Math.abs(dy) ? dx : dy
                    workingSize = Math.max(0.65, Math.min(1.4, originSize * (1 + delta)))
                    workingX = Math.max(0, Math.min(travelX, originX))
                    workingY = Math.max(0, Math.min(travelY, originY))
                }

                function finishInteraction(): void {
                    if (!editingInteraction)
                        return
                    const changed = workingX !== originX || workingY !== originY || workingSize !== originSize
                    if (changed && editMode && root.editor && selected
                            && originLayout === (ValoraConfig.desktopWidgetFreeLayouts[root.monitorName] ?? null)) {
                        const xFraction = travelX > 0 ? snapX / travelX : placement.x
                        const yFraction = travelY > 0 ? snapY / travelY : placement.y
                        root.editor.capture("layout", () => ValoraConfig.setDesktopWidgetPlacement(
                            root.monitorName, widgetId, xFraction, yFraction, workingSize, root.initial))
                    }
                    editingInteraction = false
                }

                ValoraDesktopWidgetHost {
                    id: widgetContent
                    anchors.left: parent.left
                    anchors.right: parent.right
                    widgetId: placedWidget.widgetId
                    cardOpacity: root.cardOpacity
                    reserveSpace: true
                    compact: root.compact
                    shown: root.showFace(placedWidget.widgetId, true)
                    onWidgetMenuRequested: (id, px, py) => root.openWidgetContext(id, px, py)
                }

                // The edit handles belong to the actual widget, never a proxy
                // in a settings or gallery window.
                Rectangle {
                    anchors.fill: parent
                    visible: placedWidget.editMode && widgetContent.visible
                    radius: 12
                    color: "transparent"
                    border.width: placedWidget.selected ? 2 : 0
                    border.color: placedWidget.selected ? ValoraTheme.accent : ValoraTheme.accentBorder
                    z: 7

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton
                        cursorShape: Qt.SizeAllCursor
                        onPressed: mouse => {
                            const p = mapToItem(freeLayer, mouse.x, mouse.y)
                            placedWidget.beginInteraction(p.x, p.y)
                        }
                        onPositionChanged: mouse => {
                            if (!pressed)
                                return
                            const p = mapToItem(freeLayer, mouse.x, mouse.y)
                            placedWidget.moveTo(p.x, p.y)
                        }
                        onReleased: placedWidget.finishInteraction()
                        onCanceled: placedWidget.editingInteraction = false
                    }

                    Rectangle {
                        visible: placedWidget.selected
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        width: 25
                        height: 25
                        radius: 8
                        color: ValoraTheme.accent
                        border.color: ValoraTheme.surfaceDeep

                        ValoraIcon {
                            anchors.centerIn: parent
                            text: "open_in_full"
                            iconSize: 14
                            color: ValoraTheme.background
                        }

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton
                            cursorShape: Qt.SizeFDiagCursor
                            onPressed: mouse => {
                                const p = mapToItem(freeLayer, mouse.x, mouse.y)
                                placedWidget.beginInteraction(p.x, p.y)
                            }
                            onPositionChanged: mouse => {
                                if (!pressed)
                                    return
                                const p = mapToItem(freeLayer, mouse.x, mouse.y)
                                placedWidget.resizeTo(p.x, p.y)
                            }
                            onReleased: placedWidget.finishInteraction()
                            onCanceled: placedWidget.editingInteraction = false
                        }
                    }
                }
            }
        }
    }

    // The grid is completely unloaded outside editing sessions, so
    // normal desktop rendering does not keep a fullscreen QML grid alive.
    Loader {
        id: editGridLoader
        anchors.fill: parent
        z: 30
        active: root.desktopEditActive
        visible: active
        // Loading by URL avoids a hard QML type dependency during shell
        // startup. A missing/broken edit-only file must not crash Valora.
        source: active ? Qt.resolvedUrl("ValoraDesktopEditGrid.qml") : ""

        onStatusChanged: {
            if (status === Loader.Error && root.desktopEditActive) {
                console.warn("[Valora] Desktop grid failed to load; leaving edit mode")
                ValoraState.desktopWidgetEditMode = false
            }
        }
    }

    Binding {
        target: editGridLoader.item
        property: "selectedItem"
        value: {
            const index = ValoraDesktopWidgetRegistry.widgetIds.indexOf(ValoraState.desktopWidgetEditWidgetId)
            return index >= 0 && index < freeWidgets.count ? freeWidgets.itemAt(index) : null
        }
        when: editGridLoader.item !== null
    }

    Binding {
        target: editGridLoader.item
        property: "editing"
        value: root.desktopEditActive
        when: editGridLoader.item !== null
    }

    Binding {
        target: editGridLoader.item
        property: "initial"
        value: root.initial
        when: editGridLoader.item !== null
    }

    Binding {
        target: editGridLoader.item
        property: "monitorName"
        value: root.monitorName
        when: editGridLoader.item !== null
    }

    Connections {
        target: editGridLoader.item
        ignoreUnknownSignals: true
        function onDoneRequested(): void {
            ValoraState.desktopWidgetEditMode = false
        }
    }

    Binding {
        target: editGridLoader.item
        property: "canvas"
        value: freeLayer
        when: editGridLoader.item !== null
    }

    Binding {
        target: editGridLoader.item
        property: "geometry"
        value: root.editorGeometry
        when: editGridLoader.item !== null
    }

    ColumnLayout {
        id: primaryColumn
        visible: root.layoutPreset !== "free"

        x: root.railX(root.layoutPreset === "right", width)
        y: Placement.railInset(root.railTop, root.height, root.railScale)
        width: Math.min(root.compact ? 350 : 480, parent.width * 0.42)
        spacing: root.compact ? 8 : 9

        Repeater {
            model: root.primaryWidgetIds

            delegate: ValoraDesktopWidgetHost {
                required property var modelData

                widgetId: String(modelData)
                cardOpacity: root.cardOpacity
                compact: root.compact
                shown: root.showFace(widgetId, false)
                onWidgetMenuRequested: (id, x, y) => root.openWidgetContext(id, x, y)
            }
        }
    }

    ColumnLayout {
        id: secondaryColumn
        visible: root.layoutPreset !== "free"

        x: root.railX(root.layoutPreset !== "left", width)
        y: root.layoutPreset === "balanced"
            ? parent.height - height - Placement.railInset(root.railBottom, root.height, root.railScale)
            : primaryColumn.y + primaryColumn.height + (primaryColumn.height > 0 ? 12 : 0)
        width: root.cardWidth
        spacing: 8

        Repeater {
            model: root.secondaryWidgetIds

            delegate: ValoraDesktopWidgetHost {
                required property var modelData

                widgetId: String(modelData)
                cardOpacity: root.cardOpacity
                compact: root.compact
                shown: root.showFace(widgetId, false)
                onWidgetMenuRequested: (id, x, y) => root.openWidgetContext(id, x, y)
            }
        }
    }
}
