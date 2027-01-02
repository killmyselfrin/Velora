"""Exercise the actual optional Timeline / Qt Quick Particles QML types."""
import os
from pathlib import Path

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
from PySide6.QtCore import QUrl, QObject, qInstallMessageHandler
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest

app = QGuiApplication([])
warnings = []
qInstallMessageHandler(lambda _, __, message: warnings.append(message))
view = QQuickView()
source = Path(__file__).resolve().parents[1] / "modules/valora/optional/ValoraVelaReveal.qml"
view.setSource(QUrl.fromLocalFile(str(source)))
assert view.status() == QQuickView.Ready, view.errors()
view.resize(280, 180)
view.show()
root = view.rootObject()
halo = root.findChild(QObject, "velaRevealHalo")
emitter = root.findChild(QObject, "velaRevealEmitter")
particles = root.findChild(QObject, "velaRevealParticles")
assert emitter.property("emitRate") == 0
assert emitter.property("maximumEmitted") == 20
assert emitter.property("lifeSpan") + emitter.property("lifeSpanVariation") <= 950
# Real logical particles must be produced, expire, and never respawn.
for attempt in range(12):
    if not particles.property("empty"):
        break
    QTest.qWait(25)
assert not particles.property("empty"), "No particles emitted"
for progress, opacity in [(0, 0), (0.26, 0.48), (0.55, 0.28), (1, 0)]:
    root.setProperty("progress", progress)
    QTest.qWait(25)
    assert abs(halo.property("opacity") - opacity) < 0.01
assert halo.property("scale") > 1
for attempt in range(40):
    if particles.property("empty"):
        break
    QTest.qWait(25)
assert particles.property("empty"), "Particle burst did not expire"
QTest.qWait(200)
assert particles.property("empty"), "Particle burst repeated"
assert not warnings, warnings
print("PASS: native Timeline keyframes follow the parent clock; optional particle burst is bounded")
