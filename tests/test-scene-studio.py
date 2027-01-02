"""Offscreen entry-point test of Scene Studio using the real rule service code."""
from pathlib import Path
import tempfile
import runpy
import shutil
import os

os.environ.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
from PySide6.QtCore import QUrl, QPoint, Qt
from PySide6.QtGui import QGuiApplication, QImage
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest

app = QGuiApplication([])
fixture = runpy.run_path(str(Path(__file__).with_name("test-control-radios.py")))
src = fixture["SOURCE"]


def find(root, name):
    if root.objectName() == name:
        return root
    for child in root.childItems():
        result = find(child, name)
        if result is not None:
            return result
    return None


def extend(path, content):
    path.write_text(path.read_text().rstrip()[:-1] + "\n" + content + "\n}")


def type_text(view, text):
    for char in text:
        QTest.keyClick(view, ord(char))


def click(view, item):
    position = item.mapToScene(item.boundingRect().center())
    QTest.mouseClick(view, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier,
                     QPoint(round(position.x()), round(position.y())))
    QTest.qWait(40)


with tempfile.TemporaryDirectory() as tmp:
    folder = Path(tmp) / "modules/valora"
    folder.mkdir(parents=True)
    fixture["prepare"](folder)
    for name in ("SettingsScenes", "SceneSwitcher", "SettingsTabs", "SettingsSummary",
                 "SettingsControlRow", "SettingsChoice", "SettingsFilter", "Label",
                 "Slider", "Switch", "Divider"):
        shutil.copy(src / f"Valora{name}.qml", folder)
    fixture["singleton"](folder, "ValoraUiFeedback", "function play(effect) {}")
    fixture["singleton"](folder, "ValoraDialogs", "function show(dialog, owner) {}")
    fixture["singleton"](folder / "qs/modules/valora/config", "ValoraPaths", """
        property string pictures: ""
        property string home: ""
        function cleanPath(path) { return String(path) }
        function fileUrl(path) { return path ? "file://" + encodeURIComponent(path).replace(/%2F/g, "/") : "" }
    """)
    extend(folder / "ValoraTheme.qml", """
        property int radiusHero: 16
        property int spacingLarge: 14
        property color error: "red"
        property var presets: [{id:"valora-dark", name:"Valora"},{id:"paper", name:"Paper"}]
    """)
    extend(folder / "ValoraMotion.qml", "property int standard: 0; property int selectionTravel: 0")
    # Keep product code: extract all pure policy/rule functions, plus
    # the active-app event. Isolate real compositor/system I/O and the
    # native wall-clock source; the deterministic date is a fixture.
    service = (src / "services/ValoraScenes.qml").read_text()
    fields = service[service.index("    property bool ready:"):service.index("    function captureBaseline")]
    methods = service[service.index("    function applyScene("):service.index("    function saveNow()")]
    events = service[service.index("    onActiveAppIdChanged:"):service.index("    Connections {")]
    service_dir = folder / "qs/modules/valora/services"
    (service_dir / "ValoraScenes.qml").write_text("""
pragma Singleton
import QtQuick
Item {
    id: root
    property string mockApp: ""
    QtObject { id: scheduleClock; property date date: new Date(2027, 0, 4, 10, 0) }
    Timer { id: saveTimer }
    Timer { id: sceneApplyTimer }
    Timer { id: startupApply }
    Timer { id: autoEvaluate; onTriggered: root.evaluateAutoScene() }
""" + fields.replace("ToplevelManager.activeToplevel?.appId", "root.mockApp")
        + methods + events + """
    Component.onCompleted: loadState("{}")
}
""")
    with (service_dir / "qmldir").open("a") as out:
        out.write("singleton ValoraScenes 1.0 ValoraScenes.qml\n")
    (folder / "SceneCheck.qml").write_text("""
import QtQuick
import qs.modules.valora.services
ValoraSettingsScenes {
    width: 680
    height: 900
    readonly property int count: ValoraScenes.timeRules.length
    readonly property string activeId: ValoraScenes.activeSceneId
    readonly property var firstRule: ValoraScenes.timeRules[0] ?? null
    function openSchedule() { goTo("sceneSchedule") }
    function openRules() { goTo("sceneRules") }
    function openAutomation() { goTo("sceneAutoSwitch") }
    function evaluate() { ValoraScenes.evaluateAutoScene() }
    function editFirst() { editSchedule(firstRule) }
    function openWallpaper(path) {
        goTo("sceneBehavior")
        behaviorScene = "work"
        stageWallpaper(path)
    }
    function editTheme() {
        ValoraScenes.setPolicyValue("work", "themePreset", "paper")
        ValoraScenes.setPolicyValue("work", "widgetPolicy", "hide")
    }
    readonly property var activePolicy: ValoraScenes.activePolicy
}
""")
    view = QQuickView()
    view.engine().addImportPath(str(folder))
    warnings = []
    view.engine().warnings.connect(lambda errors: warnings.extend(e.toString() for e in errors))
    view.setSource(QUrl.fromLocalFile(str(folder / "SceneCheck.qml")))
    view.show()
    QTest.qWait(120)
    page = view.rootObject()
    assert page, warnings
    page.openSchedule()
    QTest.qWait(120)
    auto = find(page, "sceneAutoSwitch")
    assert auto and auto.isVisible()
    page.openRules()
    QTest.qWait(80)
    assert auto == find(page, "sceneAutoSwitch")
    for pane in (300, 650, 860):
        page.setWidth(pane)
        QTest.qWait(50)
        pattern = find(page, "scenePatternField")
        match = find(page, "sceneMatchChoice")
        assert pattern.width() > 145 and match.width() >= 140, (pane, pattern.width(), match.width())
    page.setWidth(680)
    page.openAutomation()
    QTest.qWait(50)
    assert auto.hasActiveFocus()
    page.openSchedule()
    QTest.qWait(80)
    assert auto == find(page, "sceneAutoSwitch")
    # Enter the valid schedule by the same fields the user edits.
    start = find(page, "sceneScheduleStart")
    end = find(page, "sceneScheduleEnd")
    save = find(page, "sceneScheduleSave")
    assert start and end and save, warnings
    click(view, start)
    QTest.keyClick(view, Qt.Key.Key_A, Qt.KeyboardModifier.ControlModifier)
    type_text(view, "08:00")
    click(view, end)
    QTest.keyClick(view, Qt.Key.Key_A, Qt.KeyboardModifier.ControlModifier)
    type_text(view, "08:00")
    QTest.qWait(50)
    assert not save.property("enabled"), "equal start/end was accepted"
    QTest.keyClick(view, Qt.Key.Key_A, Qt.KeyboardModifier.ControlModifier)
    type_text(view, "12:00")
    QTest.qWait(50)
    assert save.property("enabled")
    click(view, save)
    page.evaluate()
    assert page.property("count") == 1 and page.property("activeId") == "work"
    timeline = find(page, "sceneScheduleTimeline")
    day = find(page, "sceneScheduleDaySpan")
    next_day = find(page, "sceneScheduleNextDaySpan")
    assert timeline and day and next_day and timeline.width() > 0
    assert abs(day.x() / timeline.width() - 8 / 24) < 0.001
    assert abs(day.width() / timeline.width() - 4 / 24) < 0.001
    assert not next_day.isVisible()
    page.editFirst()
    end = find(page, "sceneScheduleEnd")
    click(view, end)
    QTest.keyClick(view, Qt.Key.Key_A, Qt.KeyboardModifier.ControlModifier)
    type_text(view, "13:00")
    click(view, find(page, "sceneScheduleSave"))
    assert page.property("count") == 1 and page.property("firstRule").toVariant()["end"] == 780
    page.editTheme()
    assert page.property("activePolicy").toVariant()["themePreset"] == "paper"
    assert page.property("activePolicy").toVariant()["widgetPolicy"] == "hide"
    for width in (240, 380, 680):
        view.resize(width, 900)
        page.setWidth(width)
        QTest.qWait(50)
        start = find(page, "sceneScheduleStart")
        end = find(page, "sceneScheduleEnd")
        left = start.mapToScene(start.boundingRect().topLeft()).x()
        right = end.mapToScene(end.boundingRect().bottomRight()).x()
        assert 0 <= left < right <= width + 1 and start.width() > 0 and end.width() > 0, (width,left,right)
    # Stage a real valid still and reject corrupted/video paths. Nothing
    # applies until the actual preview is Ready and Apply is pressed.
    sample = Path(tmp) / "scene.jpg"
    corrupt = Path(tmp) / "missing.jpg"
    photo = QImage(120, 80, QImage.Format.Format_RGB32)
    photo.fill(Qt.GlobalColor.red)
    assert photo.save(str(sample))
    view.resize(680, 1400)
    page.setWidth(680)
    page.setHeight(1400)
    page.openWallpaper(str(corrupt))
    QTest.qWait(120)
    assert not find(page, "sceneWallpaperApply").property("enabled")
    page.openWallpaper(str(sample))
    QTest.qWait(120)
    apply_button = find(page, "sceneWallpaperApply")
    assert apply_button.property("enabled"), warnings
    click(view, apply_button)
    assert page.property("activePolicy").toVariant()["wallpaperPath"] == str(sample)
    page.openWallpaper("/movie.mp4")
    QTest.qWait(80)
    assert not find(page, "sceneWallpaperApply").isVisible()
    view.close()
    assert not [warning for warning in warnings if "Cannot open:" not in warning], warnings

print("Scene Studio schedule UI, invalid input, update, active overrides and compact field geometry passed")

# Exercise the real image validation and one real palette transaction state
# machine with local fixtures and an inert Process transport. This does not
# launch the palette provider, compositor, or write a config file.
from PySide6.QtQml import QQmlComponent, QQmlEngine

with tempfile.TemporaryDirectory() as tmp:
    folder = Path(tmp)
    still = folder / "test #1.jpg"
    photo = QImage(120, 80, QImage.Format.Format_RGB32)
    photo.fill(Qt.GlobalColor.red)
    assert photo.save(str(still))
    service = (src / "services/ValoraWallpapers.qml").read_text()
    block = service[service.index("    // Decode one small local still"):service.index("    // Whole-shell audition")]
    block = block.replace("ValoraScenes.", "scenes.").replace("ValoraConfig.", "config.").replace("ValoraPaths.", "paths.")
    # Keep a reference to the engine for the entire component lifetime.
    engine = QQmlEngine()
    component = QQmlComponent(engine)
    qml = """
import QtQuick
Item {
    id: root
    readonly property string matugenPaletteScriptPath: "local.py"
    property string paletteProbePath: ""
    component Process: QtObject {
        property bool running: false
        property var command: []
        property QtObject stdout
        signal exited(var code, var status)
    }
    component SplitParser: QtObject { signal read(var data) }
    QtObject {
        id: paths
        property string defaultWallpaperPath: "/fallback.jpg"
        function cleanPath(path) {
            const value = String(path)
            return value.startsWith("file://") ? decodeURIComponent(value.substring(7)) : value
        }
        function fileUrl(path) { return path ? "file://" + encodeURIComponent(path).replace(/%2F/g, "/") : "" }
    }
    QtObject {
        id: scenes
        property var activePolicy: ({})
        function validWallpaperPath(value) { return value && value.startsWith("/") && value.endsWith(".jpg") }
    }
    QtObject {
        id: config
        property bool ready: true
        property bool barChromaticFlow: true
        property bool wallpaperAdaptiveTheme: true
        property string wallpaperPaletteProvider: "matugen"
        property string wallpaperPath: "/base.jpg"
        property var wallpaperAdaptivePalette: ({dark:{primary:"#111111",surface:"#222222"}})
        property string wallpaperFlowColorA: "#111111"
        property string wallpaperFlowColorB: "#333333"
        function sanitizeWallpaperPalette(value) { return value }
        function wallpaperPathForScreen(name) { return name === "external" ? "/external.jpg" : wallpaperPath }
    }
""" + block + """
    function choose(path) { scenes.activePolicy = {wallpaperPath:path} }
    function clear() { scenes.activePolicy = {} }
    function drain() {
        paletteDebounce.stop()
        paletteDebounce.triggered()
    }
    function send() {
        paletteProcess.stdout.read(JSON.stringify({primary:"#aabbcc",secondary:"#ddeeff",
            palettes:{dark:{primary:"#aabbcc",surface:"#112233"}}}))
    }
    function complete() {
        paletteProcess.running = false
        paletteProcess.exited(0,0)
    }
    function checkScene(path): bool {
        return sceneWallpaperPath === path && desktopPathForOutput("external") === path
            && desktopPathForOutput("internal") === path
    }
    function checkBase(): bool {
        return !sceneWallpaperPath && desktopPathForOutput("external") === "/external.jpg"
            && desktopPathForOutput("internal") === "/base.jpg"
            && effectivePalette.dark.primary === "#111111" && config.wallpaperFlowColorA === "#111111"
    }
    function checkPalette(): bool {
        return effectivePalette.dark.primary === "#aabbcc" && scenePalette.primary === "#aabbcc"
            && config.wallpaperAdaptivePalette.dark.primary === "#111111" && config.wallpaperFlowColorA === "#111111"
    }
    function baseUnchanged(): bool {
        return config.wallpaperAdaptivePalette.dark.primary === "#111111" && config.wallpaperFlowColorA === "#111111"
    }
}
"""
    component.setData(qml.encode(), QUrl())
    assert component.isReady(), component.errorString()
    probe = component.create()
    assert probe
    assert probe.checkBase()
    probe.choose(str(still))
    QTest.qWait(120)
    assert probe.checkScene(str(still))
    probe.drain()
    probe.send()
    probe.complete()
    assert probe.checkPalette()
    probe.clear()
    assert probe.checkBase()
    # A late scene response must not persist to a restored base palette.
    probe.choose(str(still))
    QTest.qWait(120)
    probe.drain()
    probe.clear()
    probe.send()
    probe.complete()
    assert probe.baseUnchanged() and probe.checkBase()
    probe.choose(str(still))
    QTest.qWait(120)
    probe.rejectSceneWallpaper(str(still))
    assert probe.checkBase()
    probe.choose(str(still) + ".missing.jpg")
    QTest.qWait(120)
    assert probe.checkBase()
print("Scene still-image eligibility, per-monitor fallback and stale palette result isolation passed")
