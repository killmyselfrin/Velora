"""Offscreen Control Center composition test using the real QML coordinator.

Only the Wayland host and hardware services are replaced with fixtures. The
actual root, section strip, state, geometry and panel chrome run unchanged.
"""
import os
from pathlib import Path
import re
import runpy
import shutil
import tempfile

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
from PySide6.QtCore import QPointF, Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem
from PySide6.QtTest import QTest

fixtures = runpy.run_path(str(Path(__file__).with_name("test-control-radios.py")))
prepare_chrome = runpy.run_path(str(Path(__file__).with_name("test-system-panel.py")))["prepare_chrome"]
source = fixtures["SOURCE"]
singleton = fixtures["singleton"]


def extend(file, additions):
    file.write_text(file.read_text().rstrip()[:-1] + additions + "\n}\n")


def component(folder, name, contents):
    (folder / f"{name}.qml").write_text("import QtQuick\nItem {\n" + contents + "\n}\n")


app = QGuiApplication([])
engine = QQmlApplicationEngine()
warnings = []
engine.warnings.connect(lambda items: warnings.extend(w.toString() for w in items))
with tempfile.TemporaryDirectory() as tmp:
    folder = Path(tmp)
    fixtures["prepare"](folder)
    prepare_chrome(folder)
    for name in ("State", "SurfaceRegistry", "TimeSource", "FocusReveal"):
        shutil.copy(source / f"Valora{name}.qml", folder)
    with (folder / "qmldir").open("a") as out:
        for name in ("State", "SurfaceRegistry"):
            out.write(f"singleton Valora{name} 1.0 Valora{name}.qml\n")
    # Replace only the layer-shell window boundary. Keep geometry, state
    # changes, all layout decisions, event routing and section navigation.
    raw = (source / "ValoraControlCenter.qml").read_text()
    raw = re.sub(r"^import Quickshell.*\n", "", raw, flags=re.M)
    raw = raw.replace("Scope {", "Item {", 1).replace("PanelWindow {", "Item {", 1)
    raw = raw.replace("        screen: root.focusedScreen", "        property var screen: root.focusedScreen")
    raw = raw.replace("        exclusiveZone: 0\n", "").replace(
        "        exclusionMode: root.attached ? ExclusionMode.Ignore : ExclusionMode.Normal\n", "")
    raw = re.sub(r"        mask: Region \{.*?\n        \}\n", "", raw, count=1, flags=re.S)
    raw = raw.replace('        color: "transparent"\n', "", 1)
    raw = re.sub(r"        WlrLayershell.namespace:.*?WlrKeyboardFocus.None\n", "", raw, count=1, flags=re.S)
    raw = re.sub(r"        anchors \{.*?\n        margins \{.*?\n        \}\n", """
        x: root.dockPlacement.right ? root.screenWidth - width - root.dockPlacement.rightMargin : root.dockPlacement.leftMargin
        y: root.dockPlacement.bottom ? root.screenHeight - height - root.dockPlacement.bottomMargin : root.dockPlacement.topMargin
        objectName: "layer"
""", raw, count=1, flags=re.S)
    (folder/"ValoraControlCenter.qml").write_text(raw)
    config = folder/"qs/modules/valora/config"
    extend(config/"ValoraConfig.qml", """
        property string profileDisplayName: "Profile"
        property string profileAvatarPath: ""
        property bool barVertical: false
        property bool barRight: false
        property bool barBottom: false
        property int barHeight: 40
    """)
    services = folder/"qs/modules/valora/services"
    for name in ("Network", "Bluetooth", "Performance"):
        extend(services/f"Valora{name}.qml", "function refresh() {}")
    extend(folder/"ValoraMotion.qml", """
        property bool conserving: false
        property int panelHoldDuration: 50
    """)
    extend(folder/"ValoraTheme.qml", "property int spacingLarge: 14")
    singleton(folder, "Quickshell", """
        property var screens: [{name:"DP-1",width:1280,height:720},{name:"DP-2",width:853,height:480}]
    """)
    singleton(folder, "Hyprland", 'property var focusedMonitor: ({name:"DP-1"})')
    singleton(folder, "ValoraFocusGrab", """
        signal dismissed()
        function addDismissable(win) {}
        function removeDismissable(win) {}
    """)
    singleton(folder, "ValoraLocale", 'property string language: "en_US"')
    singleton(folder, "ValoraPaths", 'function fileUrl(path) { return path }')
    singleton(services, "ValoraSystemInfo", 'property string username: "test"; property string hostname: "machine"')
    singleton(services, "ValoraPrivacy", 'property bool recordingActive: false; property bool cameraActive: false; property bool microphoneActive: false')
    singleton(services, "ValoraSessionWarnings", 'property bool packageManagerRunning: false; property bool downloadRunning: false; function refresh() {}')
    singleton(services, "ValoraAudio", 'function refresh() {}')
    singleton(services, "ValoraUiFeedback", "function play(key) {}")
    singleton(services, "ValoraEasyEffects", 'function refresh() {}')
    singleton(services, "ValoraWeather", 'property bool available: false; property string temperature: ""')
    singleton(services, "ValoraScenes", 'property bool autoSceneActive: false')
    singleton(services, "ValoraNotifications", 'property int unread: 2')
    singleton(services, "ValoraRecorder", """
        property bool ownedRecording: false
        property bool busy: false
        property string elapsedText: ""
        function stop() {}
        function startRegion(enabled) {}
    """)
    singleton(services, "ValoraSession", """
        function lock() {}
        function reloadDesktop() {}
    """)
    singleton(services, "ValoraMedia", """
        property bool available: true
        property bool isPlaying: false
        property bool canGoPrevious: true
        property bool canTogglePlaying: true
        property bool canGoNext: true
        property bool canSeek: true
        property real length: 60
        property real position: 15
        property real progress: 0.25
        property url artUrl: ""
        property string playerName: "Fixture"
        property string title: "Native media route"
        property string artist: "Fixture artist"
        property int toggles: 0
        function formatTime(s) { return String(s) }
        function togglePlaying() { toggles++; isPlaying = !isPlaying }
        function seekRatio(ratio) {}
        function previous() {}
        function next() {}
    """)
    component(folder, "ValoraGlassBackdrop", """
        property bool transientPanel
        property bool transientSand
        property string outputName
        property size viewport
        property point offset
        property real paneRadius
        property vector4d paneCorners
        property vector4d paneJoins
        property bool ready: false
        property bool fallback: false
    """)
    component(folder, "ValoraSceneSwitcher", 'implicitHeight: 32')
    component(folder, "ValoraPowerStrip", """
        implicitHeight: 50
        property int pending: -1
        property bool warning: false
        signal execute(string key)
        function focusActions() {}
        function cancel() { pending = -1 }
    """)
    component(folder, "ValoraQuickControls", """
        objectName: "quick"
        implicitHeight: 180
        property var sceneControls
        property var screen
        property int tileColumns
        property bool drawer
        property bool condensed
        property bool showTileLabels
        property string pickerMode: ""
        readonly property bool pickerOpen: pickerMode !== ""
    """)
    component(folder, "ValoraControlCenterMediaCard", """
        objectName: "media"
        property bool compact: false
        implicitHeight: compact ? 54 : 110
        property bool mediaAvailable
        property bool playing
        property bool canGoPrevious
        property bool canTogglePlaying
        property bool canGoNext
        property bool hasDuration
        property bool canSeek
        property real progress
        property url artUrl
        property string playerName
        property string title
        property string subtitle
        property string elapsedText
        property string totalText
        signal openRequested()
        signal seekRequested(real ratio)
        signal previousRequested()
        signal togglePlayingRequested()
        signal nextRequested()
    """)
    component(folder, "ValoraControlCenterActionDock", """
        objectName: "actions"
        implicitHeight: 150
        property bool recording
        property string elapsed
        signal screenshotRequested()
        signal recordingRequested()
        signal translatorRequested()
        signal oskRequested()
        signal wallpaperRequested()
        signal clipboardRequested()
    """)
    component(folder, "ValoraNotificationCenter", 'objectName: "activity"; implicitHeight: 200')
    component(folder, "ValoraControlCenterFooter", """
        implicitHeight: 32
        property bool privacyActive
        property string systemIdentity
        signal reloadRequested()
        signal closeRequested()
    """)
    # No image assets or real services are needed for this layout fixture.
    (folder/"Check.qml").write_text("""
import QtQuick
import qs.modules.valora.config
import qs.modules.valora.services
Window {
    id: win
    visible: true
    width: 1280
    height: 720
    color: "#222"
    ValoraControlCenter { id: center; objectName: "center"; anchors.fill: parent }
    function openMedia() {
        ValoraState.showControlCenter("DP-2",
            {edge:"top", center:620, clearance:42, module:"context"}, "media")
    }
    function changeOutput() { Hyprland.focusedMonitor = {name:"DP-1"} }
    function setPlayer(active: bool) { ValoraMedia.available = active }
    function playing() { return ValoraMedia.isPlaying }
    function removeOutput() { Quickshell.screens = [{name:"DP-1", width:1280,height:720}] }
    function lock() { ValoraState.screenLocked = true }
    function reopen() {
        ValoraState.screenLocked = false
        ValoraState.setPrimaryOpen("controlCenter", true)
    }
}
""")
    engine.addImportPath(str(folder))
    engine.load(str(folder/"Check.qml"))
    if not engine.rootObjects():
        raise SystemExit(1)
    win = engine.rootObjects()[0]
    center = win.findChild(QQuickItem, "center")
    layer = win.findChild(QQuickItem, "layer")
    quick = win.findChild(QQuickItem, "quick")
    media = win.findChild(QQuickItem, "media")
    activity = win.findChild(QQuickItem, "activity")
    actions = win.findChild(QQuickItem, "actions")

    def item(name, parent=None):
        parent = center if parent is None else parent
        if parent.objectName() == name:
            return parent
        for child in parent.childItems():
            match = item(name, child)
            if match is not None:
                return match
        return None

    def click(obj):
        pt = obj.mapToScene(QPointF(obj.width()/2, obj.height()/2)).toPoint()
        QTest.mouseClick(win, Qt.LeftButton, Qt.NoModifier, pt)
        QTest.qWait(120)

    win.openMedia()
    QTest.qWait(150)
    assert center.property("screenWidth") == 853 and layer.property("visible")
    assert layer.x() + layer.width() <= 853 and layer.y() == 44
    assert media.property("visible") and actions.property("visible")
    assert not quick.property("visible") and not activity.property("visible")
    media.togglePlayingRequested.emit()
    assert win.playing(), "media section did not reach actual runtime signal route"

    click(item("controlCenterSection-activity"))
    assert activity.property("visible") and not media.property("visible") and not quick.property("visible")
    QTest.keyClick(win, Qt.Key_Left)
    QTest.qWait(80)
    assert media.property("visible") and not activity.property("visible")
    click(item("controlCenterSection-controls"))
    assert quick.isVisible() and not activity.isVisible() and not actions.isVisible()
    assert media.isVisible() and media.property("compact")
    media.togglePlayingRequested.emit()
    assert not win.playing(), "mini player did not use the same media route"
    win.setPlayer(False)
    QTest.qWait(80)
    assert quick.isVisible() and not media.isVisible() and not actions.isVisible()
    win.setPlayer(True)
    QTest.qWait(80)
    assert media.isVisible() and media.property("compact")
    win.changeOutput()
    QTest.qWait(80)
    assert center.property("screenWidth") == 853, "focused monitor stole bar-owned drawer"
    click(item("controlCenterLayout"))
    assert quick.property("visible") and activity.property("visible") and media.property("visible")
    assert actions.isVisible() and not media.property("compact")
    win.removeOutput()
    QTest.qWait(120)
    assert not layer.property("visible"), "drawer remained mapped after invoking output disappeared"
    win.reopen()
    QTest.qWait(120)
    assert layer.property("visible") and center.property("screenWidth") == 1280
    win.lock()
    QTest.qWait(80)
    assert not layer.property("visible"), "lock did not immediately hide Control Center"
    if warnings:
        raise AssertionError("\n".join(warnings))
    print("Control Center bar-origin, section navigation, signal route and lock/hotplug checks passed")
