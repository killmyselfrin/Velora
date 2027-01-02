"""Verify first-use placement, persistence, face changes and actual input geometry in Qt."""
import os
from pathlib import Path
import runpy
import shutil
import subprocess
import tempfile

fixture = runpy.run_path(str(Path(__file__).with_name("test-control-radios.py")))
source = fixture["SOURCE"]

CHECK = r"""
import QtQuick
import Quickshell.Hyprland
import qs.modules.valora.config
import qs.modules.valora.services
import "ValoraPanelPlacement.js" as Placement

Window {
    id: win
    width: 800
    height: 540
    visible: true

    ValoraOverviewGroup { id: spaces }
    ValoraWorkspaces { id: bar }
    readonly property Item cursor: Array.from(bar.children).find(c => c instanceof ValoraSelectionHighlight) ?? null
    property Item firstButton
    property real start

    function focusSpace(id) {
        Hyprland.focusedMonitor = { activeWorkspace: { id: id } }
    }

    function checkCursor(id, w, h) {
        const c = cursor
        win.check(c?.visible && c.selected?.workspaceId === id, "missing active workspace " + id)
        const center = c.selected.mapToItem(bar, c.selected.width / 2, c.selected.height / 2)
        win.check(Math.abs(c.x + c.width / 2 - center.x) <= 1
            && Math.abs(c.y + c.height / 2 - center.y) <= 1
            && c.width === w && c.height === h, "misaligned workspace " + id)
    }

    ValoraDesktopWidgets {
        id: desktop
        screen: ({ name: "DP-1" })
        anchors.fill: parent
    }

    function check(ok, label) {
        if (!ok) {
            console.error(label)
            Qt.exit(1)
            throw Error(label)
        }
    }

    function checkCard() {
        const face = ValoraConfig.activeCard
        win.check(face && face.materialOpacity === 0.45 && Math.abs(face.color.a - 0.45) < 0.006,
                  "widget opacity was not applied to the material")
        for (let item = face.label; item; item = item.parent)
            win.check(item.opacity === 1, "an ancestor made the widget label transparent")
    }

    function checkEditorGeometry(w, h, mode) {
        const g = Placement.desktopEditor(w, h, mode === "left" || mode === "right",
            mode === "right", mode === "bottom", 44, true, 68)
        const label = [w, h, mode].join("/")
        win.check(g.panelWidth > 0 && g.panelHeight > 0 && g.scale > 0
            && g.panelX >= 0 && g.panelY >= 0 && g.panelX + g.panelWidth <= w + 0.01
            && g.panelY + g.panelHeight <= h + 0.01, "editor panel outside " + label)
        win.check(g.stacked ? g.panelY >= g.y + g.scale * h
            : g.panelX >= g.x + g.scale * w, "editor overlaps canvas " + label)
    }

    function checkToolbar(editor, expected) {
        const panel = editor.catalogPanel
        function controls(node) {
            let count = 0
            for (const item of node.children) {
                if (!item.visible) continue
                if (item.objectName === "desktopWidgetCatalogAction") {
                    const point = item.mapToItem(panel, 0, 0)
                    win.check(point.x >= -0.5 && point.y >= -0.5
                        && point.x + item.width <= panel.width + 0.5
                        && point.y + item.height <= panel.height + 0.5, "toolbar action clipped")
                    count++
                }
                count += controls(item)
            }
            return count
        }
        win.check(controls(panel) >= expected, "toolbar lost an action")
    }

    function checkPacking(w, h, mode, zoom, vela) {
        const catalog = ValoraDesktopWidgetRegistry
        const options = {
            barVertical: mode === "left" || mode === "right",
            barRight: mode === "right", barBottom: mode === "bottom", barHeight: 44,
            dockEnabled: true, dockHeight: 68, desktopWidgetsScale: zoom, desktopWidgetsCompact: false,
            defaultDesktopWidgetFreePlacements: () => ValoraConfig.defaultDesktopWidgetFreePlacements()
        }
        for (const id of catalog.widgetIds)
            options[catalog.configKey(id)] = id !== "vela" || vela
        const layout = catalog.initialLayout(w, h, options)
        const rects = []
        const scenario = [w, h, mode, zoom, vela].join("/")
        for (const id of catalog.widgetIds) {
            if (!options[catalog.configKey(id)]) continue
            const p = layout[id]
            const width = catalog.definition(id).freeWidth * p.size * zoom
            const height = catalog.faceHeight(id, w < 1280) * p.size * zoom
            const x = p.x * (w - width), y = p.y * (h - height)
            check(p.size >= 0.65 && p.size <= 1.4 && x >= (mode === "left" ? 44 : 0)
                  && y >= (mode === "top" ? 44 : 0) && x + width <= w - (mode === "right" ? 44 : 0)
                  && y + height <= h - 68, scenario + ": clipped " + id)
            for (const r of rects)
                check(r.x + r.w <= x || x + width <= r.x || r.y + r.h <= y || y + height <= r.y,
                      scenario + ": " + id + " overlaps " + r.id)
            rects.push({ x: x, y: y, w: width, h: height, id: id })
        }
    }

    Timer {
        interval: 60
        running: true
        repeat: true
        property int step: 0
        property int firstFrameWaits: 0
        onTriggered: {
            const config = ValoraConfig
            const hit = desktop.freeHitRect("context")
            switch (step++) {
            case 0:
                win.check(spaces.groupStart === 7 && spaces.workspaceIds.join() === "7,8,9,10,11,12"
                    && spaces.columns === 3 && spaces.workspaceForId(9).name === "Work"
                    && spaces.workspaceForId(7) === null, "wrong overview group")
                config.overviewWorkspaceCount = 12
                config.overviewColumns = 1
                Hyprland.focusedMonitor = { activeWorkspace: { id: 25 } }
                win.check(spaces.workspaceIds.length === 12 && spaces.groupStart === 25
                    && spaces.columns === 1, "overview did not follow configuration and focus")
                config.overviewWorkspaceCount = 2
                config.overviewColumns = 4
                win.check(spaces.columns === 2, "more columns than workspaces")
                const legacy = config.sanitizeDesktopWidgetComposition({
                    primary: ["timer", "motto", "context"], secondary: ["motto", "vela", "timer", "clock"]
                })
                const positions = config.sanitizeDesktopWidgetFreePlacements({
                    motto: {x: 0.7}, timer: {x: 0.1, y: 0.3, size: 0.8}
                })
                win.check(legacy.primary.join() === "timer,context"
                    && legacy.secondary.join() === "vela,clock,system,calendar,weather"
                    && positions.timer.x === 0.1 && positions.timer.size === 0.8
                    && !positions.motto && Object.keys(positions).length === 7
                    && !ValoraDesktopWidgetRegistry.definition("motto"), "old profile lost layout")
                for (const [w,h] of [[800,540],[1280,720],[1920,1080]])
                    for (const mode of ["top", "bottom", "left", "right"])
                        for (const zoom of [0.8, 1, 1.25])
                            for (const vela of [false, true])
                                win.checkPacking(w, h, mode, zoom, vela)
                for (const [w,h] of [[853,320],[600,320],[400,320],[540,400],[800,540],[1280,720],[1920,1080]])
                    for (const mode of ["top", "bottom", "left", "right"])
                        win.checkEditorGeometry(w,h,mode)
                win.check(hit.height === 74 && hit.width === 420, "empty player hit area")
                win.check(!desktop.freeHitRect("missing").width && !desktop.freeHitRect("timer").height,
                          "hidden widget captured a click")
                config.playing = true
                config.desktopWidgetsOpacity = 0.45
                break
            case 1:
                win.checkCard()
                win.check(hit.height === 176, "compact player did not acquire its entire hit area")
                const card = config.activeCard
                ValoraSettingsRouter.coveredOutputName = "DP-2"
                win.check(desktop.visible && desktop.freeHitRect("context").height === 176,
                          "settings suspended the wrong output")
                ValoraSettingsRouter.coveredOutputName = "DP-1"
                win.check(!desktop.visible && !desktop.acceptsInput && !desktop.freeHitRect("context").height,
                          "covered free widget still active")
                ValoraSettingsRouter.coveredOutputName = ""
                win.check(desktop.visible && desktop.freeHitRect("context").height === 176
                          && config.activeCard === card, "uncovering the widget recreated its face")
                win.width = 1280
                win.height = 720
                ValoraState.mediaOverlayOutput = "DP-2"
                break
            case 2:
                win.check(hit.height === 360, "player hidden on the wrong screen or bounds stale")
                const neighbours = desktop.initial
                config.setDesktopWidgetPlacement("DP-1", "context", 0.6, 0.2, 0.82, neighbours)
                const saved = config.desktopWidgetFreeLayouts["DP-1"]
                for (const id of ValoraDesktopWidgetRegistry.widgetIds) {
                    if (id === "context") continue
                    for (const key of ["x","y","size"])
                        win.check(saved[id][key] === neighbours[id][key], "drag changed " + id)
                }
                break
            case 3:
                win.check(Math.abs(hit.height - 360 * 0.82) < 0.01
                          && Math.abs(hit.x - (1280 - hit.width) * 0.6) < 0.01, "fractional scale and drag")
                ValoraState.mediaOverlayOutput = "DP-1"
                break
            case 4:
                win.check(hit.height === 0, "overlay left a second player on the same screen")
                config.resetDesktopWidgetFreeLayout("DP-1")
                config.undoControlEdit()
                win.check(config.desktopWidgetFreeLayouts["DP-1"].context.size === 0.82,
                    "reset cannot be undone")
                config.resetDesktopWidgetFreeLayout("DP-1")
                ValoraState.mediaOverlayOutput = ""
                break
            case 5:
                win.check(!config.desktopWidgetFreeLayouts["DP-1"] && hit.height === 360, "layout reset")
                config.desktopWidgetsLayout = "balanced"
                config.playing = false
                break
            case 6:
                win.check(desktop.primaryHitRect.height === 0 && hit.height === 0, "empty rail blocks clicks")
                config.playing = true
                break
            case 7:
                win.checkCard()
                win.check(desktop.primaryHitRect.height === 360 && hit.height === 0, "rail not restored")
                ValoraSettingsRouter.coveredOutputName = "DP-1"
                win.check(!desktop.visible && !desktop.primaryHitRect.height && !desktop.secondaryHitRect.width,
                          "covered rail blocks input")
                ValoraSettingsRouter.coveredOutputName = ""
                win.check(desktop.primaryHitRect.height === 360, "covered rail did not resume")
                win.focusSpace(9)
                break
            case 8:
                win.checkCursor(9, 20, 10)
                win.check(config.iconsBuilt === 0, "dot preset builds hidden application icons")
                win.firstButton = win.cursor.strip.children[0]
                win.start = win.cursor.x
                ValoraMotion.easeEmphasized = Easing.OutQuart
                ValoraMotion.easeStandard = Easing.OutCubic
                ValoraMotion.panelEnterDuration = 1200
                ValoraMotion.transformMotionEnabled = true
                win.focusSpace(11)
                break
            case 9:
                if (win.cursor.x === win.start && firstFrameWaits++ < 4) {
                    step = 9
                    return
                }
                win.check(win.cursor.x > win.start && win.cursor.x < win.cursor.destination.x
                    && win.cursor.width > 20 && win.cursor.width <= 30, "horizontal travel or stretch")
                const previousPosition = win.cursor.bounds.x
                const previousTail = win.cursor.tail
                win.focusSpace(9)
                win.check(win.cursor.bounds.x === previousPosition && win.cursor.tail === previousTail,
                    "reversing a moving indicator jumped to an endpoint")
                win.focusSpace(11)
                ValoraPerformance.gameModeActive = true
                win.checkCursor(11, 20, 10)
                win.check(win.cursor.tail === win.cursor.destination.x, "spring kept an abandoned target")
                ValoraPerformance.gameModeActive = false
                win.checkCursor(11, 20, 10)
                ValoraMotion.transformMotionEnabled = false
                win.focusSpace(14)
                win.checkCursor(14, 20, 10)
                win.check(win.cursor.strip.children[0] === win.firstButton, "group rebuilt all targets")
                bar.orientation = "vertical"
                config.barWorkspaceStyle = "minimal"
                break
            case 10:
                win.checkCursor(14, 3, 12)
                win.start = win.cursor.y
                firstFrameWaits = 0
                ValoraMotion.transformMotionEnabled = true
                win.focusSpace(17)
                break
            case 11:
                if (win.cursor.y === win.start && firstFrameWaits++ < 4) {
                    step = 11
                    return
                }
                win.check(win.cursor.y > win.start && win.cursor.y < win.cursor.destination.y
                    && win.cursor.height > 12 && win.cursor.height <= 18, "vertical travel or stretch")
                ValoraMotion.transformMotionEnabled = false
                win.checkCursor(17, 3, 12)
                bar.compactMode = true
                bar.orientation = "horizontal"
                win.focusSpace(9)
                break
            case 12:
                win.checkCursor(9, 12, 3)
                win.firstButton = win.cursor.selected
                win.focusSpace(10)
                win.check(win.cursor.selected === win.firstButton && bar.workspaceIds.join() === "9,10,11",
                    "compact group lost stable hit targets")
                config.barWorkspaceStyle = "numbers"
                win.focusSpace(9)
                break
            case 13:
                win.check(!win.cursor.visible && config.iconsBuilt > 0, "number preset missing app badge")
                config.desktopWidgetsLayout = "free"
                ValoraState.desktopWidgetEditScreenName = "DP-1"
                ValoraState.desktopWidgetEditWidgetId = "context"
                ValoraState.desktopWidgetEditMode = true
                break
            case 14:
                const editor = desktop.editor
                win.check(editor && editor.selectedItem && editor.monitorName === "DP-1", "no live widget editor")
                const tile = editor.selectedItem
                const geometry = desktop.editorGeometry
                win.check(!geometry.stacked && geometry.scale < 0.9
                    && editor.catalogPanel.x > geometry.x + desktop.width * geometry.scale
                    && editor.catalogPanel.width >= 232
                    && editor.catalogView.count === ValoraDesktopWidgetRegistry.widgetIds.length,
                    "catalog is not a separate unscaled sidebar")
                win.check(Math.abs(hit.x - (tile.x * editor.canvas.scale + editor.canvas.x)) < 0.01,
                    "scaled widget hit region did not follow canvas")
                editor.gridVisible = true
                tile.beginInteraction(tile.x, tile.y)
                tile.finishInteraction()
                win.check(!editor.past.length, "selecting a widget moved it")
                tile.beginInteraction(tile.x, tile.y)
                tile.moveTo(tile.travelX / 2 + 5, 95)
                win.check(tile.centeredX && tile.x === tile.travelX / 2 && tile.y === 96, "live guide and snap")
                tile.finishInteraction()
                win.check(editor.past.length === 1 && editor.placement.x === 0.5
                    && Math.abs(tile.y - 96) < 0.01, "drag differed from preview")
                tile.beginInteraction(0, 0)
                tile.resizeTo(90, 0)
                tile.finishInteraction()
                win.check(editor.past.length === 2 && editor.placement.size > 1, "resize was lost")
                config.setDesktopWidgetPlacement("DP-2", "clock", 0.8, 0.65, 1)
                editor.step(false)
                win.check(editor.placement.size === 1 && editor.placement.x === 0.5, "undo resize")
                editor.step(false)
                win.check(!config.desktopWidgetFreeLayouts["DP-1"]
                    && config.desktopWidgetFreeLayouts["DP-2"].clock.x === 0.8, "undo changed another screen")
                editor.step(true)
                win.check(editor.placement.x === 0.5 && editor.future.length === 1, "redo drag")
                editor.resizeBy(-0.1)
                win.check(editor.placement.size === 0.9 && editor.future.length === 0, "new branch kept redo")
                editor.toggleWidget(editor.definition, false)
                win.check(!config.desktopWidgetContext, "hide")
                editor.step(false)
                win.check(config.desktopWidgetContext && editor.currentId === "context", "undo hide")
                for (let i = 0; i < 38; ++i) editor.resizeBy(i % 2 ? 0.05 : -0.05)
                win.check(editor.past.length === 32, "unbounded edit history")
                config.setDesktopWidgetPlacement("DP-1", "context", 0.3, 0.7, 0.7)
                editor.step(false)
                win.check(!editor.past.length && editor.placement.x === 0.3, "stale history overwrote external change")
                tile.beginInteraction(0, 0)
                tile.moveTo(100, 100)
                ValoraState.desktopWidgetEditMode = false
                tile.finishInteraction()
                win.check(!desktop.editor && !tile.editingInteraction && tile.placement.x === 0.3, "cancel committed")
                win.width = 600
                win.height = 540
                ValoraState.desktopWidgetEditWidgetId = ""
                ValoraState.desktopWidgetEditMode = true
                break
            case 15: {
                const editor = desktop.editor
                const g = desktop.editorGeometry
                win.check(g.stacked && editor.catalogPanel.y >= g.y + desktop.height * g.scale
                    && editor.catalogPanel.x + editor.catalogPanel.width <= desktop.width
                    && editor.catalogPanel.y + editor.catalogPanel.height <= desktop.height
                    && editor.catalogView.height > 25,
                    "compact catalog overlaps desktop or is clipped")
                const card = editor.catalogView.itemAtIndex(0)
                win.check(card && !config.desktopWidgetClock, "preview enabled a disabled widget")
                card.selectWidget()
                win.check(config.desktopWidgetClock && editor.currentId === "clock", "catalog did not add widget")
                editor.step(false)
                win.check(!config.desktopWidgetClock, "catalog addition not undoable")
                const before = JSON.stringify(config.desktopWidgetFreeLayouts)
                editor.dropWidget(ValoraDesktopWidgetRegistry.definition("clock"), Qt.point(g.panelX + 5, g.panelY + 5))
                win.check(!config.desktopWidgetClock && JSON.stringify(config.desktopWidgetFreeLayouts) === before,
                    "drop outside canvas changed layout")
                editor.dropWidget(ValoraDesktopWidgetRegistry.definition("clock"),
                    Qt.point(g.x + desktop.width * g.scale / 2, g.y + desktop.height * g.scale / 2))
                win.check(config.desktopWidgetClock && editor.past.length === 1,
                    "catalog drag did not activate and place atomically")
                editor.step(false)
                win.check(!config.desktopWidgetClock && JSON.stringify(config.desktopWidgetFreeLayouts) === before,
                    "catalog drop undo did not restore both layout and availability")
                editor.doneRequested()
                break
            }
            case 16:
                win.check(!desktop.editor && desktop.freeHitRect("context").width > 0
                    && !ValoraState.desktopWidgetEditMode, "catalog survived exit")
                win.width = 853
                win.height = 320
                ValoraState.desktopWidgetEditWidgetId = "context"
                ValoraState.desktopWidgetEditMode = true
                break
            case 17: {
                const editor = desktop.editor
                const g = desktop.editorGeometry
                win.check(editor && !g.stacked && editor.catalogView.height >= 48
                    && editor.catalogPanel.x >= g.x + desktop.width * g.scale
                    && editor.catalogPanel.y + editor.catalogPanel.height <= desktop.height,
                    "short wide catalog is unusable, list height=" + editor?.catalogView.height)
                win.check(editor.compactControls && !editor.condensedHeader, "short wide controls did not adapt")
                checkToolbar(editor, 7)
                const card = editor.catalogView.itemAtIndex(0)
                win.check(card && card.height >= 48 && card.height <= editor.catalogView.height + 1,
                    "short wide card is clipped")
                card.selectWidget()
                win.check(config.desktopWidgetClock && editor.currentId === "clock", "short output catalog action failed")
                editor.step(false)
                win.check(!config.desktopWidgetClock, "short output catalog undo failed")
                editor.doneRequested()
                break
            }
            case 18:
                win.check(!desktop.editor && !ValoraState.desktopWidgetEditMode, "short output editor survived exit")
                win.width = 400
                win.height = 320
                ValoraState.desktopWidgetEditWidgetId = "context"
                ValoraState.desktopWidgetEditMode = true
                break
            case 19: {
                const editor = desktop.editor
                const g = desktop.editorGeometry
                win.check(editor && g.stacked && editor.condensedHeader && editor.catalogView.height >= 40
                    && editor.catalogPanel.y >= g.y + desktop.height * g.scale,
                    "short narrow catalog is unusable, list height=" + editor?.catalogView.height)
                checkToolbar(editor, 7)
                const card = editor.catalogView.itemAtIndex(0)
                win.check(card && card.height === editor.catalogView.height, "condensed card is clipped")
                card.selectWidget()
                win.check(config.desktopWidgetClock && editor.currentId === "clock", "short narrow catalog action failed")
                editor.step(false)
                win.check(!config.desktopWidgetClock, "short narrow catalog undo failed")
                editor.doneRequested()
                break
            }
            case 20:
                win.check(!desktop.editor && !ValoraState.desktopWidgetEditMode, "short narrow output editor survived exit")
                console.log("desktop layout and input checks passed")
                Qt.quit()
            }
        }
    }
}
"""

with tempfile.TemporaryDirectory() as directory:
    folder = Path(directory)
    fixture["prepare"](folder)
    hyprland = folder / "Quickshell/Hyprland"
    hyprland.mkdir(parents=True)
    (hyprland / "qmldir").write_text("module Quickshell.Hyprland\n")
    fixture["singleton"](hyprland, "Hyprland", """
        property var focusedMonitor: ({ activeWorkspace: { id: 9 } })
        property var workspaces: ({ values: [{ id: 9, name: "Work",
            toplevels: { values: [{ wayland: { appId: "editor" } }] } }] })
    """)
    (folder / "ValoraAdaptiveIcon.qml").write_text("""
import QtQuick
import qs.modules.valora.config
Item {
    property string iconSource
    property int iconSize
    property color fallbackColor
    Component.onCompleted: ValoraConfig.iconsBuilt++
}
""")
    for name in ("ValoraOverviewGroup.qml", "ValoraWorkspaces.qml", "ValoraDesktopWidgets.qml", "ValoraDesktopWidgetHost.qml",
                 "ValoraDesktopWidgetRegistry.qml", "ValoraDesktopEditGrid.qml", "ValoraWidgetSurface.qml", "ValoraPanelPlacement.js",
                 "ValoraSettingsRouter.qml"):
        shutil.copy(source / name, folder)
    with (folder / "qmldir").open("a") as manifest:
        manifest.write("singleton ValoraDesktopWidgetRegistry 1.0 ValoraDesktopWidgetRegistry.qml\n")
        manifest.write("singleton ValoraSettingsRouter 1.0 ValoraSettingsRouter.qml\n")
    fixture["singleton"](folder, "ValoraState", """
        property bool screenLocked: false
        property bool desktopWidgetEditMode: false
        property string desktopWidgetEditScreenName: ""
        property string desktopWidgetEditWidgetId: ""
        property string mediaOverlayOutput: ""
    """)
    motion = folder / "ValoraMotion.qml"
    motion.write_text(motion.read_text().rstrip()[:-1] + "property int standard: 0; property bool enabled: false;\n}")
    theme = folder / "ValoraTheme.qml"
    theme.write_text(theme.read_text().rstrip()[:-1] + "property int radiusHero: 20\n}")
    config = folder / "qs/modules/valora/config/ValoraConfig.qml"
    native = (source / "config/ValoraConfig.qml").read_text()
    edit = native[native.index("function editGroup"):native.index("property bool ready:")]
    placements = native[native.index("function defaultDesktopWidgetFreePlacements"):
                        native.index("function defaultStyle")]
    composition = native[native.index("function defaultDesktopWidgetComposition"):native.index("function defaultDesktopWidgetStyles")]
    clamp = native[native.index("function clampNumber"):native.index("function sanitizeMediaOverlayPosition")]
    config.write_text(config.read_text().rstrip()[:-1] + """
        id: root
        property int overviewWorkspaceCount: 6
        property int barWorkspaceCount: 6
        property string barWorkspaceStyle: "dots"
        property string barStylePreset: "halo"
        property int iconsBuilt: 0
        property int overviewColumns: 3
        property bool desktopWidgetsCompact: false
        property string desktopWidgetsLayout: "free"
        property real desktopWidgetsScale: 1
        property real desktopWidgetsOpacity: 1
        property bool desktopWidgetContext: true
        property bool desktopWidgetVela: false
        property bool desktopWidgetClock: false
        property bool desktopWidgetCalendar: false
        property bool desktopWidgetWeather: false
        property bool desktopWidgetTimer: false
        property bool desktopWidgetSystem: false
        property bool barVertical: false
        property bool barBottom: false
        property bool barRight: false
        property int barHeight: 44
        property bool dockEnabled: true
        property int dockHeight: 68
        property bool playing: false
        property Item activeCard: null
        property var lastControlEdit: null
        property var desktopWidgetFreeLayouts: ({})
        property var desktopWidgetComposition: ({ primary: ["context"], secondary: [] })

        function desktopWidgetStyle(id) { return "classic" }
    """ + edit + composition + placements + clamp + "\n}")
    (folder / "ValoraDesktopContextWidget.qml").write_text("""
import QtQuick
import qs.modules.valora.config
ValoraWidgetSurface {
    readonly property alias label: title
    Component.onCompleted: ValoraConfig.activeCard = this
    Text { id: title; text: "Media" }
    readonly property bool emptyFace: !ValoraConfig.playing
    implicitHeight: emptyFace ? 74 : compact ? 176 : 360
}
""")
    # The catalog loads genuine host components even when disabled. Synthetic
    # read-only faces stand in for system services unavailable in this test.
    for face in ("Clock", "System", "Calendar", "Weather", "Timer"):
        (folder / f"ValoraDesktop{face}Widget.qml").write_text("""
import QtQuick
Item { property bool compact: false; implicitHeight: 120 }
""")
    (folder / "Check.qml").write_text(CHECK)
    env = dict(os.environ, QML_IMPORT_PATH=directory, QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
    result = subprocess.run([env.get("QML", "qml"), "Check.qml"], cwd=folder, env=env, timeout=12,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    print(result.stdout, end="")
    if result.returncode or "desktop layout and input checks passed" not in result.stdout or "file:///" in result.stdout:
        raise SystemExit(1)
