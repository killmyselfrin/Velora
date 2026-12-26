"""Use real Qt key and pointer events on the Appearance tabs and opacity editor."""
import os
from pathlib import Path
import runpy
import shutil
import tempfile

os.environ.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
from PySide6.QtCore import QPointF, Qt, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickItem, QQuickView
from PySide6.QtTest import QTest

app = QGuiApplication([])
fixture = runpy.run_path(str(Path(__file__).with_name("test-control-radios.py")))
source = fixture["SOURCE"]
single = fixture["singleton"]


def pos(item, x=0.5):
    return item.mapToScene(QPointF(item.width() * x, item.height() / 2)).toPoint()


with tempfile.TemporaryDirectory() as tmp:
    folder = Path(tmp)
    fixture["prepare"](folder)
    for name in ("AppearanceStudio", "SettingsTabs", "Slider"):
        shutil.copy(source / f"Valora{name}.qml", folder)
    editor = (source / "ValoraAppTransparency.qml").read_text()
    (folder / "ValoraAppTransparency.qml").write_text(
        editor.replace("import Quickshell\n", "").replace("import Quickshell.Wayland\n", ""))
    (folder / "config").mkdir()
    shutil.copy(source / "config/AppTransparency.js", folder / "config")
    (folder / "ValoraThemeCatalog.qml").write_text("""
import QtQuick
Item { property bool appearanceOnly; function showIntegration(key) {} }
""")
    (folder / "ValoraAdaptiveIcon.qml").write_text("""
import QtQuick
Item { property string iconSource; property int iconSize; property color fallbackColor }
""")
    theme = folder / "ValoraTheme.qml"
    theme.write_text(theme.read_text().rstrip()[:-1] + 'property color presetSurfaceDeep: "black"\n}')
    single(folder, "DesktopEntries", """
        function byId(id) { return null }
        function heuristicLookup(id) { return null }
    """)
    single(folder, "ToplevelManager", 'property var toplevels: ({values: [{appId: "demo.Editor"}]})')
    module = folder / "qs/modules/valora"
    single(module / "services", "ValoraUiFeedback", "function play(name) {}")
    config = module / "config/ValoraConfig.qml"
    config.write_text(config.read_text().rstrip()[:-1] + """
        property var appTransparency: []
        property bool applyingHyprland: false
        property int hyprlandApplyStatus: 0
        property string wallpaperPath: ""
    }""")
    single(module / "config", "ValoraPaths", 'property string defaultWallpaperPath: ""; function fileUrl(s) { return "" }')
    single(module / "services", "ValoraSearch", 'property var applications: [{id:"f", name:"Firefox", startupClass:"firefox"}]')
    single(module / "services", "ValoraWallpapers", "function isVideo(path) { return false }")
    (folder / "Check.qml").write_text("""
import QtQuick
import qs.modules.valora.config
ValoraAppearanceStudio {
    width: 650
    height: 410
    property string snapshot: JSON.stringify(ValoraConfig.appTransparency)
    Component.onCompleted: goTo("appTransparency")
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
    assert page and page.property("showWindows"), warnings
    field = page.findChild(QQuickItem, "appTransparencySearch")
    slider = page.findChild(QQuickItem, "appTransparencySlider")
    assert field.hasActiveFocus()
    for key in (Qt.Key_F, Qt.Key_I, Qt.Key_R, Qt.Key_Return):
        QTest.keyClick(view, key)
    QTest.qWait(80)
    assert slider.hasActiveFocus() and page.property("snapshot") == '[{"appId":"firefox","percent":18}]'
    QTest.mousePress(view, Qt.LeftButton, Qt.NoModifier, pos(slider, 0.25))
    QTest.mouseMove(view, pos(slider, 0.74))
    QTest.qWait(40)
    assert slider.property("shownRatio") > 0.7 and slider.property("value") == 18
    QTest.mouseRelease(view, Qt.LeftButton, Qt.NoModifier, pos(slider, 0.74))
    value = slider.property("value")
    assert 50 <= value <= 54, value
    QTest.keyClick(view, Qt.Key_Right)
    assert slider.property("value") == value + 1
    QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, pos(page.findChild(QQuickItem, "removeCurrentRule")))
    assert page.property("snapshot") == "[]"
    QTest.keyClick(view, Qt.Key_Return)
    assert "demo.Editor" in page.property("snapshot")
    QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, QPointF(180, 26).toPoint())
    assert not page.property("showWindows")
    QTest.keyClick(view, Qt.Key_End)
    assert page.property("showWindows")
    QTest.keyClick(view, Qt.Key_Home)
    assert not page.property("showWindows")
    assert not warnings, warnings
    view.close()
print("Appearance tabs, keyboard search and one opacity write on pointer release passed")
