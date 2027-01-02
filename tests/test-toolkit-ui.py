"""Exercise the actual toolkit page, with only Quickshell IPC mocked."""
import json
import os
import runpy
import shutil
import tempfile
from pathlib import Path

os.environ.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
from PySide6.QtCore import QPointF, QUrl, Qt, qInstallMessageHandler
from PySide6.QtGui import QGuiApplication, QFontDatabase
from PySide6.QtQuick import QQuickView, QQuickItem
from PySide6.QtTest import QTest

app = QGuiApplication([])
warnings = []
qInstallMessageHandler(lambda _, __, message: warnings.append(message))
fixture = runpy.run_path(str(Path(__file__).with_name("test-control-radios.py")))
source = fixture["SOURCE"]
single = fixture["singleton"]


def walk(item, name):
    found = [item] if item.objectName() == name else []
    for child in item.childItems():
        found += walk(child, name)
    return found


with tempfile.TemporaryDirectory() as tmp:
    folder = Path(tmp)
    fixture["prepare"](folder)
    for name in ("ValoraToolkitSettings.qml", "ValoraSettingsSummary.qml", "ValoraSettingsChoice.qml", "ValoraTheme.qml", "ValoraColor.js"):
        shutil.copy(source / name, folder)
    # Actual stock theme resolver; only system/service inputs are synthetic.
    single(folder, "ValoraThemeLibrary", "property var presets: []")
    config = folder / "qs/modules/valora/config/ValoraConfig.qml"
    config.write_text(config.read_text().rstrip()[:-1] + """
        property string themePreset: "valora-dark"
        property var wallpaperAdaptivePalette: ({})
        property bool wallpaperAdaptiveTheme: false
        property string wallpaperPaletteProvider: "matugen"
    }
    """)
    single(folder / "Quickshell/Services/UPower", "UPower", "property bool onBattery: false; property var displayDevice: ({ready: false, percentage: 1})")
    services = folder / "qs/modules/valora/services"
    # Keep the actual combined Theme resolver: a neutral scene contributes
    # no override, and missing adaptive colors fall back to the stock preset.
    single(services, "ValoraScenes", "property var activePolicy: ({})")
    single(services, "ValoraWallpapers", "property var effectivePalette: ({})")
    single(services, "ValoraTools", '''
        property bool available: true
        property bool checking: false
        function has(name) { return available }
        function refresh() {}
    ''')
    single(services, "ValoraUiFeedback", "function play(name) {}")
    shell = folder / "Quickshell"
    single(shell, "Quickshell", '''
        property var detached: []
        property var overlayArgs: []
        property bool failNextOverlay: false
        property var states: ({violet: "absent", blue: "absent", grey: "modified"})
        function overlayResult(args) {
            overlayArgs = args
            const op = args[3]
            const color = args[4]
            if (op === "export" || op === "remove") {
                states[color] = op === "export" ? "managed" : "absent"
            }
            return JSON.stringify({themes: Object.keys(states).map(key => ({color: key, name: "Valora-Papirus-" + key[0].toUpperCase() + key.substring(1), state: states[key], available: true}))})
        }
        function shellPath(path) { return path }
        function execDetached(args) { detached = args }
    ''')
    io = shell / "Io"
    io.mkdir()
    (io / "qmldir").write_text("Process 1.0 Process.qml\nStdioCollector 1.0 StdioCollector.qml\n")
    (io / "StdioCollector.qml").write_text('''import QtQuick
QtObject { property string text: ""; signal streamFinished() }
''')
    icon = folder / "folder.svg"
    icon.write_text('<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48"><rect width="48" height="48" fill="#a99cfd"/></svg>')
    samples = os.environ.get("VALORA_TEST_PAPIRUS_DIR")
    if samples:
        files = [Path(samples) / (name + ".svg") for name in ("folder", "folder-violet", "folder-blue", "folder-grey")]
        assert all(path.is_file() for path in files)
        payload = json.dumps([path.as_uri() for path in files])
    else:
        payload = json.dumps([icon.as_uri()] * 4)
    if font := os.environ.get("VALORA_TEST_SYMBOL_FONT"):
        assert QFontDatabase.addApplicationFont(font) >= 0
    (io / "Process.qml").write_text('''import QtQuick
import Quickshell
QtObject {
    property bool running: false
    property var command: []
    property QtObject stdout
    signal exited(int code)
    function exec(args) { command = args; running = true }
    onRunningChanged: if (running) Qt.callLater(() => {
        if (command.includes("--papirus") && Quickshell.failNextOverlay) {
            Quickshell.failNextOverlay = false
            stdout.text = ""
            stdout.streamFinished()
            running = false
            exited(1)
            return
        }
        stdout.text = command.includes("--icons") ? ''' + json.dumps(payload) + ''' : command.includes("--papirus") ? Quickshell.overlayResult(command) : "absent"
        stdout.streamFinished()
        running = false
        exited(0)
    })
}
''')
    (folder / "Check.qml").write_text('''import QtQuick
import Quickshell
import qs.modules.valora.services
Rectangle {
    width: 720; height: 900
    color: ValoraTheme.background
    property var detached: Quickshell.detached
    property var overlayArgs: Quickshell.overlayArgs
    property alias selectedColor: toolkit.papirusColor
    function unavailable() { ValoraTools.available = false }
    function failOverlay() { Quickshell.failNextOverlay = true }
    ValoraToolkitSettings { id: toolkit; anchors.fill: parent; anchors.margins: 12 }
}
''')
    view = QQuickView()
    view.engine().addImportPath(tmp)
    view.setResizeMode(QQuickView.SizeRootObjectToView)
    view.setSource(QUrl.fromLocalFile(str(folder / "Check.qml")))
    assert view.status() == QQuickView.Ready, view.errors()
    view.show()
    root = view.rootObject()
    QTest.qWait(120)
    button = root.findChild(QQuickItem, "toolkitKvantumPreview")
    assert button and button.isVisible() and button.isEnabled(), warnings
    for width in (720, 340, 280):
        view.resize(width, 1200)
        QTest.qWait(90)
        tiles = walk(root, "toolkitPapirusIcon")
        assert len(tiles) == 4, warnings
        for tile in tiles:
            assert tile.isVisible()
            assert tile.mapToScene(QPointF(tile.width(), 0)).x() <= width + 1
    view.resize(720, 900)
    QTest.qWait(70)
    point = button.mapToScene(QPointF(button.width()/2, button.height()/2)).toPoint()
    QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, point)
    assert root.property("detached").toVariant() == ["python3", "scripts/toolkit_theme.py", "--kvantum", "kvantumpreview"]
    export = root.findChild(QQuickItem, "toolkitPapirusExport")
    remove = root.findChild(QQuickItem, "toolkitPapirusRemove")
    choice = root.findChild(QQuickItem, "toolkitPapirusColor")
    assert export.isVisible() and export.isEnabled() and not remove.isVisible(), warnings
    def click(item):
        point = item.mapToScene(QPointF(item.width()/2, item.height()/2)).toPoint()
        QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, point)
        QTest.qWait(60)
    # Actual keyboard selection and native pointer actions select a single variant.
    choice.forceActiveFocus()
    QTest.keyClick(view, Qt.Key_Down)
    QTest.qWait(70)
    assert root.property("selectedColor") == "blue", warnings
    root.failOverlay()
    click(export)
    assert export.isVisible() and not export.isEnabled() and not remove.isVisible()
    click(root.findChild(QQuickItem, "toolkitRefresh"))
    assert export.isEnabled()
    click(export)
    assert root.property("overlayArgs").toVariant()[-2:] == ["export", "blue"]
    assert remove.isVisible() and not export.isVisible()
    if output := os.environ.get("VALORA_TEST_RENDER_DIR"):
        view.resize(720, 568)
        QTest.qWait(120)
        view.grabWindow().save(str(Path(output) / "papirus-overlay-exported.png"))
        view.resize(720, 900)
        QTest.qWait(60)
    click(remove)
    assert root.property("overlayArgs").toVariant()[-2:] == ["remove", "blue"]
    assert export.isVisible() and not remove.isVisible()
    choice.forceActiveFocus()
    QTest.keyClick(view, Qt.Key_Down)
    QTest.qWait(60)
    assert root.property("selectedColor") == "grey"
    assert not export.isVisible() and not remove.isVisible(), warnings
    choice.forceActiveFocus()
    QTest.keyClick(view, Qt.Key_Up)
    QTest.qWait(60)
    if output := os.environ.get("VALORA_TEST_RENDER_DIR"):
        view.resize(720, 568)
        QTest.qWait(120)
        view.grabWindow().save(str(Path(output) / "papirus-overlay-preview.png"))
    root.unavailable()
    QTest.qWait(30)
    assert not button.isVisible()
    assert not warnings, "\n".join(warnings)
print("PASS: native stock toolkit page, per-launch preview, keyboard-selected overlay export/removal and narrow layouts")
