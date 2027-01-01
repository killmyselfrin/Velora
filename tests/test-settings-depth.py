"""Exercise the Settings reveal and its one-frame permission boundary in Qt Quick."""
import os
from pathlib import Path
import runpy
import shutil
import tempfile
import time

os.environ.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickItem, QQuickView
from PySide6.QtTest import QTest

app = QGuiApplication([])
fixture = runpy.run_path(str(Path(__file__).with_name("test-control-radios.py")))
source = fixture["SOURCE"]
single = fixture["singleton"]


def extend(file, properties):
    file.write_text(file.read_text().rstrip()[:-1] + properties + "\n}")


def wait_for(predicate):
    until = time.monotonic() + 3
    while not predicate():
        assert time.monotonic() < until, (warnings, page.property("stateSummary"))
        QTest.qWait(8)


with tempfile.TemporaryDirectory() as tmp:
    folder = Path(tmp)
    fixture["prepare"](folder)
    module = folder / "qs/modules/valora"
    extend(folder / "ValoraTheme.qml", "property int radiusHero: 12")
    extend(folder / "ValoraMotion.qml", """
        property int relaxed: 90
        property bool conserving: false
    """)
    extend(module / "config/ValoraConfig.qml", """
        property bool ready: true
        function wallpaperPathForScreen(name) { return name + ".jpg" }
    """)
    single(module / "config", "ValoraPaths", """
        property string defaultWallpaperPath: ""
        function fileUrl(path) { return "" }
    """)
    single(module / "services", "ValoraWallpapers", "function isVideo(path) { return false }")
    single(folder, "ValoraState", "property bool screenLocked: false; property bool authenticating: false")
    single(folder, "ValoraContext", "property bool recording: false")
    single(folder, "Probe", """
        property bool accelerated: true
        property int captures: 0
        property bool deliver: false
        property string outputName: ""
    """)
    # Drive the actual production state machine. Only the compositor and
    # graphics backend are simulated. No capture is attempted by this test.
    depth = (source / "ValoraSettingsDepth.qml").read_text()
    (folder / "ValoraSettingsDepth.qml").write_text(
        depth.replace("import Quickshell.Wayland\n", "")
        .replace("GraphicsInfo.api !== GraphicsInfo.Software", "Probe.accelerated"))
    (folder / "shaders").mkdir()
    shutil.copy(source / "shaders/settings-depth.frag.qsb", folder / "shaders")
    for name in ("ValoraSettingsOpening.qml", "ValoraDesktopVelaWidget.qml"):
        shutil.copy(source / name, folder)
    (folder / "ScreencopyView.qml").write_text("""
import QtQuick
Item {
    property var captureSource
    property bool live: true
    property bool paintCursor: true
    property bool hasContent: false
    Component.onCompleted: {
        if (live || paintCursor) throw Error("not a cursor-free still")
        Probe.captures++
        Probe.outputName = captureSource.name
        if (Probe.deliver) Qt.callLater(() => hasContent = true)
    }
}
""")
    (folder / "Check.qml").write_text("""
import QtQuick
import qs.modules.valora.config
import qs.modules.valora.services

ValoraSettingsDepth {
    width: 580; height: 340
    output: ({name: display})
    opened: requested && !ValoraState.screenLocked
    contentReady: false
    property bool requested: false
    property string display: "DP-1"
    property string preference: "desktop"
    property bool animate: true
    property bool held: !!requestedOutput
    property int captures: Probe.captures
    property string lastDisplay: Probe.outputName
    property string stateSummary: [opened, started, waiting, held, distance, reveal, captures].join(",")
    property bool recorded: false
    property bool locked: false
    property bool authenticating: false
    property bool available: true
    property bool game: false
    property bool deliver: true
    property bool hardware: true
    property bool lowPower: false
    // Completing an incubating Loader synchronously sets contentReady on
    // the same stack that evaluates the asynchronous property.
    property bool finishOnDeadline: false
    onDeferLoadingChanged: if (finishOnDeadline && !deferLoading) contentReady = true
    Component.onCompleted: {
        ValoraConfig.style = Qt.binding(() => ({settingsTransition: preference}))
        ValoraConfig.ready = Qt.binding(() => available)
        ValoraMotion.panelMotionEnabled = Qt.binding(() => animate)
        ValoraMotion.conserving = Qt.binding(() => lowPower)
        ValoraContext.recording = Qt.binding(() => recorded)
        ValoraState.screenLocked = Qt.binding(() => locked)
        ValoraState.authenticating = Qt.binding(() => authenticating)
        ValoraPerformance.gameModeActive = Qt.binding(() => game)
        Probe.deliver = Qt.binding(() => deliver)
        Probe.accelerated = Qt.binding(() => hardware)
    }
}
""")
    # Exercise the actual animated mark at deterministic points on its arc.
    # Its endpoint follows the sidebar, even after a drag or a width change.
    (folder / "Landing.qml").write_text("""
import QtQuick
Item {
    id: screen
    width: 1280; height: 720
    property real phase: 0
    property int drag: 0
    property bool ready: false
    property bool animate: true
    Item {
        x: 30 + screen.drag; y: 42
        scale: 0.91 + 0.09 * screen.phase
        width: screen.width - 60
        height: screen.height - 84
        Item {
            id: sidebar
            width: parent.width >= 900 ? 252 : 62
            height: parent.height
            Item {
                id: logo
                width: 26; height: 26
                x: sidebar.width >= 200 ? 22 : (sidebar.width - width) / 2
                y: 60
            }
        }
        Item {
            id: body
            x: sidebar.width + 12; width: parent.width - x; height: parent.height
        }
    }
    ValoraSettingsOpening {
        anchors.fill: parent
        leftPanel: sidebar
        rightPanel: body
        mark: screen.ready ? logo : null
        travel: 1
        progress: screen.phase
        moving: screen.animate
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
    get = page.property

    def change(**values):
        for name, value in values.items():
            assert page.setProperty(name, value), name

    def close():
        change(requested=False)
        assert not get("held") and not get("showingLoader") and not get("cacheWallpaper")
        wait_for(lambda: get("distance") == get("reveal") == 0)

    change(requested=True)
    wait_for(lambda: get("started"))
    assert get("held") and get("captures") == 1 and get("lastDisplay") == "DP-1"
    assert not get("cacheWallpaper")
    wait_for(lambda: get("distance") == 1)
    assert not get("held") and get("cacheWallpaper") and get("showingLoader") and not get("revealed")
    assert not get("deferLoading")
    change(contentReady=True)
    wait_for(lambda: get("reveal") == 1)
    change(visible=False)
    assert not get("cacheWallpaper")
    change(visible=True)
    assert get("cacheWallpaper") and not get("held")
    # Switching tabs must not replay the desktop or request another frame.
    change(contentReady=False, display="HDMI-A-1")
    assert get("path") == "HDMI-A-1.jpg" and get("reveal") == 1 and not get("showingLoader")
    change(contentReady=True)
    assert get("captures") == 1
    close()

    # No frame returned. Opening still finishes and there is no retry.
    change(deliver=False, requested=True)
    wait_for(lambda: get("reveal") == 1)
    assert not get("held") and get("captures") == 2 and get("lastDisplay") == "HDMI-A-1"
    close()
    change(deliver=True, requested=True)
    wait_for(lambda: get("started"))
    assert get("held")
    change(display="DP-3")
    assert not get("held")
    close()
    change(requested=True)
    wait_for(lambda: get("started"))
    change(recorded=True)
    assert not get("held")
    change(recorded=False, locked=True)
    assert not get("held") and not get("opened")
    close()
    change(locked=False)
    change(finishOnDeadline=True, contentReady=False, requested=True)
    wait_for(lambda: get("reveal") == 1)
    assert get("contentReady") and not get("deferLoading")
    close()
    change(finishOnDeadline=False, requested=True)
    wait_for(lambda: get("started"))
    assert get("held")
    # Dropping into game mode mid-flight must discard the compositor still
    # and display the ready controls immediately, even inside a Behavior.
    change(game=True)
    assert not get("held") and not get("showingLoader")
    assert get("distance") == get("reveal") == 1
    close()
    change(game=False)
    count = get("captures")
    for option, value in (("animate", False), ("hardware", False), ("lowPower", True),
                          ("game", True), ("recorded", True), ("available", False), ("authenticating", True),
                          ("preference", "wallpaper"), ("preference", "off")):
        previous = get(option)
        change(**{option: value}, requested=True)
        wait_for(lambda: get("started"))
        if not get("motion"):
            assert get("reveal") == 1 and not get("showingLoader") and not get("deferLoading"), option
        wait_for(lambda: get("reveal") == 1)
        assert not get("held") and get("captures") == count, option
        assert get("cacheWallpaper") == get("accelerated"), option
        close()
        change(**{option: previous})
    assert not warnings, warnings
    view.close()

    view.setSource(QUrl.fromLocalFile(str(folder / "Landing.qml")))
    view.show()
    QTest.qWait(20)
    page = view.rootObject()
    assert page, warnings
    mark = page.findChild(QQuickItem, "settingsArrival")

    def center():
        app.processEvents()
        return (round(mark.x() + mark.width() / 2), round(mark.y() + mark.height() / 2))

    assert center() == (640, 342) and not mark.isEnabled()
    change(ready=True, phase=0.48)
    halfway = center()
    assert halfway[0] in range(345, 380) and halfway[1] < 170 and mark.property("airborne"), halfway
    change(drag=17, phase=1)
    assert center() == (82, 115) and not mark.property("airborne"), center()
    change(width=600, height=480, phase=0)
    assert center() == (300, 222)
    change(phase=1)
    assert center() == (78, 115), center()
    change(animate=False, ready=False, phase=0)
    assert not mark.property("flutter") and not mark.property("animating")
    assert not warnings, warnings
    view.close()

print("Settings opening, measured landing, one-frame lifetime, hotplug, slow pages and private fallbacks passed")
