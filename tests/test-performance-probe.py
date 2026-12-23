"""Verify Hyprland read failures and confirmations using the real QML handler."""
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
print("Hyprland mode confirmations and failed reads passed")
