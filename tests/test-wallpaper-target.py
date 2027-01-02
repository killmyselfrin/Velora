"""Exercise the actual picker handlers and deferred preview against two fake outputs."""
import os
from pathlib import Path
from textwrap import dedent

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlComponent, QQmlEngine

module = Path(__file__).resolve().parents[1] / "modules/valora"
source = (module / "ValoraWallpaperSelector.qml").read_text()
focus = (module / "ValoraFocusGrab.qml").read_text()
remap = focus[focus.index("    function remapLoadedPanel("):focus.index("    function hasActive(")]


def section(start, end):
    offset = source.index(start)
    return dedent(source[offset:source.index(end, offset)])


state = section("    property string pendingPath:", "\n    function appliedPath(")
handlers = section("    function appliedPath(", "\n    Loader {")
timer = section("                                    Timer {\n                                        id: previewDelay",
                "                                    ScrollBar.vertical:")
picker = section("                                PickerChoice {\n                                    id: targetMonitorChoice",
                 "                                FooterButton {")

# Keep the actual Qt ComboBox, model binding, Timer and selection code. Replace
# compositor I/O and file probes so callbacks can be completed in any order.
qml = """
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root
    component PickerChoice: ComboBox {
        property string glyph
        property bool openAbove
        property bool needsChoice
    }
    Item { id: selector }
    QtObject {
        id: outputs
        property var screens: [{name:"A"}, {name:"B"}]
    }
    QtObject {
        id: shell
        property bool wallpaperSelectorOpen: true
        property bool screenLocked: false
        function setPrimaryOpen(name, open) { wallpaperSelectorOpen = open }
        function surfaceOpen(name) { return name === "wallpaper" && wallpaperSelectorOpen }
    }
    QtObject {
        id: config
        property bool wallpaperPreview: true
        property bool wallpaperAdaptiveTheme: true
        property bool barChromaticFlow: false
        property var wallpaperMonitors: ({A:"alpha", B:"beta"})
        function wallpaperPathForScreen(name) { return wallpaperMonitors[name] || "default" }
    }
    QtObject {
        id: walls
        property string preview: ""
        property string applied: ""
        property var finish
        property bool videosOnly: false
        property int globalRandom: 0
        property string paletteAudition: ""
        property string posterRequested: ""
        function isVideo(path) { return path.endsWith(".mp4") }
        function requestVideoPoster(path) { posterRequested = path }
        function auditionPalette(path) { paletteAudition = path }
        function cancelPaletteAudition() { paletteAudition = "" }
        function invalidVideo(path) { return path === "damaged.mp4" }
        function stopPreview() { preview = "" }
        function startPreview(path, name) { preview = name + "/" + path }
        function select(path, done) { finish = () => done(path) }
        function apply(path, name) { applied = name + "/" + path }
        function getRandomWallpaperPath(exclude) { return "other-" + exclude }
        function randomFromCurrentFolder() { globalRandom++ }
    }
    Item {
        id: gallery
        property bool browsing: true
        property var currentItem: ({filePath:"mist", isDirectory:false, pointed:true})
    }
    QtObject {
        id: layer
        property bool visible: false
        property var screen
    }
    readonly property bool mapped: layer.visible
""" + state + handlers + timer + picker + remap + """
    function move(mode: string): void {
        layer.visible = false
        layer.screen = mode === "detached" ? null : {name:"B"}
        shell.screenLocked = false
        shell.wallpaperSelectorOpen = true
        remapLoadedPanel(layer, "wallpaper")
        if (mode === "close") shell.wallpaperSelectorOpen = false
        if (mode === "lock") shell.screenLocked = true
    }

    function check(): string {
        const choice = targetMonitorChoice
        choice.activated(1)
        const revisionBeforeDialog = ++selectionRevision
        outputs.screens = [{name:"B"}]
        outputs.screens = [{name:"A"}, {name:"B"}]
        acceptFile("should-be-ignored", revisionBeforeDialog)
        if (walls.finish || walls.applied) return "stale file dialog after monitor reconnected"
        acceptFile("selected-file", ++selectionRevision)
        walls.finish()
        if (walls.applied !== "A/selected-file" || shell.wallpaperSelectorOpen ||
                config.wallpaperMonitors.B !== "beta") return "native file picked on wrong output"
        shell.wallpaperSelectorOpen = true
        walls.applied = ""
        resetPending()
        if (pendingPath !== "alpha" || choice.displayText !== "A") return "initial selection"
        previewDelay.queue("mist")
        previewDelay.stop()
        previewDelay.triggered()
        if (walls.preview !== "A/mist") return "preview did not start"
        walls.stopPreview()
        previewDelay.queue("other")
        previewDelay.stop()
        previewDelay.triggered()
        if (walls.preview) return "recycled delegate"
        choosingOption = true
        previewDelay.queue("mist")
        previewDelay.stop()
        previewDelay.triggered()
        if (walls.preview) return "thumbnail behind a popup"
        const prior = walls.finish
        selectPath("damaged.mp4", false)
        applyPending()
        if (canApply || walls.preview || walls.finish !== prior || !shell.wallpaperSelectorOpen)
            return "invalid video accepted"
        choosingOption = false
        pendingPath = "mist"
        applyPending()
        previewDelay.queue("mist")
        choice.activated(2)
        previewDelay.triggered()
        walls.finish()
        if (walls.applied || walls.preview || pendingPath !== "mist") return "stale output or lost file"
        previewPending()
        if (walls.preview !== "B/mist") return "manual preview"
        applyPending()
        outputs.screens = [{name:"A"}]
        if (targetAvailable || walls.preview || choice.currentIndex !== -1 ||
                choice.displayText !== "Choose monitor" || !choice.visible) return "missing output"
        const old = walls.finish
        selectPath("mist", false)
        previewPending()
        randomWallpaper()
        applyPending()
        if (walls.preview || walls.globalRandom || pendingPath !== "mist" || walls.finish !== old)
            return "disconnected target accepted an action"
        outputs.screens = [{name:"B"}, {name:"A"}]
        old()
        if (walls.applied || !targetAvailable || choice.currentIndex !== 1 ||
                choice.displayText !== "B" || !shell.wallpaperSelectorOpen) return "stale file probe"
        randomWallpaper()
        walls.finish()
        if (walls.applied !== "B/other-beta" || config.wallpaperMonitors.A !== "alpha" ||
                shell.wallpaperSelectorOpen) return "random changed the wrong output"
        randomWallpaper()
        if (walls.globalRandom !== 1) return "closed picker shortcut"
        shell.wallpaperSelectorOpen = true
        choice.activated(0)
        selectPath("all", false)
        applyPending()
        walls.finish()
        if (walls.applied !== "/all" || Object.keys(config.wallpaperMonitors).length)
            return "explicit all monitors"
        outputs.screens = [{name:"A"}]
        if (choice.visible) return "single output clutter"
        outputs.screens = []
        if (targetAvailable) return "no active display"

        outputs.screens = [{name:"A"},{name:"B"}]
        shell.wallpaperSelectorOpen = true
        walls.applied = ""
        const appliedBefore = JSON.stringify(config.wallpaperMonitors)
        const oldCallback = walls.finish
        acceptFile("preview.mp4", ++selectionRevision, false)
        if (pendingPath !== "preview.mp4" || walls.finish !== oldCallback || walls.applied)
            return "normal file dialog bypassed staging"
        beginShellPreview()
        if (!shellPreviewOpen || walls.paletteAudition !== "preview.mp4" ||
                walls.posterRequested !== "preview.mp4" || walls.preview !== "/preview.mp4")
            return "explicit shell audition not wired to live preview"
        finishShellPreview()
        if (shellPreviewOpen || walls.paletteAudition || walls.applied ||
                JSON.stringify(config.wallpaperMonitors) !== appliedBefore)
            return "closing audition wrote wallpaper"
        choice.activated(1)
        beginShellPreview()
        if (!shellPreviewOpen || walls.paletteAudition || walls.preview !== "A/preview.mp4")
            return "per-output audition recolored global palette"
        choice.activated(2)
        if (shellPreviewOpen || walls.paletteAudition || walls.preview)
            return "audition leaked across target changes"
        beginShellPreview()
        close()
        if (shellPreviewOpen || walls.paletteAudition || walls.preview || shell.wallpaperSelectorOpen)
            return "closed audition retained state"
        return "ok"
    }
}
"""
for original, mock in (("Quickshell", "outputs"), ("ValoraState", "shell"),
                       ("ValoraConfig", "config"), ("ValoraWallpapers", "walls")):
    qml = qml.replace(original + ".", mock + ".")

app = QGuiApplication([])
engine = QQmlEngine()
component = QQmlComponent(engine)
component.setData(qml.encode(), QUrl("file:///Picker.qml"))
assert component.isReady(), [error.toString() for error in component.errors()]
probe = component.create()
result = probe.check()
assert result == "ok", result
for mode in ("open", "close", "lock", "detached"):
    probe.move(mode)
    assert not probe.property("mapped"), "panel was mapped during the screen change"
    app.processEvents()
    assert probe.property("mapped") == (mode == "open"), mode
print("Wallpaper picker target, preview, unplug, reconnect and explicit application passed")

# Exercise production audition orchestration, not a second implementation.
# Replace only Process transport with an in-memory deterministic fixture.
service = (module / "services/ValoraWallpapers.qml").read_text()
palette = service[service.index("    property string studioPreviewPath:"):
                  service.index("    // One sequential decoder.")]
palette = palette.replace("ValoraConfig.", "config.").replace("ValoraPaths.", "paths.")
palette_qml = """
import QtQuick
Item {
    id: root
    readonly property string matugenPaletteScriptPath: "local.py"
    component Process: QtObject {
        property bool running: false
        property var command: []
        property QtObject stdout
        signal exited()
    }
    component SplitParser: QtObject {
        signal read(var data)
    }
    QtObject {
        id: paths
        function cleanPath(path) { return path }
    }
    QtObject {
        id: config
        property int sanitizations: 0
        function sanitizeWallpaperPalette(value) {
            sanitizations++
            return { dark: { primary: value.dark.primary }, light: {} }
        }
    }
""" + palette + """
    function drain() {
        studioPaletteDebounce.stop()
        studioPaletteDebounce.triggered()
    }
    function result(value) { studioPaletteProcess.stdout.read(JSON.stringify(value)) }
    function complete() {
        studioPaletteProcess.running = false
        studioPaletteProcess.exited()
    }
    function check(): string {
        const valid = {primary:"#aabbcc",secondary:"#ddeeff",palettes:{dark:{primary:"#aabbcc"}}}
        auditionPalette("https://invalid")
        if (studioPreviewPath || studioPaletteDebounce.running) return "nonlocal path accepted"
        auditionPalette("/first")
        auditionPalette("/second")
        if (!studioPreviewPending || studioPaletteProcess.running) return "burst started extra probe"
        drain()
        if (!studioPaletteProcess.running || studioPaletteProcess.command[4] !== "/second") return "latest path not sampled"
        auditionPalette("/third")
        drain()
        result(valid)
        if (studioPreviewPalette.primary || config.sanitizations) return "stale result recolored audition"
        cancelPaletteAudition()
        complete()
        if (studioPreviewPending || studioPreviewPath || studioPreviewPalette.primary) return "closed audition retained result"
        auditionPalette("/fourth")
        drain()
        result({primary:"invalid",secondary:"#ddeeff"})
        complete()
        if (!studioPreviewFailed || studioPreviewPalette.primary) return "bad palette accepted"
        auditionPalette("/fifth")
        drain()
        result(valid)
        complete()
        if (studioPreviewFailed || studioPreviewPending || studioPreviewPalette.primary !== "#aabbcc"
                || studioPreviewPalette.palettes.dark.primary !== "#aabbcc" || config.sanitizations !== 1)
            return "valid palette unavailable"
        cancelPaletteAudition()
        return "ok"
    }
}
"""
palette_component = QQmlComponent(engine)
palette_component.setData(palette_qml.encode(), QUrl("file:///Palette.qml"))
assert palette_component.isReady(), [error.toString() for error in palette_component.errors()]
palette_probe = palette_component.create()
palette_result = palette_probe.check()
assert palette_result == "ok", palette_result
print("Wallpaper palette audition: latest local selection, cancellation, invalid and stale response guards passed")
