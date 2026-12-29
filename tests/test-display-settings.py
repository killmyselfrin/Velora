"""Exercise the actual Displays page and monitor transactions with Qt input.

Only process/file/Wayland I/O is replaced. No compositor or monitor is changed.
"""
import json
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
helpers = runpy.run_path(str(Path(__file__).with_name("test-control-radios.py")))
source = helpers["SOURCE"]
first = dict(name="DP-1", make="LG", model="Wide", width=2560, height=1440,
             scale=1.25, refreshRate=164.958, vrr=True, x=-2048, y=0,
             currentFormat="XRGB8888", serial="must stay out of profiles", focused=True,
             availableModes=["2560x1440@164.96Hz", "2560x1440@144Hz", "2560x1440@60.00Hz",
                             "2560x1440@59.94Hz", "1920x1080@164.96Hz", "1920x1080@120Hz",
                             "1280x720@60Hz", "1280x720@120Hz", "1280x720@120.00Hz", "invalid"])
second = dict(name="HDMI-A-1", make="DELL", model="Office", width=3840, height=2160,
              scale=2, x=0, y=0, refreshRate=59.94, currentFormat="XBGR2101010",
              availableModes=["3840x2160@60.00Hz", "3840x2160@59.94Hz"])


def prepare(folder):
    helpers["prepare"](folder)
    for name in ("SettingsChoice", "SettingsTabs", "SettingsSummary", "ActionButton", "DisplaySettings", "Switch"):
        shutil.copy(source / f"Valora{name}.qml", folder)
    (folder / "services").mkdir()
    services = folder / "qs/modules/valora/services"
    for dest in (folder / "services", services):
        shutil.copy(source / "services/MonitorModes.js", dest)
    helpers["singleton"](services, "ValoraUiFeedback", "function play(name) {}")
    helpers["singleton"](services, "ValoraDisplay", """
        property var monitors: [
            { name: "DP-1", screen: { width: 2048, height: 1152 } },
            { name: "HDMI-A-1", screen: { width: 1920, height: 1080 } }
        ]
    """)
    for name, body in (("Motion", "property int standard: 0"),
                       ("Theme", """
                        property color warning: "yellow"
                        property color error: "red"
                        property int spacingLarge: 16
                        property int panelPadding: 14
                        """)):
        path = folder / f"Valora{name}.qml"
        path.write_text(path.read_text().rstrip()[:-1] + body + "\n}")

    service = (source / "services/ValoraMonitorManager.qml").read_text()
    state = service[service.index("    property var monitors:"):service.index("    function dpms(")]
    probe = service[service.index("    function readMonitorOutput"):service.index("    Process {\n        id: monitorProbe")]
    (services / "ValoraMonitorManager.qml").write_text("""
pragma Singleton
import QtQuick
import "MonitorModes.js" as Modes
Item {
    id: root
""" + state + probe + """
    property var commands: []
    property string stored: ""
    QtObject { id: writer; function exec(args) { root.commands = root.commands.concat([args]) } }
    QtObject { id: monitorProbe; function exec(args) {} }
    QtObject { id: profileFile; function setText(data) { root.stored = data } }
    Timer { id: refreshDelay }
    Timer { id: revertTick }
    Component.onCompleted: profilesReady = true
}""")
    with (services / "qmldir").open("a") as out:
        out.write("singleton ValoraMonitorManager 1.0 ValoraMonitorManager.qml\n")
    (folder / "Check.qml").write_text("""
import QtQuick
import "services/MonitorModes.js" as Modes
ValoraDisplaySettings {
    width: 660
    height: 292
    readonly property string requestJson: JSON.stringify(requested)
    readonly property string layoutJson: JSON.stringify(layout)
    function rotateFirst(): string {
        const projected = Modes.arrangement(outputs, "DP-1", Object.assign({}, draft, { transform: 1 }), timing)
        return JSON.stringify(projected)
    }
    readonly property string commands: JSON.stringify(manager.commands)
    readonly property int rateCount: group?.rates.length ?? 0
    function apply() { manager.applyTemporary(requested) }
    function invalid(): bool {
        return !Modes.config({name: "DP-1,disable",mode:"preferred"})
            && !Modes.config({name: "__proto__",mode:"preferred"})
            && !Modes.config({name: "DP-1",mode:"1920x1080@60,auto,1"})
            && !Modes.config({name: "DP-1",mode:"preferred",position:"0x0,1"})
            && !Modes.config({name: "DP-1",mode:"preferred",scale:NaN})
            && !Modes.config({name: "DP-1",mode:"preferred",vrr:4})
            && !Modes.config({name: "DP-1",mode:"preferred",transform:1.5})
    }
}
""")


def key(code):
    QTest.keyClick(view, code)
    QTest.qWait(20)


def request():
    return json.loads(page.property("requestJson"))


def commands():
    return json.loads(page.property("commands"))


def snapshot(*outputs):
    manager.readMonitorOutput(0, json.dumps(outputs))
    QTest.qWait(30)


def finish(reply="ok", status=0):
    manager.finishWrite(status, reply, "")
    QTest.qWait(20)


with tempfile.TemporaryDirectory() as tmp:
    folder = Path(tmp)
    prepare(folder)
    view = QQuickView()
    view.engine().addImportPath(tmp)
    warnings = []
    view.engine().warnings.connect(lambda errors: warnings.extend(e.toString() for e in errors))
    view.setSource(QUrl.fromLocalFile(str(folder / "Check.qml")))
    view.show()
    QTest.qWait(60)
    page = view.rootObject()
    assert page and page.invalid(), warnings
    manager = page.property("manager")
    readout = page.findChild(QQuickItem, "displayReadout")
    assert readout.isVisible() and page.property("readOnly")
    snapshot(first, second)
    assert not readout.isVisible() and not page.property("readOnly")
    assert not warnings, warnings
    assert request()["mode"] == "2560x1440@164.96"
    assert request()["position"] == "-2048x0"
    layout = json.loads(page.property("layoutJson"))
    assert (layout["x"], layout["width"], layout["height"]) == (-2048, 3968, 1152)
    portrait = json.loads(page.rotateFirst())
    assert portrait["items"][0]["width"] == 1152 and portrait["items"][0]["height"] == 2048
    assert portrait["height"] == 2048 and not commands()
    assert not page.property("changed")
    assert page.property("rateCount") == 4  # 60 and 59.94 are distinct.
    page.goTo("resolution")
    QTest.qWait(40)
    key(Qt.Key_Down)
    assert request()["mode"] == "1920x1080@164.96"
    key(Qt.Key_Down)
    assert request()["mode"] == "1280x720@120" and page.property("substituted")
    assert page.property("rateCount") == 2  # 120.00 and 120 are the same.
    key(Qt.Key_Up)
    assert request()["mode"] == "1920x1080@164.96" and not page.property("substituted")
    key(Qt.Key_Up)
    page.goTo("refreshRate")
    QTest.qWait(40)
    key(Qt.Key_Down)
    assert request()["mode"] == "2560x1440@144"
    snapshot(second, first)
    assert page.property("selectedName") == "DP-1" and request()["mode"] == "2560x1440@144"
    page.choose(0)
    assert request()["mode"] == "3840x2160@59.94" and request()["bitdepth"] == 10
    page.choose(1)
    assert request()["mode"] == "2560x1440@144" and not commands()

    # A click starts a test. Neither IPC success nor an old snapshot can save it.
    def item(name):
        return page.findChild(QQuickItem, name)

    def geometry(width, height):
        page.setWidth(width)
        page.setHeight(height)
        QTest.qWait(70)
        form = item("displayForm")
        assert form.height() >= 80, (width, height, form.height())
        for name in ("displayRate", "displayResolution", "displayApply"):
            field = item(name)
            assert field.isVisible() and field.height() >= 30 and field.width() > 96, (name, width, height, field.isVisible(), field.height(), field.width())
            rect = field.mapToScene(QPointF(0, 0))
            assert 0 <= rect.x() < width and 0 <= rect.y() < height, (name, rect)
            assert rect.x() + field.width() <= width and rect.y() + field.height() <= height
            if name != "displayApply":
                assert field.mapToItem(form, QPointF(0, field.height())).y() <= form.height() + 1
        assert form.y() + form.height() <= item("displayApply").mapToScene(QPointF(0, 0)).y()

    for size in [(890, 472), (452, 333), (660, 292)]:
        geometry(*size)
    apply_button = item("displayApply")
    point = apply_button.mapToScene(QPointF(apply_button.width()/2, 15)).toPoint()
    QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, point)
    QTest.qWait(50)
    assert manager.property("pending") and manager.property("revertSeconds") == 15
    assert not apply_button.isEnabled() and not manager.property("pendingVerified")
    manager.confirmTemporary()
    assert not manager.property("stored")
    assert len(commands()) == 1 and 'mode = "2560x1440@144"' in commands()[0][-1]
    finish()
    snapshot(first, second)
    assert not manager.property("pendingVerified") and not apply_button.isEnabled()
    snapshot(dict(first, refreshRate=144), second)
    assert apply_button.isEnabled() and manager.property("pendingVerified")
    manager.confirmTemporary()
    assert not manager.property("pending") and page.property("stored")
    profiles = json.loads(manager.property("stored"))
    assert profiles["monitors"]["DP-1"]["mode"] == "2560x1440@144"
    assert "serial" not in manager.property("stored")
    snapshot(first, second)
    assert len(commands()) == 1, "manual refresh rewrote the monitor"
    manager.setProperty("restoreRequested", True)
    snapshot(first, second)
    assert len(commands()) == 2 and "@144" in commands()[-1][-1]
    finish()

    # Profiles are scoped to a present matching output + supported timing.
    snapshot(second)
    snapshot(dict(first, model="Projector"), second)
    snapshot(dict(first, availableModes=["2560x1440@60Hz"]), second)
    snapshot(dict(first, disabled=True), second)
    snapshot(dict(first, mirrorOf="HDMI-A-1"), second)
    assert len(commands()) == 2
    snapshot(first, second)
    assert len(commands()) == 3 and "@144" in commands()[-1][-1]
    finish()
    snapshot(dict(first, refreshRate=144), second)

    # Close during IPC. Only the original mode may be applied last.
    manager.resetToPreferred("DP-1")
    QTest.qWait(20)
    assert "preferred" in commands()[-1][-1]
    manager.revertTemporary()
    assert not manager.property("pending") and len(commands()) == 4
    finish()
    assert len(commands()) == 5 and "@144" in commands()[-1][-1]
    finish()
    snapshot(dict(first, refreshRate=144), second)
    # A modern compositor can report an error on stdout with a zero exit code.
    manager.resetToPreferred("DP-1")
    QTest.qWait(20)
    finish("invalid monitor config")
    assert manager.property("actionError") and not manager.property("pending")
    assert "@144" in commands()[-1][-1]
    finish()

    # An older hyprctl routes supported timings through keyword monitor.
    snapshot(dict(first, refreshRate=144), second)
    manager.resetToPreferred("DP-1")
    QTest.qWait(20)
    finish("unknown request")
    assert commands()[-1][-3:-1] == ["keyword", "monitor"]
    finish()
    snapshot(dict(first, x=0, scale=1), second)
    manager.confirmTemporary()
    assert not manager.property("pending")
    assert json.loads(manager.property("stored"))["monitors"]["DP-1"]["mode"] == "2560x1440@164.96"
    # Disconnect during preview must not issue a stale command to that port.
    manager.resetToPreferred("DP-1")
    QTest.qWait(20)
    count = len(commands())
    finish()
    snapshot(second)
    assert len(commands()) == count and not manager.property("pending")
    assert page.property("selectedName") == "HDMI-A-1"
    manager.saveCurrent("HDMI-A-1")
    assert json.loads(manager.property("stored"))["monitors"]["HDMI-A-1"]["mode"] == "3840x2160@59.94"
    manager.removeProfile("HDMI-A-1")
    assert list(json.loads(manager.property("stored"))["monitors"]) == ["DP-1"]
    assert len(commands()) == count

    # A compositor returning "ok" while remaining at the wrong refresh rate
    # may not confirm a test or claim that rollback worked.
    manager.resetToPreferred("HDMI-A-1")
    QTest.qWait(20)
    finish()
    for _ in range(8):
        snapshot(dict(second, refreshRate=60))
    assert not manager.property("pending") and manager.property("actionError")
    assert "3840x2160@59.94" in commands()[-1][-1]
    finish()
    for _ in range(6):
        snapshot(dict(second, refreshRate=60))
    assert not manager.property("busy")
    assert "Could not restore" in manager.property("actionError")
    assert list(json.loads(manager.property("stored"))["monitors"]) == ["DP-1"]
    # Losing hyprctl during a restore used to leave busy=true indefinitely.
    manager.resetToPreferred("HDMI-A-1")
    QTest.qWait(20)
    finish()
    manager.readMonitorOutput(1, "not connected")
    assert manager.property("pending") and not page.property("readOnly")
    assert not manager.property("pendingVerified")
    manager.revertTemporary()
    QTest.qWait(20)
    finish()
    count = len(commands())
    for step in range(6):
        manager.readMonitorOutput(1, "not connected")
        QTest.qWait(20)
        assert manager.property("busy") == (step < 5)
        assert page.property("readOnly") and readout.isVisible()
    manager.applySavedProfiles()
    manager.resetToPreferred("HDMI-A-1")
    assert len(commands()) == count
    retry = item("retryDisplays")
    assert retry.isVisible() and retry.isEnabled()
    retry.forceActiveFocus()
    key(Qt.Key_Return)
    assert manager.property("refreshing")
    snapshot(dict(second, refreshRate=60))
    assert not page.property("readOnly") and not manager.property("busy")
    assert not manager.property("errorMessage") and not manager.property("actionError")
    assert not manager.property("verifying") and len(commands()) == count
    snapshot()
    assert not page.property("selectedName")
    assert not warnings, warnings
    view.close()
print("Displays keyboard, layout, fractional timings, confirmation, rollback and hotplug passed")
