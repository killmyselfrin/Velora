"""Verify Hyprland read failures and confirmations using the real QML handler."""
import json
import os
from pathlib import Path

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlComponent, QQmlEngine

path = Path(__file__).resolve().parents[1] / "modules/valora/services/ValoraPerformance.qml"
source = path.read_text()
state = source[source.index("    property bool gameModeActive"):source.index("    function refreshGameMode")]
handler = source[source.index("    function finishProbe"):source.index("\n    Process {")]
app = QGuiApplication([])
engine = QQmlEngine()
component = QQmlComponent(engine)
component.setData(("import QtQuick\nQtObject { id: root\n" + state + handler + "}").encode(), QUrl())
assert component.isReady(), component.errorString()
service = component.create()
confirmed = []
service.gameModeApplied.connect(confirmed.append)


def read(status, output, request=None):
    service.setProperty("busy", True)
    if request is not None:
        service.setProperty("requestedGameMode", request)
        service.setProperty("applyPending", True)
        service.setProperty("lastError", "")
    service.finishProbe(status, output)
    assert not service.property("busy")
    assert not service.property("applyPending")


read(0, '{"int":0}')
assert service.property("gameModeActive")
for status, output in [(1, '{"int":1}'), (0, ''), (0, '{}'), (0, '{"bool":null}'),
                       (0, '{"value":""}'), (0, '{"int":2}'), (0, '{"error":"unsupported"}')]:
    read(status, output)
    assert service.property("gameModeActive"), "bad probe overwrote last good state"
    assert service.property("probeError") and not service.property("lastError")

read(1, "", False)
assert service.property("lastError"), "missing acknowledgement must be visible"
read(0, '{"bool":true}')
assert not service.property("gameModeActive")
assert not service.property("probeError") and not service.property("lastError")
assert confirmed == [], "late read acknowledged a stale request"
read(0, '{"value":"1"}', True)
assert service.property("lastError") and not confirmed
read(0, '{"bool":false}', True)
read(0, '{"value":"1"}', False)
assert confirmed == [True, False]
assert not service.property("lastError")
assert '["hyprctl", "reload"]' not in source
assert "hl.get_config" in service.property("modernGameModeExpression")
assert "hl.config(__valora_game_restore)" in service.property("restoreGameModeExpression")

# Legacy getoption --batch is one JSON object per command with blank lines
# between responses. Restore only numeric values read under their expected key.
values = [
    ("animations:enabled", 1), ("decoration:shadow:enabled", 0), ("decoration:blur:enabled", 1),
    ("decoration:rounding", 13), ("general:gaps_in", "2 4 6 8"),
    ("general:gaps_out", "7 12 7 12"), ("general:border_size", 3)
]
entries = [json.dumps({"option": key, "custom" if isinstance(value, str) else "int": value})
           for key, value in values]
payload = "\n\n\n".join(entries)
commands = service.legacyBatches(payload).toVariant()
assert commands["restore"] == "; ".join(f"keyword {key} {value}" for key, value in values)
assert "keyword general:gaps_in 0" in commands["apply"]
assert "keyword general:border_size 1" in commands["apply"]
for invalid in ("not json", "1; reload", "1 2 3 4 5"):
    safe = service.legacyBatches(payload.replace("2 4 6 8", invalid)).toVariant()
    assert "gaps_in" not in safe["apply"] and "gaps_in" not in safe["restore"]
    assert "gaps_out" in safe["restore"]
assert not service.legacyBatches("{}")
print("Hyprland mode confirmation, failed reads and isolated legacy restore passed")

# A manual Game Mode toggle used to get reversed by the last scene. Exercise
# the actual scene policy, debounce and signal handlers, without a compositor.
from PySide6.QtTest import QTest

scenes = path.with_name("ValoraScenes.qml").read_text()
fields = scenes[scenes.index("    property bool baselineCaptured"):scenes.index("    readonly property var sceneIds")]
policy = scenes[scenes.index("    function captureBaseline"):scenes.index("    function activate(")]
responses = scenes[scenes.index("    Connections {\n        target: ValoraPerformance"):
                   scenes.index("    // A native wall-clock subscription")]
timer = scenes[scenes.index("    Timer {\n        id: sceneApplyTimer"):scenes.index("    Timer {\n        id: startupApply")]
check = """
import QtQuick
Item {
    id: root
    property bool ready: true
    property string activeSceneId: "balanced"
    property var sceneIds: ["balanced", "gaming", "work"]
    property string activationSource: ""
    property var activePolicy: ({gameMode: activeSceneId === "gaming"})
    signal policyApplied(string scene)
    signal sceneActivated(string scene, string source)
    QtObject {
        id: perf
        property bool busy: false
        property bool gameModeActive: false
        signal gameModeApplied(bool enabled)
        function setGameMode(value) { root.requests += value ? "1" : "0"; busy = true }
    }
    QtObject { id: notifications; property bool silent: false }
    QtObject { id: idle; property bool inhibit: false; function setInhibit(value) { inhibit = value } }
    property string requests: ""
    function confirmed(value: bool) {
        perf.busy = false
        perf.gameModeActive = value
        perf.gameModeApplied(value)
    }
    function select(name: string) { root.applyScene(name, "manual") }
""" + fields + policy + responses + timer + "}"
check = check.replace("ValoraPerformance", "perf").replace("ValoraIdle", "idle").replace("ValoraNotifications", "notifications")
component.setData(check.encode(), QUrl())
assert component.isReady(), component.errorString()
panel = component.create()
panel.confirmed(True)
QTest.qWait(290)
assert panel.property("requests") == "", "Balanced immediately undid a manual toggle"
panel.select("work")
QTest.qWait(80)
assert panel.property("requests") == "0" and panel.property("baselineGameMode")
panel.select("gaming")
QTest.qWait(80)
panel.select("balanced")
QTest.qWait(80)
assert panel.property("policyQueued") and panel.property("requests") == "0"
panel.confirmed(False)
QTest.qWait(80)
assert panel.property("requests") == "01" and not panel.property("policyQueued")
panel.confirmed(True)
assert not panel.property("baselineCaptured")
panel.confirmed(False)
QTest.qWait(290)
assert panel.property("requests") == "01"
print("Scenes respect manual Game Mode and restore the last requested baseline")
