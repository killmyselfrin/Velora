"""Exercise real key events, drag cancellation and drops on the bar module editor."""
import json
import os
from pathlib import Path
import runpy
import shutil
import tempfile

os.environ.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
from PySide6.QtCore import QPoint, QPointF, Qt, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest

app = QGuiApplication([])
fx = runpy.run_path(str(Path(__file__).with_name("test-control-radios.py")))
source = fx["SOURCE"]


def find(root, name):
    if root.objectName() == name:
        return root
    for child in root.childItems():
        result = find(child, name)
        if result is not None:
            return result


def center(item):
    return item.mapToScene(QPointF(item.width() / 2, item.height() / 2)).toPoint()


with tempfile.TemporaryDirectory() as tmp:
    folder = Path(tmp)
    fx["prepare"](folder)
    fx["singleton"](folder, "ValoraUiFeedback", "function play(effect) {}")
    fx["singleton"](folder, "ValoraState", "function setPrimaryOpen(name, opened) {}")
    for name in ("ValoraBarLayoutEditor", "ValoraBarModuleRegistry", "ValoraQuickControlsStudio",
                 "ValoraActionButton", "ValoraSettingsSummary"):
        shutil.copy(source / f"{name}.qml", folder)
    with (folder / "qmldir").open("a") as out:
        out.write("singleton ValoraBarModuleRegistry 1.0 ValoraBarModuleRegistry.qml\n")
    config = folder / "qs/modules/valora/config/ValoraConfig.qml"
    native = (source / "config/ValoraConfig.qml").read_text()
    edits = native[native.index("function editGroup"):native.index("property bool ready:")]
    layouts = native[native.index("function defaultBarModuleLayout"):native.index("function defaultQuickControlTiles")]
    config.write_text(config.read_text().rstrip()[:-1] + edits + layouts + """
        property var barOutputLayouts: ({})
        id: root
        property var lastControlEdit: null
        property bool barKeepLayout: false
        property bool barVertical: false
        property var barModuleLayout: ({left: ["settings", "launcher", "workspaces"],
            center: ["clock"], right: ["audio", "control"]})
        property var barVerticalModuleLayout: ({left: ["launcher"], center: ["clock"], right: ["session"]})
    }""")
    (folder / "Check.qml").write_text("""
import QtQuick
import qs.modules.valora.config
ValoraBarLayoutEditor {
    width: 824; height: 1000
    property string snapshot: JSON.stringify(layout)
    property bool keep: ValoraConfig.barKeepLayout
    function exerciseOutputs(): bool {
        const c = ValoraConfig
        const original = JSON.stringify(c.barModuleLayout)
        outputName = "DP-1"
        previewOnly = true
        commit({ left:["settings"], center:["clock"], right:["audio"] })
        if (!draft || c.barOutputLayouts["DP-1"] || layout.right.join() !== "audio") return false
        applyDraft()
        if (draft || previewOnly || c.barOutputLayouts["DP-1"].horizontal.right.join() !== "audio") return false
        orientation = "vertical"
        if (customLayout) return false
        commit({ left:["launcher"], center:["clock"], right:["settings"] })
        const saved = JSON.stringify(c.barOutputLayouts["DP-1"])
        outputName = "DP-2"
        if (customLayout) return false
        previewOnly = true
        resetLayout()
        outputName = "DP-1"
        if (draft || JSON.stringify(c.barOutputLayouts["DP-1"]) !== saved) return false
        c.setOutputModules("DP-1", "vertical", null)
        if (customLayout || !c.barOutputLayouts["DP-1"].horizontal) return false
        c.undoControlEdit()
        if (JSON.stringify(c.barOutputLayouts["DP-1"]) !== saved) return false
        const restored = c.sanitizeBarOutputLayouts(JSON.parse(JSON.stringify(c.barOutputLayouts)))
        if (JSON.stringify(restored["DP-1"]) !== saved || Object.keys(c.sanitizeBarOutputLayouts({
                constructor: restored["DP-1"], "invalid/path": restored["DP-1"], x: { vertical: {} }
            })).length) return false
        outputName = ""
        orientation = "horizontal"
        previewOnly = false
        return JSON.stringify(c.barModuleLayout) === original && !c.barKeepLayout
    }
    function fill(): void {
        ValoraConfig.barModuleLayout = {left:["launcher"], center:Array(16).fill("separator"), right:[]}
    }
    function last(): void {
        ValoraConfig.barModuleLayout = {left:[], center:["clock"], right:[]}
    }
}
""")
    (folder / "Tiles.qml").write_text("""
import QtQuick
import qs.modules.valora.config
ValoraQuickControlsStudio {
    function selectedTile(): string { return controlTarget("", "quickControlTiles")?.objectName ?? "" }
    width: 824; height: implicitHeight
    property string snapshot: JSON.stringify(layout)
    property bool dragging: sourceIndex >= 0
    function undo(): void { ValoraConfig.undoControlEdit() }
}
""")
    view = QQuickView()
    view.engine().addImportPath(tmp)
    warnings = []
    view.engine().warnings.connect(lambda errors: warnings.extend(e.toString() for e in errors))
    view.setSource(QUrl.fromLocalFile(str(folder / "Check.qml")))
    view.show()
    page = view.rootObject()
    QTest.qWait(85)
    assert page, warnings
    assert page.exerciseOutputs(), warnings

    def snapshot():
        return json.loads(page.property("snapshot"))

    def item(name):
        row = find(page, name)
        assert row and row.isVisible(), (name, snapshot(), warnings)
        return row

    def key(button):
        QTest.keyClick(view, button)
        QTest.qWait(35)

    def drag(name, destination):
        start = center(item(name))
        QTest.mousePress(view, Qt.LeftButton, Qt.NoModifier, start)
        for i in range(1, 13):
            QTest.mouseMove(view, start + (destination - start) * (i / 12))
            QTest.qWait(8)
        assert page.property("dragging"), warnings
        QTest.mouseRelease(view, Qt.LeftButton, Qt.NoModifier, destination)
        QTest.qWait(40)
        assert not page.property("dragging")

    original = snapshot()
    first = "module-left-0"
    start = center(item(first))
    assert start.x() < center(item("module-center-0")).x()
    drag(first, QPoint(30, 926))
    assert snapshot() == original and center(item(first)) == start and not page.property("keep")
    drag(first, center(item("module-left-1")) + QPoint(0, 15))
    assert snapshot()["left"] == ["launcher", "settings", "workspaces"], snapshot()
    assert page.property("keep")
    drag(first, center(item("module-center-0")) + QPoint(0, 15))
    assert snapshot()["center"] == ["clock", "launcher"], snapshot()
    item("module-center-1").forceActiveFocus()
    key(Qt.Key_Up)
    assert snapshot()["center"] == ["launcher", "clock"] and item("module-center-0").hasActiveFocus()
    key(Qt.Key_Right)
    assert snapshot()["right"] == ["audio", "control", "launcher"]
    assert item("module-right-2").hasActiveFocus()
    key(Qt.Key_Delete)
    assert snapshot()["right"] == ["audio", "control"]
    chip = item("add-launcher")
    QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, center(chip))
    QTest.qWait(40)
    assert snapshot()["left"][-1] == "launcher"
    original = snapshot()
    page.setProperty("orientation", "vertical")
    page.setProperty("width", 432)
    QTest.qWait(45)
    assert center(item(first)).y() < center(item("module-center-0")).y()
    item(first).forceActiveFocus()
    key(Qt.Key_Right)
    assert snapshot()["center"] == ["clock", "launcher"]
    page.setProperty("orientation", "horizontal")
    assert snapshot() == original
    page.fill()
    QTest.qWait(40)
    full = snapshot()
    item(first).forceActiveFocus()
    key(Qt.Key_Right)
    assert len(full["center"]) == 16 and full == snapshot()
    page.last()
    QTest.qWait(40)
    item("module-center-0").forceActiveFocus()
    key(Qt.Key_Delete)
    assert snapshot()["center"] == ["clock"]
    assert not warnings, warnings
    view.setSource(QUrl.fromLocalFile(str(folder / "Tiles.qml")))
    QTest.qWait(70)
    page = view.rootObject()
    assert page, warnings
    original = snapshot()
    assert page.property("grouped") and len(original) == 6
    assert page.selectedTile() == "tile-" + original[0]
    drag("tile-bluetooth", center(item("tile-gameMode")))
    assert snapshot()[3] == "bluetooth" and not page.property("grouped")
    assert item("tile-bluetooth").hasActiveFocus()
    assert page.selectedTile() == "tile-bluetooth"
    key(Qt.Key_Left)
    assert snapshot()[2] == "bluetooth" and item("tile-bluetooth").hasActiveFocus()
    key(Qt.Key_Delete)
    assert "bluetooth" not in snapshot()
    item("add-bluetooth").forceActiveFocus()
    key(Qt.Key_Return)
    assert snapshot()[-1] == "bluetooth"
    for _ in range(6):
        key(Qt.Key_Delete)
    assert len(snapshot()) == 1 and not item("remove-tile").isEnabled()
    item("reset-tiles").forceActiveFocus()
    key(Qt.Key_Space)
    assert snapshot() == original
    for width in (318, 410, 624, 840):
        page.setWidth(width)
        QTest.qWait(40)
        for name in original:
            tile = item("tile-" + name)
            assert tile.x() + tile.width() <= width + 1 and tile.x() >= 0
    page.undo()
    assert len(snapshot()) == 1
    assert not warnings, warnings
    view.close()

print("Both bar layouts, cancelled and accepted drops, index, focus and capacity checks passed")
