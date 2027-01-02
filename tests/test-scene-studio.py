"""Offscreen entry-point test of Scene Studio using the real rule service code."""
from pathlib import Path
import tempfile
import runpy
import shutil
import os

os.environ.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
from PySide6.QtCore import QUrl, QPoint, Qt
from PySide6.QtGui import QGuiApplication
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
    function evaluate() { ValoraScenes.evaluateAutoScene() }
    function editFirst() { editSchedule(firstRule) }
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
    view.close()
    assert not warnings, warnings

print("Scene Studio schedule UI, invalid input, update, active overrides and compact field geometry passed")
