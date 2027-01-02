"""Actual Plugin Studio QML with fixture process delivery; no foreign plugins."""
import importlib.util
import json
import os
from pathlib import Path
import runpy
import shutil
import tempfile

os.environ.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
from PySide6.QtCore import QPointF, Qt, QUrl, QTranslator
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickItem, QQuickView
from PySide6.QtTest import QTest

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("plugin_studio", ROOT / "scripts/plugin_studio.py")
studio = importlib.util.module_from_spec(spec)
spec.loader.exec_module(studio)
fixture = runpy.run_path(str(ROOT / "tests/test-control-radios.py"))
app = QGuiApplication([])


def find_item(parent, name):
    if parent.objectName() == name:
        return parent
    for child in parent.childItems():
        result = find_item(child, name)
        if result is not None:
            return result
    return None


def wait_for(predicate):
    for _ in range(100):
        QTest.qWait(20)
        if predicate():
            return
    assert predicate()


class Russian(QTranslator):
    def isEmpty(self):
        return False

    def translate(self, context, text, disambiguation=None, n=-1):
        return values.get(text, "")


values = {}
for path in sorted((ROOT / "translations/valora").glob("ru_RU*.json")):
    values.update(json.loads(path.read_text()))

with tempfile.TemporaryDirectory() as tmp:
    folder = Path(tmp)
    fixture["prepare"](folder)
    fixture["singleton"](folder, "ValoraUiFeedback", "function play(effect) {}")
    for name in ("ValoraPluginStudio.qml", "ValoraSettingsSummary.qml"):
        shutil.copy(fixture["SOURCE"] / name, folder)
    # Stub only Quickshell's native process/launch boundary. Preserve the
    # product QML, shared controls/layout, request guard, and exact argv.
    qs = folder / "Quickshell"
    qs.mkdir()
    (qs / "qmldir").write_text("module Quickshell\nsingleton Quickshell 1.0 Quickshell.qml\n")
    (qs / "Quickshell.qml").write_text("""
pragma Singleton
import QtQuick
QtObject {
    property var commands: []
    property string stateOutput
    property int launchCode: 0
    function shellPath(name) { return name }
}
""")
    io = qs / "Io"
    io.mkdir()
    (io / "qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nStdioCollector 1.0 StdioCollector.qml\n")
    (io / "StdioCollector.qml").write_text("import QtQuick\nQtObject { property string text; signal streamFinished() }\n")
    (io / "Process.qml").write_text("""
import QtQuick
import Quickshell
Item {
    property var stdout
    property bool running: false
    signal exited(int exitCode, int exitStatus)
    function exec(cmd) {
        running = true
        Quickshell.commands = Quickshell.commands.concat([cmd])
        Qt.callLater(() => {
            if (stdout) {
                stdout.text = Quickshell.stateOutput
                stdout.streamFinished()
            }
            running = false
            exited(cmd[2] === "launch" ? Quickshell.launchCode : 0, 0)
        })
    }
}
""")
    theme = folder / "ValoraTheme.qml"
    text = theme.read_text()
    theme.write_text(text.rstrip()[:-1] + '\nproperty color error: "red"\n}\n')
    offline = {"state": "offline", "version": "", "terminal": False, "actions": [],
               "entries": [studio.item_status(e, False, [], None) for e in studio.CATALOG]}
    ready = {"state": "ready", "version": "0.57.0", "terminal": True, "actions": ["update", "reload"],
             "entries": [studio.item_status(e, True, [], set()) for e in studio.CATALOG]}
    (folder / "Check.qml").write_text("""
import QtQuick
import Quickshell
Item {
    width: 640; height: 600
    property string offline: OFFLINE
    property string ready: READY
    property int commands: Quickshell.commands.length
    property string last: Quickshell.commands.length ? Quickshell.commands[Quickshell.commands.length - 1].join("|") : ""
    property alias pageWidth: page.width
    function stageReady() { Quickshell.stateOutput = ready; page.refresh() }
    function stageOffline() { Quickshell.stateOutput = offline; page.refresh() }
    function route(key) { page.goTo(key) }
    function attempt(action, id) { page.requestAction(action, id) }
    Component.onCompleted: Quickshell.stateOutput = offline
    ValoraPluginStudio { id: page; width: parent.width; height: parent.height; objectName: "page" }
}
""".replace("OFFLINE", json.dumps(json.dumps(offline))).replace("READY", json.dumps(json.dumps(ready))))
    view = QQuickView()
    view.engine().addImportPath(str(folder))
    warnings = []
    view.engine().warnings.connect(lambda errors: warnings.extend(e.toString() for e in errors))
    view.setSource(QUrl.fromLocalFile(str(folder / "Check.qml")))
    view.show()
    root = view.rootObject()
    assert root, warnings
    wait_for(lambda: find_item(root, "plugin-card-glass") is not None)
    assert root.property("commands") == 1
    assert root.property("last") == "python3|scripts/plugin_studio.py|status"
    update = find_item(root, "plugin-update")
    assert not update.isEnabled()
    assert not find_item(root, "plugin-add-glass")
    root.attempt("add", "glass")
    assert root.property("commands") == 1

    root.stageReady()
    wait_for(lambda: find_item(root, "plugin-add-glass") is not None)
    assert update.isEnabled()
    assert not find_item(root, "plugin-add-chroma")
    root.route("glass")
    QTest.qWait(120)
    guide = find_item(root, "plugin-guide-glass")
    assert guide.hasActiveFocus()
    add = find_item(root, "plugin-add-glass")
    target = add.mapToScene(QPointF(add.width() / 2, add.height() / 2)).toPoint()
    assert 0 < target.y() < root.height(), target
    QTest.mouseClick(view, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier, target)
    wait_for(lambda: root.property("commands") == 3)
    assert root.property("last") == "python3|scripts/plugin_studio.py|launch|add|glass"
    assert find_item(root, "plugin-feedback").isVisible()

    translator = Russian()
    assert app.installTranslator(translator)
    view.engine().retranslate()
    for width in (240, 380, 640):
        root.setProperty("pageWidth", width)
        QTest.qWait(120)
        for key in ("glass", "liquid", "shade", "cursor", "overview", "chroma"):
            root.route(key)
            QTest.qWait(60)
            card = find_item(root, f"plugin-card-{key}")
            guide = find_item(root, f"plugin-guide-{key}")
            assert guide.hasActiveFocus(), key
            assert guide.width() > 0 and card.width() > 0
            bounds = card.mapToItem(root, 0, 0)
            assert bounds.x() >= 0 and bounds.x() + card.width() <= width + 1
            right = guide.mapToItem(card, guide.width(), 0)
            assert right.x() <= card.width() + 1
            assert guide.property("label") == "Исходники и настройки"
    before = root.property("commands")
    root.stageOffline()
    wait_for(lambda: find_item(root, "plugin-add-glass") is None)
    root.attempt("add", "glass")
    assert root.property("commands") == before + 1
    assert not update.isEnabled()
    assert not warnings, warnings

print("Plugin Studio QML: real cards, explicit pointer action, deep-link and localized 240/380/640px layouts passed")
