#!/usr/bin/env python3
"""Real QML Context/Island/State with synthetic services; no Hyprland required."""
import importlib.util
import os
from pathlib import Path
import shutil
import tempfile

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")

from PySide6.QtCore import QPoint, QUrl, Qt, qInstallMessageHandler
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem
from PySide6.QtTest import QTest

HERE = Path(__file__).resolve().parent
SOURCE = HERE.parent / "modules/valora"
spec = importlib.util.spec_from_file_location("radio_fixture", HERE / "test-control-radios.py")
fixture = importlib.util.module_from_spec(spec)
spec.loader.exec_module(fixture)

CHECK = r"""
import QtQuick
import qs.modules.valora.services

Window {
    id: win
    width: 970; height: 110; visible: true
    property alias island: owning
    property alias remoteIsland: other
    property int previousCalls: ValoraMedia.previousCalls
    property int nextCalls: ValoraMedia.nextCalls
    property bool playing: ValoraMedia.isPlaying
    property bool overlay: ValoraState.mediaOverlayOpen
    property bool focusRunning: ValoraState.focusCounting
    property bool focusPaused: ValoraState.focusPaused
    property int focusSeconds: ValoraState.focusSeconds
    property bool focusClockRunning: ValoraState.focusClock.running
    property string contextMode: ValoraContext.mode

    ValoraContextIsland {
        id: owning
        objectName: "owningIsland"
        x: 8; y: 8
        width: implicitWidth; height: implicitHeight
        searchAttached: ValoraState.launcherReveal > 0
    }
    ValoraContextIsland {
        id: other
        objectName: "otherIsland"
        x: 460; y: 8
        width: implicitWidth; height: implicitHeight
    }

    function playMedia() {
        ValoraMedia.available = true
        ValoraMedia.title = "Fixture track"
        ValoraMedia.artist = "Fixture artist"
    }

    function clearOverlay() { ValoraState.mediaOverlayOpen = false }
    function disableNext() { ValoraMedia.canGoNext = false }
    function showNotification() {
        ValoraNotifications.list = [{ notificationId: 1, isTransient: false, body: "private secret" }]
    }
    function silence() { ValoraNotifications.popupInhibited = true }
    function clearNotifications() {
        ValoraNotifications.list = []
        ValoraNotifications.popupInhibited = false
    }
    function focusToggle() { ValoraState.toggleFocus() }
    function focusAdvance() {
        ValoraState.focusDeadline = Date.now() + 70000
        ValoraState.refreshFocusClock(Date.now())
    }
    function focusExpire() {
        ValoraState.refreshFocusClock(ValoraState.focusDeadline)
    }
    function searchOpen() { ValoraState.launcherReveal = 1 }
    function searchClose() { ValoraState.launcherReveal = 0 }
    function recording(value) { ValoraRecorder.recording = value; ValoraRecorder.ownedRecording = value }
    function camera(value) { ValoraPrivacy.cameraActive = value }
    function narrow() { owning.densityMode = "compact" }
    function full() { owning.densityMode = "full" }
    function motion(value) { ValoraMotion.transformMotionEnabled = value }
    function hideMotion() { owning.hostActive = false }
}
"""


def append(folder, name, body):
    path = folder / f"{name}.qml"
    text = path.read_text()
    path.write_text(text.rstrip()[:-1] + body + "\n}\n")


def prepare(folder):
    fixture.prepare(folder)
    services = folder / "qs/modules/valora/services"
    config = services.parent / "config"
    for name in ("ContextIsland", "Context", "State", "SurfaceRegistry"):
        shutil.copy(SOURCE / f"Valora{name}.qml", folder)
    with (folder / "qmldir").open("a") as out:
        for name in ("Context", "State", "SurfaceRegistry"):
            out.write(f"singleton Valora{name} 1.0 Valora{name}.qml\n")
    append(config, "ValoraConfig", 'property string barStylePreset: "mosaic"')
    append(folder, "ValoraMotion", "property int shortDuration: 100; property int standard: 180")
    append(folder, "ValoraTheme", """
        property int radiusHero: 22
        property int islandHeight: 40
        property int typeMicro: 9
        function contextColor(mode, tone, scene) { return mode === "recording" ? "#ff6633" : "#aaaaee" }
    """)
    append(services, "ValoraNetwork", 'property string materialSymbol: "wifi"')
    append(services, "ValoraBluetooth", "signal powerApplied(bool enabled)")
    append(services, "ValoraPerformance", "signal gameModeApplied(bool enabled)")
    fixture.singleton(folder / "Quickshell/Wayland", "ToplevelManager", "property var activeToplevel: null")
    fixture.singleton(folder, "ValoraUiFeedback", "function play(value) {}")
    fixture.singleton(folder, "ValoraScenes", """
        property string activeSceneId: "balanced"
        property bool autoSceneActive: false
        property string autoSourceAppId: ""
        property var activeRule: null
        function describe(id) { return {icon: "circle"} }
        function policySummary(id) { return "" }
        signal sceneActivated(string sceneId, string source)
        signal policyApplied(string sceneId)
    """)
    fixture.singleton(services, "ValoraRecorder", """
        property bool ownedRecording: false
        property bool recording: false
        property bool externalRecording: false
        property bool stopping: false
        property bool captureSound: false
        property string elapsedText: "00:00"
        property int elapsedSeconds: 0
        function stop() { recording = false; ownedRecording = false }
    """)
    fixture.singleton(services, "ValoraPrivacy", """
        property bool recordingActive: false
        property bool microphoneActive: false
        property bool cameraActive: false
        property bool unclassifiedVideoCaptureActive: false
        property string recordingApp: ""
        property string cameraApp: ""
        property string microphoneApp: ""
    """)
    fixture.singleton(services, "ValoraNotifications", """
        property bool popupInhibited: false
        property bool silent: false
        property var list: []
        property int readThrough: 0
        readonly property int unread: list.length
        readonly property var popupList: list
    """)
    fixture.singleton(services, "ValoraAudio", """
        property bool ready: false
        property real volume: 0
        property bool muted: false
        property bool microphoneReady: false
        property real microphoneVolume: 0
        property bool microphoneMuted: false
        property string sinkName: ""
        property string sourceName: ""
    """)
    fixture.singleton(services, "ValoraEasyEffects", "signal activeApplied(bool enabled)")
    fixture.singleton(services, "ValoraIdle", "property bool inhibit: false")
    fixture.singleton(services, "ValoraDisplay", "property bool temperatureActive: false")
    fixture.singleton(services, "ValoraSearch", """
        property var modes: [{label:"Apps"},{label:"Actions"}]
        property int modeIndex: 0
    """)
    fixture.singleton(services, "ValoraMedia", """
        property bool available: false
        property bool isPlaying: true
        property string title: ""
        property string artist: ""
        property string artUrl: ""
        property real length: 60
        property real progress: 0.25
        property bool canTogglePlaying: true
        property bool canGoNext: true
        property bool canGoPrevious: true
        property int previousCalls: 0
        property int nextCalls: 0
        function previous() { if (canGoPrevious) previousCalls++ }
        function next() { if (canGoNext) nextCalls++ }
        function togglePlaying() { if (canTogglePlaying) isPlaying = !isPlaying }
    """)
    (folder / "Check.qml").write_text(CHECK)


def run(folder):
    app = QGuiApplication([])
    warnings = []
    qInstallMessageHandler(lambda level, context, message: warnings.append(message))
    prepare(folder)
    engine = QQmlApplicationEngine()
    engine.addImportPath(str(folder))
    engine.load(QUrl.fromLocalFile(str(folder / "Check.qml")))
    assert engine.rootObjects(), "\n".join(warnings)
    win = engine.rootObjects()[0]
    owning = win.findChild(QQuickItem, "owningIsland")
    other = win.findChild(QQuickItem, "otherIsland")
    assert owning and other

    def prop(name):
        return win.property(name)

    def verify_mode(expected, remote=None):
        QTest.qWait(20)
        assert owning.property("displayMode") == expected, (expected, owning.property("displayMode"))
        assert other.property("displayMode") == (remote or expected)

    def click(name):
        item = owning.findChild(QQuickItem, name)
        assert item and item.isVisible() and item.width() > 0
        point = item.mapToScene(item.boundingRect().center())
        QTest.mouseClick(win, Qt.LeftButton, Qt.NoModifier, QPoint(round(point.x()), round(point.y())))
        QTest.qWait(20)

    verify_mode("idle")
    assert owning.property("implicitWidth") == 42
    win.playMedia()
    verify_mode("media")
    assert owning.property("implicitWidth") >= 320
    click("islandPrevious")
    click("islandPlayback")
    click("islandNext")
    assert prop("previousCalls") == 1 and prop("nextCalls") == 1 and not prop("playing")
    win.disableNext()
    click("islandNext")
    assert prop("nextCalls") == 1
    click("islandMediaBody")
    assert prop("overlay")
    verify_mode("idle")
    win.clearOverlay()
    verify_mode("media")

    win.showNotification()
    verify_mode("notification")
    assert "private" not in owning.property("displayDetail")
    assert "1" in owning.property("displayDetail")
    win.silence()
    verify_mode("media")
    win.clearNotifications()

    win.focusToggle()
    verify_mode("timer")
    assert prop("focusRunning") and prop("focusClockRunning")
    win.focusAdvance()
    assert prop("focusSeconds") == 70 and owning.property("displayTitle") == "01:10"
    click("islandFocusToggle")
    assert prop("focusPaused") and not prop("focusClockRunning") and prop("focusSeconds") == 70
    verify_mode("timer")
    click("islandFocusToggle")
    assert prop("focusRunning") and prop("focusSeconds") == 70
    click("islandFocusReset")
    verify_mode("media")
    assert not prop("focusClockRunning") and prop("focusSeconds") == 1500
    win.focusToggle()
    win.focusExpire()
    verify_mode("media")
    assert not prop("focusClockRunning") and prop("focusSeconds") == 1500

    win.searchOpen()
    verify_mode("search", "media")
    win.recording(True)
    verify_mode("recording")
    win.recording(False)
    verify_mode("search", "media")
    win.camera(True)
    verify_mode("privacy")
    win.camera(False)
    win.searchClose()
    verify_mode("media")
    win.narrow()
    QTest.qWait(30)
    assert not owning.findChild(QQuickItem, "islandPrevious").isVisible()
    click("islandPlayback")
    assert prop("playing")

    win.full()
    win.motion(True)
    win.searchOpen()
    QTest.qWait(25)
    assert owning.property("contentReveal") > 0
    win.recording(True)
    QTest.qWait(20)
    assert owning.property("contentReveal") == 1
    win.recording(False)
    win.hideMotion()
    QTest.qWait(30)
    assert owning.property("contentReveal") == 1
    assert not owning.property("morphMotionAllowed")

    problems = [m for m in warnings if "file:" in m and any(e in m for e in
        ("ReferenceError", "TypeError", "Binding loop", "Cannot assign", "is not a type", "non-existent"))]
    assert not problems, "\n".join(problems)
    print("Context Island actual QML: media transport, timer, notification privacy, search handoff, priority, compact and motion checks passed")
    qInstallMessageHandler(None)
    engine.deleteLater()
    app.processEvents()


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as directory:
        run(Path(directory))
