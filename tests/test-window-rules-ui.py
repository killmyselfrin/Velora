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


def find_item(parent, name):
    # Repeater delegates are visual children; their QObject ownership is not
    # guaranteed to follow the same tree.
    if parent.objectName() == name:
        return parent
    for child in parent.childItems():
        result = find_item(child, name)
        if result is not None:
            return result
    return None


with tempfile.TemporaryDirectory() as tmp:
    folder = Path(tmp)
    fixture["prepare"](folder)
    for name in ("AppearanceStudio", "SettingsTabs", "Slider"):
        shutil.copy(source / f"Valora{name}.qml", folder)
    (folder / "ValoraToolkitSettings.qml").write_text("""
import QtQuick
Item { implicitHeight: 140; function focusFirst() { forceActiveFocus() } }
""")
    editor = (source / "ValoraAppTransparency.qml").read_text()
    (folder / "ValoraAppTransparency.qml").write_text(
        editor.replace("import Quickshell.Wayland\n", ""))
    (folder / "config").mkdir()
    shutil.copy(source / "config/AppTransparency.js", folder / "config")
    (folder / "ValoraThemeCatalog.qml").write_text("""
import QtQuick
Item { objectName: "themeCatalog"; property real contentY: 0 }
""")
    (folder / "ValoraAdaptiveIcon.qml").write_text("""
import QtQuick
Item { property string iconSource; property int iconSize; property color fallbackColor }
""")
    theme = folder / "ValoraTheme.qml"
    theme.write_text(theme.read_text().rstrip()[:-1] + 'property color presetSurfaceDeep: "black"\n}')
    single(folder, "ToplevelManager", 'property var toplevels: ({values: [{appId: "demo.Editor"}, {appId: "foot"}]})')
    module = folder / "qs/modules/valora"
    shutil.copy(source / "config/AppTransparency.js", module / "config")
    # Keep the actual job queue, success/error handling and saved settings.
    # Only replace the Quickshell process boundary.
    service = (source / "services/ValoraAppBackgrounds.qml").read_text()
    service = service.split("Singleton {", 1)[1].split("    Process {", 1)[0]
    service = service.replace('Quickshell.shellPath("scripts/app_backgrounds.py")', '"helper"')
    single(module / "services", "ValoraAppBackgrounds", service + """
        property int writes: 0
        property int outcome: 0
        property bool hold: false
        property QtObject worker: QtObject {
            function exec(args) {
                ++root.writes
                if (!root.hold) root.finish(root.outcome)
            }
        }
    """)
    svc = module / "services/ValoraAppBackgrounds.qml"
    svc.write_text(svc.read_text().replace("import QtQuick", """import QtQuick
import qs.modules.valora.config
import "../config/AppTransparency.js" as Apps"""))
    single(module / "services", "ValoraUiFeedback", "function play(name) {}")
    config = module / "config/ValoraConfig.qml"
    config.write_text(config.read_text().rstrip()[:-1] + """
        property var appTransparency: []
        property bool applyingHyprland: false
        property int hyprlandApplyStatus: 0
        property string wallpaperPath: ""
    }""")
    single(module / "config", "ValoraPaths", 'property string defaultWallpaperPath: ""; function fileUrl(s) { return "" }')
    single(module / "services", "ValoraSearch", 'function desktopEntry(id) { return null } property var applications: [{id:"f", name:"Firefox", startupClass:"firefox"}, {id:"kitty", name:"Kitty"}]')
    single(module / "services", "ValoraWallpapers", "function isVideo(path) { return false }")
    (folder / "Check.qml").write_text("""
import QtQuick
import qs.modules.valora.config
import qs.modules.valora.services
ValoraAppearanceStudio {
    width: 650
    height: 410
    initialControl: "appTransparency"
    function inputMotion(on: bool): void { ValoraMotion.panelMotionEnabled = on }
    property string snapshot: JSON.stringify(ValoraConfig.appTransparency)
    property int writes: ValoraAppBackgrounds.writes
    function setOutcome(code: int): void {
        ValoraAppBackgrounds.hold = false
        ValoraAppBackgrounds.outcome = code
    }
    function holdWriter(): void { ValoraAppBackgrounds.hold = true }
    function failWrite(): void { ValoraAppBackgrounds.finish(2) }
    function exerciseQueue(): bool {
        const jobs = ValoraAppBackgrounds
        jobs.hold = true
        jobs.request("kitty", 15)
        jobs.request("kitty", 25)
        jobs.request("kitty", 35)
        if (!jobs.active || jobs.queue.length !== 1 || jobs.rules[0].percent !== 35) return false
        jobs.finish(0)
        jobs.startNext()
        if (ValoraConfig.appTransparency[0].percent !== 15 || jobs.active.percent !== 35) return false
        jobs.finish(2)
        return !jobs.busy && !!jobs.error && jobs.rules[0].percent === 15
    }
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
    assert page and page.property("currentIndex") == 3, warnings
    assert page.findChild(QQuickItem, "themeCatalog") is None
    field = page.findChild(QQuickItem, "appTransparencySearch")
    slider = page.findChild(QQuickItem, "appTransparencySlider")
    assert field.hasActiveFocus()
    pulse = field.findChild(QQuickItem, "inputPulse")
    assert pulse and not pulse.isVisible()
    page.inputMotion(True)
    for key in (Qt.Key_F, Qt.Key_I, Qt.Key_R):
        QTest.keyClick(view, key)
        QTest.qWait(32)
        assert pulse.isVisible() and pulse.property("playing") and pulse.property("energy") > 0
    QTest.qWait(550)
    assert not pulse.property("playing") and not pulse.isVisible()
    page.inputMotion(False)
    for key in (Qt.Key_Backspace, Qt.Key_R, Qt.Key_Return):
        QTest.keyClick(view, key)
    QTest.qWait(80)
    assert not pulse.isVisible() and not pulse.property("playing")
    assert field.hasActiveFocus() and page.property("snapshot") == "[]"
    assert page.property("writes") == 0
    for term, expected in (("zen", "zen.widget.linux.transparency"), ("konsole", "Edit Current Profile")):
        field.setProperty("text", term)
        QTest.keyClick(view, Qt.Key_Return)
        QTest.qWait(70)
        guide = find_item(page, "nativeTransparencyGuide")
        instructions = find_item(page, "nativeTransparencyInstructions")
        assert guide.isVisible() and expected in instructions.property("text")
        assert page.property("snapshot") == "[]" and page.property("writes") == 0
        assert not slider.isVisible()
        QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier,
                         pos(find_item(page, "nativeTransparencyGuideClose")))
        QTest.qWait(70)
        assert field.hasActiveFocus() and not guide.isVisible()
    field.setProperty("text", "kit")
    QTest.keyClick(view, Qt.Key_Return)
    QTest.qWait(70)
    assert slider.hasActiveFocus() and page.property("snapshot") == '[{"appId":"kitty","percent":18,"background":true}]'
    assert page.property("writes") == 1
    QTest.mousePress(view, Qt.LeftButton, Qt.NoModifier, pos(slider, 0.25))
    QTest.mouseMove(view, pos(slider, 0.74))
    QTest.qWait(40)
    assert slider.property("shownRatio") > 0.7 and slider.property("value") == 18
    preview = page.findChild(QQuickItem, "backgroundPreview")
    label = page.findChild(QQuickItem, "opaquePreviewText")
    assert page.property("writes") == 1 and preview.opacity() == label.opacity() == 1
    assert 0.22 < preview.property("color").alphaF() < 0.30
    QTest.mouseRelease(view, Qt.LeftButton, Qt.NoModifier, pos(slider, 0.74))
    value = slider.property("value")
    assert 72 <= value <= 76 and page.property("writes") == 2, value
    QTest.keyClick(view, Qt.Key_Right)
    assert slider.property("value") == value + 1
    hide = page.findChild(QQuickItem, "backgroundOnly")
    image = page.findChild(QQuickItem, "opaquePreviewImage")
    QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, pos(hide))
    QTest.qWait(50)
    assert slider.property("value") == 100 and preview.property("color").alphaF() == 0
    assert preview.opacity() == image.opacity() == label.opacity() == 1
    QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, pos(hide))
    assert slider.property("value") == 0 and preview.property("color").alphaF() == 1
    QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, pos(page.findChild(QQuickItem, "removeCurrentRule")))
    assert page.property("snapshot") == "[]"
    QTest.keyClick(view, Qt.Key_Return)
    assert "foot" in page.property("snapshot")
    QTest.qWait(20)
    assert page.exerciseQueue()
    page.setOutcome(0)
    # New native terminals must use the same explicit writer, not a
    # compositor fallback; guide actions above never touched that writer.
    for term in ("rio", "wezterm"):
        page.goTo("appTransparency")
        QTest.qWait(40)
        field.forceActiveFocus()
        previous = page.property("writes")
        field.setProperty("text", term)
        QTest.keyClick(view, Qt.Key_Return)
        QTest.qWait(70)
        assert term in page.property("snapshot")
        assert page.property("writes") == previous + 1
        assert slider.hasActiveFocus()
    # A rejected new rule must not silently retarget the slider to the
    # first saved app, even with an edit queued while the helper was busy.
    saved = page.property("snapshot")
    for delayed in (True, False):
        page.goTo("appTransparency")
        QTest.qWait(40)
        field.forceActiveFocus()
        page.setOutcome(2)
        if delayed:
            page.holdWriter()
        before = page.property("writes")
        field.setProperty("text", "ghostty")
        QTest.keyClick(view, Qt.Key_Return)
        QTest.qWait(50)
        if delayed:
            assert slider.hasActiveFocus()
            QTest.keyClick(view, Qt.Key_Right)
            page.failWrite()
            QTest.qWait(50)
        assert page.property("snapshot") == saved
        QTest.keyClick(view, Qt.Key_Right)
        assert page.property("writes") == before + 1
        assert field.hasActiveFocus() and page.property("snapshot") == saved
    page.setOutcome(0)
    field.setProperty("text", "ghostty")
    QTest.keyClick(view, Qt.Key_Return)
    QTest.qWait(50)
    assert slider.hasActiveFocus() and "ghostty" in page.property("snapshot")
    assert page.property("writes") == before + 2
    # The shared strip sizes localized tabs with the actual font metrics.
    # An absolute x offset inherited from equal-width tabs can hit Interface
    # rather than Themes on a machine with a different default font.
    theme_tab = find_item(page, "settingsTab-0")
    viewport = find_item(page, "settingsTabViewport")
    assert theme_tab is not None and viewport is not None
    target = theme_tab.mapToItem(viewport, QPointF(theme_tab.width() / 2, theme_tab.height() / 2))
    assert 0 <= target.x() < viewport.width() and 0 <= target.y() < viewport.height()
    QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, pos(theme_tab))
    assert page.property("currentIndex") == 0
    assert page.findChild(QQuickItem, "themeCatalog")
    QTest.keyClick(view, Qt.Key_End)
    assert page.property("currentIndex") == 3
    QTest.keyClick(view, Qt.Key_Home)
    assert page.property("currentIndex") == 0
    assert not warnings, warnings
    view.close()
print("Appearance tabs, keyboard search and background-only preview, error recovery and one write on pointer release passed")
