"""Pointer, keyboard and layout behavior of the real capture selector, without screencopy."""
import os
from pathlib import Path
import runpy
import shutil
import tempfile

os.environ.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
from PySide6.QtCore import QPoint, QPointF, Qt, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickItem, QQuickView
from PySide6.QtTest import QTest

app = QGuiApplication([])
fx = runpy.run_path(str(Path(__file__).with_name("test-control-radios.py")))
with tempfile.TemporaryDirectory() as tmp:
    folder = Path(tmp)
    fx["prepare"](folder)
    fx["singleton"](folder, "ValoraUiFeedback", "function play(effect) {}")
    for name, body in (("Theme", "property int radiusHero: 16"), ("Motion", "property int shortDuration: 120")):
        path = folder / f"Valora{name}.qml"
        path.write_text(path.read_text().rstrip()[:-1] + body + "\n}\n")
    for name in ("ValoraCaptureOverlay", "ValoraBarModuleRegistry"):
        shutil.copy(fx["SOURCE"] / f"{name}.qml", folder)
    with (folder / "qmldir").open("a") as out:
        out.write("singleton ValoraBarModuleRegistry 1.0 ValoraBarModuleRegistry.qml\n")
    (folder / "Check.qml").write_text("""
import QtQuick
ValoraCaptureOverlay {
    width: 960; height: 600
    video: false; sound: false; canRecord: true
    property string result: ""
    onCancelled: result = "cancel"
    onRegionRequested: (x, y, w, h) => result = [x, y, w, h].join(",")
    onFullRequested: keyboard => result = keyboard ? "keyboard" : "full"
    onModeRequested: value => { video = value; sound = false }
    onSoundRequested: sound = !sound
    Component.onCompleted: {
        const custom = {left:["launcher"], center:["clock"], right:["settings"]}
        for (const orientation of ["horizontal", "vertical"]) {
            const bar = ValoraBarModuleRegistry.sanitizeLayoutForBar(custom, orientation, true, false)
            if (bar.center.join() !== "context,clock" || custom.center.join() !== "clock")
                throw Error("recording control did not preserve the layout")
            const hidden = ValoraBarModuleRegistry.sanitizeLayoutForBar(bar, orientation, false, false)
            if (hidden.center.join() !== "clock" || bar.center.join() !== "context,clock")
                throw Error("island switch changed a saved layout")
            const single = ValoraBarModuleRegistry.sanitizeLayoutForBar(
                { left: [], center: ["context"], right: [] }, orientation, false, false)
            if (single.center.join() !== "settings") throw Error("disabled the last interactive control")
            const visible = ValoraBarModuleRegistry.sanitizeLayoutForBar(bar, orientation, false, true)
            if (visible.center.join() !== "context,clock") throw Error("island not restored")
            const twice = ValoraBarModuleRegistry.sanitizeLayoutForBar(bar, orientation, true, false)
            if (twice.center.join() !== "context,clock") throw Error("extra stop control")
        }
    }
}
""")
    view = QQuickView()
    view.engine().addImportPath(tmp)
    warnings = []
    view.engine().warnings.connect(lambda errors: warnings.extend(e.toString() for e in errors))
    view.setSource(QUrl.fromLocalFile(str(folder / "Check.qml")))
    view.show()
    page = view.rootObject()
    assert page, warnings
    QTest.qWait(40)
    left = Qt.LeftButton

    def button(name):
        control = page.findChild(QQuickItem, "capture" + name)
        assert control, (name, warnings)
        return control

    def click(name):
        control = button(name)
        assert control.isVisible()
        QTest.mouseClick(view, left, pos=control.mapToScene(
            QPointF(control.width() / 2, control.height() / 2)).toPoint())
        QTest.qWait(25)

    def drag(start, end):
        page.setProperty("result", "")
        QTest.mousePress(view, left, pos=QPoint(*start))
        assert not button("Photo").isVisible()
        QTest.mouseMove(view, QPoint(*end))
        QTest.mouseRelease(view, left, pos=QPoint(*end))
        return page.property("result")

    assert drag((171, 153), (432, 358)) == "171,153,261,205"
    assert drag((432, 358), (171, 153)) == "171,153,261,205"
    assert drag((30, 250), (31, 256)) == ""
    assert page.pointAt(-20, 659) == QPointF(0, 600)
    click("Video")
    assert page.property("video") and not page.property("sound")
    click("Audio")
    assert page.property("sound")
    assert drag((432, 358), (171, 153)) == "171,153,260,204"
    click("Photo")
    assert not page.property("sound") and not button("Audio").isVisible()
    click("Screen")
    assert page.property("result") == "full"
    QTest.keyClick(view, Qt.Key_Escape)
    assert page.property("result") == "cancel"
    QTest.keyClick(view, Qt.Key_Return)
    assert page.property("result") == "keyboard"
    QTest.mouseClick(view, Qt.RightButton, pos=QPoint(144, 317))
    assert page.property("result") == "cancel"
    page.setProperty("canRecord", False)
    assert not button("Video").isVisible()
    page.setProperty("canRecord", True)
    page.setProperty("video", True)
    for width in (960, 600, 560, 480, 320, 256):
        page.setWidth(width)
        QTest.qWait(30)
        previous = 0
        for name in ("Photo", "Video", "Audio", "Screen", "Close"):
            item = button(name)
            x = item.mapToScene(QPointF()).x()
            assert x >= previous and x + item.width() <= width, (width, name, x, previous)
            previous = x + item.width()
    click("Close")
    assert page.property("result") == "cancel"
    assert not warnings, warnings
    view.close()

print("Capture selection, cancellation, audio opt-in, compact controls and recording indicator passed")
