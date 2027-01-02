"""Actual ValoraSystemInfo singleton with a fixture Quickshell process boundary."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
CHECK = """
import QtQuick
import ValoraTest
Window {
    id: win
    visible: true
    function check(ok, label) {
        if (!ok) {
            console.error(label)
            Qt.exit(1)
            throw Error(label)
        }
    }
    Timer {
        interval: 30
        running: true
        onTriggered: {
            const service = ValoraSystemInfo
            check(!service.lockSampling && !service.lockMetricsBackend, "hidden sampler")
            service.lockReaders++
            check(service.lockSampling, "first reader did not start sampler")
            service.applyLockSnapshot('{"cpu":14,"ram":40,"memory":4.3,"source":"core"}')
            check(service.lockMetricsBackend === "core" && service.lockStats.cpu === 14, "core snapshot")
            service.lockReaders++
            service.applyLockSnapshot('broken partial line')
            check(service.lockStats.cpu === 14, "malformed output replaced valid sample")
            service.lockReaders--
            check(service.lockSampling, "second reader did not retain shared sampler")
            service.applyLockSnapshot('{"cpu":22,"ram":41,"memory":4.4,"source":"procfs"}')
            check(service.lockMetricsBackend === "procfs" && service.lockStats.cpu === 22, "fallback snapshot")
            service.lockReaders--
            check(!service.lockSampling && !service.lockMetricsBackend, "last reader retained gauges")
            service.applyLockSnapshot('{"cpu":55,"source":"core"}')
            check(!service.lockMetricsBackend && service.lockStats.cpu === undefined, "late sample leaked")
            console.log("Actual SystemInfo demand and backend handoff passed")
            Qt.quit()
        }
    }
}
"""

with tempfile.TemporaryDirectory() as temporary:
    folder = Path(temporary)
    qs = folder / "Quickshell"
    io = qs / "Io"
    io.mkdir(parents=True)
    (qs / "qmldir").write_text("module Quickshell\nSingleton 1.0 Singleton.qml\nsingleton Quickshell 1.0 Quickshell.qml\n")
    (qs / "Singleton.qml").write_text("import QtQuick\nItem {}")
    (qs / "Quickshell.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject { function shellPath(path) { return path } }")
    (io / "qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nSplitParser 1.0 SplitParser.qml\nStdioCollector 1.0 StdioCollector.qml\nFileView 1.0 FileView.qml\n")
    (io / "Process.qml").write_text("""
import QtQuick
Item {
    property bool running: false
    property var command: []
    property var environment: ({})
    property QtObject stdout
}
""")
    (io / "SplitParser.qml").write_text("import QtQuick\nQtObject { signal read(string line) }")
    (io / "StdioCollector.qml").write_text("import QtQuick\nQtObject { property string text: ''; signal streamFinished() }")
    (io / "FileView.qml").write_text("""
import QtQuick
QtObject {
    property string path
    signal loaded()
    function text() { return 'NAME=Arch\nID=arch' }
    function reload() { loaded() }
}
""".replace("Arch\nID", "Arch\\nID"))
    service = folder / "ValoraTest"
    service.mkdir()
    (service / "qmldir").write_text("module ValoraTest\nsingleton ValoraSystemInfo 1.0 ValoraSystemInfo.qml\n")
    shutil.copyfile(ROOT / "modules/valora/services/ValoraSystemInfo.qml", service / "ValoraSystemInfo.qml")
    (folder / "Check.qml").write_text(CHECK)
    env = dict(os.environ, QML_IMPORT_PATH=temporary,
               QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
    run = subprocess.run([env.get("QML", "qml"), "Check.qml"], cwd=folder, env=env,
                         text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=10)
    print(run.stdout, end="")
    if run.returncode or "Actual SystemInfo demand and backend handoff passed" not in run.stdout or "file:///" in run.stdout:
        raise SystemExit(1)
