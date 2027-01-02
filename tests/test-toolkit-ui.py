"""Exercise the actual toolkit page, with only Quickshell IPC mocked."""
import json
import os
import runpy
import shutil
import tempfile
from pathlib import Path

os.environ.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
from PySide6.QtCore import QPointF, QUrl, Qt, qInstallMessageHandler
from PySide6.QtGui import QGuiApplication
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
    for name in ("ValoraToolkitSettings.qml", "ValoraSettingsSummary.qml"):
        shutil.copy(source / name, folder)
    theme = folder / "ValoraTheme.qml"
    theme.write_text(theme.read_text().rstrip()[:-1] + "property bool dark: true; property color error: \"red\"\n}")
    services = folder / "qs/modules/valora/services"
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
    payload = json.dumps([icon.as_uri()] * 4)
    (io / "Process.qml").write_text('''import QtQuick
QtObject {
    property bool running: false
    property var command: []
    property QtObject stdout
    signal exited(int code)
    function exec(args) { command = args; running = true }
    onRunningChanged: if (running) Qt.callLater(() => {
        stdout.text = command.includes("--icons") ? ''' + json.dumps(payload) + ''' : "absent"
        stdout.streamFinished()
        running = false
        exited(0)
    })
}
''')
    (folder / "Check.qml").write_text('''import QtQuick
import Quickshell
import qs.modules.valora.services
Item {
    width: 720; height: 900
    property var detached: Quickshell.detached
    function unavailable() { ValoraTools.available = false }
    ValoraToolkitSettings { anchors.left: parent.left; anchors.right: parent.right }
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
    root.unavailable()
    QTest.qWait(30)
    assert not button.isVisible()
    assert not warnings, "\n".join(warnings)
print("PASS: native toolkit page displays installed icons, opens per-launch preview, reflows at narrow widths")
