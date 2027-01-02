"""Exercise the actual Theme Studio draft and catalog, with isolated service fixtures."""
import json
import os
from pathlib import Path
import runpy
import shutil
import tempfile

os.environ.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
from PySide6.QtCore import QMetaObject, QPoint, QUrl, Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest

app = QGuiApplication([])
fixture = runpy.run_path(str(Path(__file__).with_name("test-control-radios.py")))
source = fixture["SOURCE"]
single = fixture["singleton"]


def find(item, name):
    if item.objectName() == name:
        return item
    for child in item.childItems():
        found = find(child, name)
        if found is not None:
            return found
    return None


def type_text(text):
    for char in text:
        QTest.keyClick(view, char)


def click(item):
    assert item is not None and item.property("enabled") and item.isVisible(), item
    point = item.mapToScene(item.boundingRect().center()).toPoint()
    QTest.mouseClick(view, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier, point)
    QTest.qWait(30)


with tempfile.TemporaryDirectory() as tmp:
    folder = Path(tmp)
    fixture["prepare"](folder)
    config = folder / "qs/modules/valora/config"
    services = config.parent / "services"
    for name in ("Theme", "ThemePresetManager", "Slider", "ThemeCatalog", "SettingsSummary", "SettingsFilter", "SettingsTabs", "SettingsChoice"):
        shutil.copy(source / f"Valora{name}.qml", folder)
    shutil.copy(source / "ValoraColor.js", folder)
    (folder / "ValoraGlassBackdrop.qml").write_text('''import QtQuick
Item {
    objectName: "theme-lens-probe"
    property string outputName
    property bool transientPanel
    property real paneRadius
    property size viewport
    property point offset
    property var styleOverride
    property color backdropTone
    property color backdropAccent
    property color backdropDeep
    readonly property bool ready: true
}
''')
    (folder / "ValoraShellColors.qml").write_text("import QtQuick\nItem {property bool showEditorLink; implicitHeight: 40}")
    (folder / "config").mkdir()
    shutil.copy(source / "config/ThemeDesign.js", folder / "config")
    # Use the actual library's validation and group application logic, with
    # the filesystem watcher as an inert fixture. Python's real catalog CLI
    # is covered separately by theme-library-audit.sh.
    library = (source / "ValoraThemeLibrary.qml").read_text().replace("import Quickshell\n", "").replace("Singleton {", "Item {")
    (folder / "ValoraThemeLibrary.qml").write_text(library)
    with (folder / "qmldir").open("a") as out:
        out.write("singleton ValoraThemeLibrary 1.0 ValoraThemeLibrary.qml\n")
    (folder / "ValoraUserFile.qml").write_text('''import QtQuick
Item {
    property string location
    property bool watchChanges
    signal loaded()
    signal fileChanged()
    signal loadFailed()
    function reload() {}
    function text() { return "" }
}
''')
    single(folder / "Quickshell/Services/UPower", "UPower", '''
        property bool onBattery: false
        property QtObject displayDevice: QtObject { property bool ready: true; property real percentage: 1 }
    ''')
    single(config, "ValoraPaths", '''
        property string downloads: ""
        property string home: ""
        property string themeCatalogFile: ""
        function fileUrl(path) { return "file:///tmp" }
    ''')
    single(folder, "ValoraDialogs", "function show(dialog, owner) {}")
    single(folder, "ValoraUiFeedback", "function play(effect) {}")
    real_config = (source / "config/ValoraConfig.qml").read_text()
    edit = real_config[real_config.index("    function editGroup"):real_config.index("    property bool ready: false")]
    sanitize = real_config[real_config.index("    function sanitizeMaterialOverrides"):real_config.index("    function sanitizeWallpaperPaths")]
    default = real_config[real_config.index("    function defaultStyle"):real_config.index("    function sanitizeMediaOverlayPosition")]
    (config / "ValoraConfig.qml").write_text('''pragma Singleton
import QtQuick
QtObject {
    id: root
    property var style: sanitizeStyle(Object.assign(defaultStyle(), {motionScale: 0.41, materialOverrides: {primary: "#993399"}}))
    property bool wallpaperAdaptiveTheme: true
    property var wallpaperAdaptivePalette: ({dark: {primary: "#993399", surface: "#151515"}})
    property string wallpaperPaletteProvider: "matugen"
    property string themePreset: "valora-dark"
    property var lastControlEdit: null
''' + edit + sanitize + default + "}\n")
    # The production resolver consumes the scene policy and effective palette.
    # Model those providers explicitly instead of accepting ReferenceErrors.
    single(services, "ValoraScenes", "property var activePolicy: ({})")
    single(services, "ValoraWallpapers", 'property var effectivePalette: ({dark: {primary: "#993399", surface: "#151515"}})')
    # The save operation itself is deferred until the fixture signals success.
    single(services, "ValoraThemePresets", '''
        property bool busy: false
        property var pending: null
        property string statusMessage: ""
        signal completed(string operation, bool success, string themeId, string path)
        function savePreset(preset) { busy = true; pending = preset }
        function removePreset(id) {}
        function importTheme(path) {}
        function exportPreset(preset, path) {}
    ''')
    (folder / "Check.qml").write_text('''import QtQuick
import qs.modules.valora.config
import qs.modules.valora.services
Flickable {
    id: shell
    width: 650; height: 540
    contentHeight: manager.height + 16; contentWidth: width
    clip: true
    readonly property string activeStyle: JSON.stringify(ValoraConfig.style)
    readonly property string activeTheme: ValoraConfig.themePreset
    readonly property bool adaptive: ValoraConfig.wallpaperAdaptiveTheme
    readonly property string activeAccent: String(ValoraTheme.accent)
    readonly property string pendingJson: JSON.stringify(ValoraThemePresets.pending)
    function reveal(item) { contentY = Math.max(0, Math.min(contentHeight - height, item.mapToItem(manager, 0, 0).y - 10)) }
    function succeed() {
        const preset = ValoraThemePresets.pending
        ValoraThemeLibrary.userPresets = [preset]
        ValoraThemeLibrary.applyPreset(preset)
        ValoraThemePresets.busy = false
        ValoraThemePresets.completed("save", true, preset.id, "")
    }
    function fail() {
        ValoraThemePresets.busy = false
        ValoraThemePresets.completed("save", false, "", "")
    }
    ValoraThemePresetManager { id: manager; x: 8; y: 8; width: shell.width - 16; height: implicitHeight
        scrollY: shell.contentY; viewportHeight: shell.height; viewportOffset: y
    }
}
''')
    (folder / "Gallery.qml").write_text('''import QtQuick
import qs.modules.valora.config
ValoraThemeCatalog {
    width: 650; height: 540
    readonly property string activeStyle: JSON.stringify(ValoraConfig.style)
    readonly property string activeTheme: ValoraConfig.themePreset
    readonly property bool adaptive: ValoraConfig.wallpaperAdaptiveTheme
    function allowAdaptive() { ValoraConfig.wallpaperAdaptiveTheme = true }
    function undo() { ValoraConfig.undoControlEdit() }
}
''')
    view = QQuickView()
    view.engine().addImportPath(str(folder))
    warnings = []
    view.engine().warnings.connect(lambda errors: warnings.extend(err.toString() for err in errors))
    view.setResizeMode(QQuickView.ResizeMode.SizeRootObjectToView)
    view.setSource(QUrl.fromLocalFile(str(folder / "Check.qml")))
    assert view.status() == QQuickView.Status.Ready, [err.toString() for err in view.errors()]
    view.show(); QTest.qWait(150)
    page = view.rootObject()
    manager = find(page, "theme-preset-manager")
    before = page.property("activeStyle")
    click(find(manager, "theme-design-toggle")); QTest.qWait(150)
    assert manager.property("composing") and page.property("activeStyle") == before
    picker = find(manager, "theme-design-token")
    assert picker and picker.property("background").property("radius") > 0
    assert picker.property("currentText") == "Main accent"
    picker.forceActiveFocus()
    QTest.keyClick(view, Qt.Key_Down)
    QTest.qWait(40)
    assert manager.property("draftToken") != "accent"
    QTest.keyClick(view, Qt.Key_Up)
    QTest.qWait(40)
    assert manager.property("draftToken") == "accent"
    field = find(manager, "theme-design-color")
    click(field)
    QTest.keyClick(view, Qt.Key.Key_A, Qt.KeyboardModifier.ControlModifier)
    type_text("#14af77")
    QTest.keyClick(view, Qt.Key.Key_Return)
    QTest.qWait(30)
    assert manager.property("draftPalette").toVariant()["accent"] == "#14af77"
    assert page.property("activeAccent") == "#993399"
    click(find(manager, "theme-design-toggle"))
    assert not manager.property("composing") and page.property("activeStyle") == before
    click(find(manager, "theme-design-toggle")); QTest.qWait(30)
    # Keyboard on real slider updates only the draft.
    slider = find(manager, "theme-design-radiusScale")
    page.setProperty("contentY", min(page.property("contentHeight") - page.height(), slider.mapToItem(manager, QPoint(0, 0)).y() - 10))
    slider.forceActiveFocus()
    QTest.keyClick(view, Qt.Key.Key_Right)
    QTest.qWait(30)
    assert manager.property("draftAppearance").toVariant()["radiusScale"] > 1
    assert page.property("activeStyle") == before
    material = find(manager, "theme-design-material-grain")
    page.setProperty("contentY", max(0, material.mapToItem(manager, QPoint(0, 0)).y() - 10))
    click(material)
    assert manager.property("draftAppearance").toVariant()["glassFinish"] == "grain"
    page.setProperty("contentY", 0); QTest.qWait(50)
    lens = find(manager, "theme-lens-probe")
    assert lens and lens.property("transientPanel") and lens.property("styleOverride").toVariant()["glassFinish"] == "grain"
    field = find(manager, "theme-design-color")
    page.setProperty("contentY", max(0, field.mapToItem(manager, QPoint(0, 0)).y() - 10))
    click(field)
    QTest.keyClick(view, Qt.Key.Key_A, Qt.KeyboardModifier.ControlModifier)
    type_text("#14af77")
    assert manager.property("draftPalette").toVariant()["accent"] == "#14af77"
    # Save without Enter. Switching colors first must preserve the draft.
    picker = find(manager, "theme-design-token")
    picker.forceActiveFocus()
    QTest.keyClick(view, Qt.Key_Down)
    QTest.keyClick(view, Qt.Key_Up)
    assert field.property("text") == "#14af77"
    name = find(manager, "preset-name")
    page.setProperty("contentY", max(0, min(page.property("contentHeight") - page.height(), name.mapToItem(manager, QPoint(0, 0)).y() - 10)))
    assert find(manager, "theme-lens-probe") is None  # Release hidden texture.
    click(name)
    type_text("Fixture Design")
    click(find(manager, "save-theme"))
    pending = json.loads(page.property("pendingJson"))
    assert pending["accent"] == "#14af77"
    assert pending["id"] == "user-fixture-design" and pending["appearance"]["glassFinish"] == "grain"
    assert page.property("activeTheme") == "valora-dark" and page.property("adaptive")
    QMetaObject.invokeMethod(page, "fail")
    assert manager.property("composing") and page.property("activeStyle") == before
    click(find(manager, "save-theme"))
    QMetaObject.invokeMethod(page, "succeed")
    QTest.qWait(100)
    assert not manager.property("composing") and page.property("activeTheme") == pending["id"]
    assert not page.property("adaptive") and page.property("activeAccent") == "#14af77"
    applied = json.loads(page.property("activeStyle"))
    assert applied["glassFinish"] == "grain" and applied["radiusScale"] > 1 and applied["motionScale"] == 0.41
    assert applied["materialOverrides"] == {}
    # Reopen at a narrow width, verifying the palette field and preview stay in bounds.
    page.setProperty("contentY", 0); view.resize(240, 520); QTest.qWait(50)
    click(find(manager, "theme-design-toggle")); QTest.qWait(50)
    for name in ("theme-design-preview", "theme-design-token", "theme-design-color", "theme-design-font", "theme-design-material-grain"):
        item = find(manager, name)
        pos = item.mapToItem(manager, QPoint(0, 0))
        assert 0 <= pos.x() and pos.x() + item.width() <= manager.width() + 1, (name, pos.x(), item.width(), manager.width())
    # Exercise selection from the actual gallery, including a legacy palette
    # and explicit confirmation before applying the combined design.
    view.resize(650, 540)
    view.setSource(QUrl.fromLocalFile(str(folder / "Gallery.qml")))
    assert view.status() == QQuickView.Status.Ready, [err.toString() for err in view.errors()]
    QTest.qWait(100)
    gallery = view.rootObject()
    manager_button = find(gallery, "theme-management")
    click(manager_button)
    assert find(gallery, "theme-design-toggle") is not None
    click(manager_button)
    QMetaObject.invokeMethod(gallery, "allowAdaptive")
    paper = find(gallery, "theme-paper")
    gallery.setProperty("contentY", min(gallery.property("contentHeight") - gallery.height(), max(0, paper.mapToItem(gallery, QPoint(0, 0)).y() - 10)))
    click(paper)
    assert gallery.property("activeTheme") == "paper" and gallery.property("adaptive")
    assert json.loads(gallery.property("activeStyle"))["glassFinish"] == "grain"
    fixed = find(gallery, "theme-user-fixture-design")
    gallery.setProperty("contentY", min(gallery.property("contentHeight") - gallery.height(), max(0, gallery.property("contentY") + fixed.mapToItem(gallery, QPoint(0, 0)).y() - 10)))
    click(fixed); QTest.qWait(50)
    assert gallery.property("activeTheme") == "paper" and gallery.property("adaptive")
    confirm = find(gallery, "theme-apply-fixed")
    gallery.setProperty("contentY", min(gallery.property("contentHeight") - gallery.height(), max(0, gallery.property("contentY") + confirm.mapToItem(gallery, QPoint(0, 0)).y() - 10)))
    click(confirm)
    assert gallery.property("activeTheme") == pending["id"] and not gallery.property("adaptive")
    QMetaObject.invokeMethod(gallery, "undo")
    assert gallery.property("activeTheme") == "paper" and gallery.property("adaptive")
    assert not [warning for warning in warnings if "ReferenceError" in warning or "TypeError" in warning], warnings
    view.close()
    print("theme-design: real gallery and draft UI, cancel, failed/successful save, fixed palette application and narrow layout passed")
