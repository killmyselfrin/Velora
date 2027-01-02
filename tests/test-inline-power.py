"""Exercise the actual power strip, with a signal recorder instead of system commands."""
import json
import os
from pathlib import Path
import runpy
import shutil
import tempfile

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
from PySide6.QtCore import QPoint, Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest

helpers = runpy.run_path(str(Path(__file__).with_name("test-control-radios.py")))
app = QGuiApplication([])
engine = QQmlApplicationEngine()
warnings = []
engine.warnings.connect(lambda messages: warnings.extend(msg.toString() for msg in messages))
with tempfile.TemporaryDirectory() as tmp:
    folder = Path(tmp)
    helpers["prepare"](folder)
    helpers["singleton"](folder / "qs/modules/valora/services", "ValoraUiFeedback", "function play(name) {}")
    helpers["singleton"](folder, "ValoraActionRegistry", "function hotCornerOptions() { return [] }")
    for name in ("ValoraPowerStrip", "ValoraHoldArea", "ValoraSettingsPageRegistry", "ValoraDesktopWidgetRegistry",
                 "ValoraControlCenterActionDock"):
        shutil.copy(helpers["SOURCE"] / (name + ".qml"), folder)
    colors = folder / "ValoraTheme.qml"
    colors.write_text(colors.read_text().rstrip()[:-1] + "property int radiusHero: 12\nproperty color error: critical\n}")
    with (folder / "qmldir").open("a") as manifest:
        manifest.write("singleton ValoraDesktopWidgetRegistry 1.0 ValoraDesktopWidgetRegistry.qml\n")
        manifest.write("singleton ValoraSettingsPageRegistry 1.0 ValoraSettingsPageRegistry.qml\n")
    (folder / "Check.qml").write_text("""
import QtQuick
Window {
    id: win
    visible: true
    width: 480; height: 78 + dock.height
    property alias pending: strip.pending
    property alias opened: strip.enabled
    property string actions: ""
    property string shortcuts: ""
    property alias selectedAction: strip.highlighted
    function focusPower() { strip.focusActions() }
    function buttonTargets() {
        function visit(item) {
            if (item instanceof ValoraActionButton) {
                const rect = item.mapToItem(win.contentItem, Qt.rect(0, 0, item.width, item.height))
                return [[rect.x, rect.y, rect.width, rect.height]]
            }
            let result = []
            for (const child of item.children)
                result = result.concat(visit(child))
            return result
        }
        return JSON.stringify(visit(dock))
    }
    property var matches: ValoraSettingsPageRegistry.rankedSearch(
        ValoraSettingsPageRegistry.searchEntries(), "notificaitons")
    property string found: matches[0]?.section ?? ""
    ValoraPowerStrip {
        id: strip
        width: parent.width
        height: 78
        onExecute: key => win.actions += key + ";"
    }
    ValoraControlCenterActionDock {
        id: dock
        width: parent.width
        y: 78
        onScreenshotRequested: win.shortcuts += "s"
        onRecordingRequested: win.shortcuts += "r"
        onTranslatorRequested: win.shortcuts += "t"
        onOskRequested: win.shortcuts += "k"
        onWallpaperRequested: win.shortcuts += "w"
        onClipboardRequested: win.shortcuts += "c"
    }
}
""")
    engine.addImportPath(tmp)
    engine.load(str(folder / "Check.qml"))
    win = engine.rootObjects()[0]
    QTest.qWait(100)
    assert win.property("found") == "notifications"
    win.focusPower()
    QTest.keyClick(win, Qt.Key_Left)
    assert win.property("selectedAction") == 5
    QTest.keyClick(win, Qt.Key_Right)
    assert win.property("selectedAction") == 0 and not win.property("actions")

    def hold(x, ms):
        pos = QPoint(x, 54)
        QTest.mousePress(win, Qt.LeftButton, Qt.NoModifier, pos)
        QTest.qWait(ms)
        QTest.mouseRelease(win, Qt.LeftButton, Qt.NoModifier, pos)

    hold(440, 150)
    assert win.property("pending") == -1 and not win.property("actions")
    hold(440, 2150)
    assert win.property("pending") == 5 and not win.property("actions")
    QTest.keyClick(win, Qt.Key_Return)
    assert win.property("pending") == -1 and not win.property("actions")
    hold(360, 1520)
    assert win.property("pending") == 4 and not win.property("actions")
    hold(360, 40)
    assert win.property("actions") == "reboot;"
    hold(40, 690)
    assert win.property("actions") == "reboot;lock;"
    hold(280, 1500)
    win.setProperty("opened", False)
    assert win.property("pending") == -1
    assert win.property("actions") == "reboot;lock;"
    # Measure real Qt layout instead of comparing two copies of a formula.
    for width in (204, 224, 306, 480):
        win.setWidth(width)
        QTest.qWait(70)
        targets = json.loads(win.buttonTargets())
        assert len(targets) == 6 and len({int(y) for _, y, _, _ in targets}) == (6 if width < 224 else 3)
        win.setProperty("shortcuts", "")
        for x, y, w, h in targets:
            assert 0 <= x < x + w <= width and 78 <= y < y + h <= win.height(), (targets, width)
            assert w >= 80 and h >= 40
            QTest.mouseClick(win, Qt.LeftButton, Qt.NoModifier, QPoint(round(x + w / 2), round(y + h / 2)))
        QTest.keyClick(win, Qt.Key_Return)
        assert win.property("shortcuts") == "srtkwcc", (targets, win.property("shortcuts"))
        assert win.property("actions") == "reboot;lock;"
    assert not warnings, warnings
    print("Inline power, shortcut geometry and settings search checks passed")
