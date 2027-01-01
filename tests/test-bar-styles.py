"""Exercise all style cards, preserving custom layouts and vertical bar state."""
import os
from pathlib import Path
import runpy
import shutil
import tempfile

os.environ.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
from PySide6.QtCore import QPointF, Qt, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest

app = QGuiApplication([])
fx = runpy.run_path(str(Path(__file__).with_name("test-control-radios.py")))
source, single = fx["SOURCE"], fx["singleton"]


def extend(file, properties):
    file.write_text(file.read_text().rstrip()[:-1] + properties + "\n}")


def cards(item):
    if item.objectName().startswith("bar-style-"):
        yield item
    for child in item.childItems():
        yield from cards(child)


with tempfile.TemporaryDirectory() as tmp:
    folder = Path(tmp)
    fx["prepare"](folder)
    module = folder / "qs/modules/valora"
    for name in ("ValoraPreviewFrame", "ValoraStyleCard", "ValoraBarStyleCard", "ValoraBarModuleRegistry",
                 "ValoraSwitch", "ValoraDockPreview", "ValoraSettingsFilter"):
        shutil.copy(source / f"{name}.qml", folder)
    (folder / "ValoraAdaptiveIcon.qml").write_text("""
import QtQuick
Item { property string iconSource; property real iconSize }
""")
    single(module / "services", "ValoraSearch", """
        function normalized(text) { return text.toLowerCase() }
        function desktopEntry(id) { return null }
        property var indexedApplications: [{haystack:"test", entry:{id:"test", name:"Test"}}]
    """)
    with (folder / "qmldir").open("a") as out:
        out.write("singleton ValoraBarModuleRegistry 1.0 ValoraBarModuleRegistry.qml\n")
    styles = (source / "ValoraBarStyles.qml").read_text().replace("import Quickshell\n", "")
    (folder / "ValoraBarStyles.qml").write_text(styles)
    extend(folder / "ValoraMotion.qml", "property int standard: 0")
    native = (source / "config/ValoraConfig.qml").read_text()
    default_layout = native[native.index("function defaultBarModuleLayout"):native.index("function defaultVerticalBarModuleLayout")]
    extend(module / "config/ValoraConfig.qml", """
        id: root
        property var lastControlEdit: null
        property bool barKeepLayout: false
        property bool barVertical: true
        property bool barBottom: false
        property bool barShadow: false
        property bool barShowBackground: true
        property bool barClockShowSeconds: true
        property string barClockDateFormat: "full"
        property string barStylePreset: "mosaic"
        property string barSurfaceStyle: "hug"
        property string barGroupStyle: "segmented"
        property int barHeight: 44
        property int barRadius: 9
        property real barOpacity: 1
        property int barEdgeMargin: 4
        property int barModuleSpacing: 4
        property int barHorizontalPadding: 8
        property string wallpaperPath: ""
        property var barModuleLayout: defaultBarModuleLayout()
    """ + native[native.index("property bool dockEnabled"):native.index("property bool barBottom")] + default_layout + native[native.index("function editGroup"):native.index("property bool ready:")])
    single(module / "config", "ValoraPaths", 'property string defaultWallpaperPath: ""; function fileUrl(s) { return "" }')
    single(module / "services", "ValoraUiFeedback", "function play(name) {}")
    single(module / "services", "ValoraWallpapers", "function isVideo(path) { return false }")
    (folder / "Check.qml").write_text("""
import QtQuick
import qs.modules.valora.config

ValoraBarStyles {
    width: 800
    property string selectedName: ValoraConfig.barStylePreset
    function selectedCard(): string { return controlTarget("barStylePreset")?.objectName ?? "" }
    property bool lower: ValoraConfig.barBottom
    property int total: presets.length
    function undoAll(): bool {
        const c = ValoraConfig
        function state() {
            return JSON.stringify([c.barStylePreset, c.barSurfaceStyle, c.barGroupStyle, c.barHeight,
                c.barRadius, c.barOpacity, c.barEdgeMargin, c.barModuleSpacing, c.barHorizontalPadding,
                c.barShowBackground, c.barShadow, c.barClockShowSeconds, c.barClockDateFormat,
                c.barVertical, c.barBottom, c.barModuleLayout])
        }
        c.barStylePreset = "custom"
        c.barHeight = 55
        c.barVertical = true
        for (const style of presets) {
            const before = state()
            applyPreset(style)
            c.undoControlEdit()
            if (state() !== before || c.lastControlEdit !== null) return false
        }
        applyPreset(presets[0])
        c.barHeight = 57
        const external = state()
        c.undoControlEdit()
        return state() === external
    }
    function monitors(): bool {
        const r = ValoraBarModuleRegistry
        const names = ["left", "right"]
        return r.toggleScreen(names, ["offline"], "right").join() === "offline,right"
            && r.toggleScreen(names, ["left"], "right").length === 0
            && r.toggleScreen(names, [], "left").join() === "right"
            && r.selectBarScreens(names.map(name => ({ name })), ["offline"], "right")[0].name === "right"
    }
    function dock(): bool {
        const c = ValoraConfig
        c.dockHeight = 48
        c.dockIconSize = 72
        if (c.dockEffectiveIconSize !== 26 || c.dockIconSize !== 72) return false
        c.dockHeight = 104
        if (c.dockEffectiveIconSize !== 72) return false
        c.toggleDockApp("kitty")
        c.toggleDockApp("XTerm")
        c.toggleDockApp("KITTY")
        if (c.dockPinnedApps.join() !== "XTerm") return false
        c.undoControlEdit()
        return c.dockPinnedApps.join() === "kitty,XTerm"
    }
    function preserve(): bool {
        const c = ValoraConfig
        c.barKeepLayout = true
        c.barVertical = true
        c.barBottom = false
        c.barModuleLayout = {left: ["clock"], center: [], right: ["control"]}
        c.barClockShowSeconds = true
        c.barClockDateFormat = "full"
        for (const style of presets) {
            applyPreset(style)
            if (!c.barVertical || c.barBottom || !c.barClockShowSeconds || c.barClockDateFormat !== "full"
                || c.barModuleLayout.left.join() !== "clock" || c.barModuleLayout.center.length
                || c.barModuleLayout.right.join() !== "control") return false
        }
        return true
    }
}
""")
    (folder / "Dock.qml").write_text("""
import QtQuick
import qs.modules.valora.config
ValoraDockPreview {
    width: 400
    height: implicitHeight
    property bool pinned: ValoraConfig.dockPinned
    function follow(key: string): void { controlTarget(key).forceActiveFocus(Qt.TabFocusReason) }
    function added(): bool { return pins.includes("test") }
}
""")
    view = QQuickView()
    view.engine().addImportPath(tmp)
    warnings = []
    view.engine().warnings.connect(lambda errors: warnings.extend(e.toString() for e in errors))
    view.setSource(QUrl.fromLocalFile(str(folder / "Check.qml")))
    view.show()
    QTest.qWait(120)
    page = view.rootObject()
    assert page, warnings
    seen = set()
    for i in range(3):
        page.setProperty("page", i)
        QTest.qWait(40)
        tiles = list(cards(page))
        assert len(tiles) == 6, [c.objectName() for c in tiles]
        for j, tile in enumerate(tiles):
            name = tile.objectName().removeprefix("bar-style-")
            assert name not in seen
            seen.add(name)
            if j % 2:
                tile.forceActiveFocus()
                QTest.keyClick(view, Qt.Key_Space)
            else:
                point = tile.mapToScene(QPointF(24, 42)).toPoint()
                QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, point)
            assert page.property("selectedName") == name and tile.property("selected"), name
            assert page.selectedCard() == tile.objectName()
            assert sum(t.property("selected") for t in tiles) == 1
            if name == "eclipse":
                assert page.property("lower")
            if name == "nocturne":
                assert not page.property("lower")
        for width in (394, 510, 696, 836):
            page.setWidth(width)
            QTest.qWait(36)
            for tile in tiles:
                assert tile.width() >= 188 and tile.x() + tile.width() <= width + 1
    assert len(seen) == page.property("total") == 18
    assert page.undoAll() and page.monitors() and page.dock()
    assert page.preserve()
    view.setSource(QUrl.fromLocalFile(str(folder / "Dock.qml")))
    dock = view.rootObject()
    assert dock, warnings
    dock.follow("dockPinnedApps")
    QTest.keyClick(view, Qt.Key_T)
    QTest.keyClick(view, Qt.Key_Return)
    assert dock.added()
    dock.follow("dockPinned")
    QTest.qWait(20)
    before = dock.property("pinned")
    QTest.keyClick(view, Qt.Key_Space)
    assert dock.property("pinned") != before and not dock.property("editing")
    assert not warnings, warnings[:6]
    view.close()
print("18 style cards, pointer, keyboard, narrow layout, module preservation and dock search passed")
