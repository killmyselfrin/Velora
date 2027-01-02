"""Exercise the actual drawer tiles, notification layout and nested focus reveal."""
import os
from pathlib import Path
import runpy
import shutil
import tempfile

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest

fixtures = runpy.run_path(str(Path(__file__).with_name("test-control-radios.py")))
source = fixtures["SOURCE"]
singleton = fixtures["singleton"]
control = (source / "ValoraControlCenter.qml").read_text()
start = control.index("ValoraFocusReveal {")
focus = control[start:control.index("Controls.ScrollBar.vertical:", start)]

CHECK = """
import QtQuick
import qs.modules.valora.config
import qs.modules.valora.services

Window {
    id: root
    width: 500; height: 600
    visible: true
    readonly property int gap: 6
    function descendants(node) {
        let all = []
        for (const child of node.children)
            all = all.concat(child, descendants(child))
        return all
    }
    function tiles() {
        return descendants(quick).filter(child => child instanceof ValoraQuickControlTile)
            .sort((a,b) => a.y - b.y || a.x - b.x)
            .map(t => [t.tileId, t.iconOnly, t.x, t.y, t.width])
    }
    function sliders() {
        return descendants(quick).filter(child => child instanceof ValoraSlider && child.visible)
            .map(t => [t.width, t.children[0].height])
    }
    function devices(display, output, input) {
        ValoraConfig.quickSliderMic = true
        ValoraDisplay.backlight = display
        ValoraAudio.volume = 0
        ValoraAudio.ready = output
        ValoraAudio.microphoneReady = input
    }
    function unavailable() {
        return descendants(quick).filter(child => child instanceof Text && child.visible
            && ["Brightness unavailable", "No output device", "No input device"].includes(child.text))
            .map(child => child.text)
    }
    function change(order, w, labels) {
        quick.width = w
        quick.showTileLabels = labels
        ValoraConfig.quickControlTiles = Array.from(order)
    }
    ValoraQuickControls {
        id: quick
        width: 480; drawer: true
    }

    Flickable {
        id: panelScroll
        x: 0; y: 380; width: 480; height: 150; contentHeight: 320
        clip: true
        FOCUS_HANDLER
        ValoraNotificationCenter {
            id: notifications
            width: parent.width; height: 116; y: 180
        }
    }
    function fill(scale) {
        ValoraConfig.style = { notificationScale: scale }
        ValoraNotifications.list = [
            { appName: "Files", summary: "Done", body: "A long message ".repeat(20),
              actions: [{identifier: "open", text: "Open folder ".repeat(10)}] },
            { appName: "Valora", summary: "Saved", body: "Sent", actions: [] }
        ]
    }
    function empty() {
        ValoraNotifications.list = []
        ValoraMotion.panelEnterDuration = 110
        ValoraMotion.transformMotionEnabled = true
    }
    function velaMoving() {
        const vela = descendants(notifications).find(c => c instanceof ValoraDesktopVelaWidget)
        return vela && vela.visible && vela.animating
    }
    function focusAction() {
        const action = descendants(notifications).find(c => c.modelData?.identifier === "open")
        action.forceActiveFocus(Qt.TabFocusReason)
    }
    function verify() {
        const item = activeFocusItem
        if (item?.modelData?.identifier !== "open") return false
        let viewports = 0
        for (let ancestor = item.parent; ancestor; ancestor = ancestor.parent) {
            if (ancestor instanceof Flickable || ancestor instanceof ValoraNotificationCard) {
                const y = item.mapToItem(ancestor,0,0).y
                if (y < -1 || y + item.height > ancestor.height + 1) return false
                viewports++
            }
        }
        return viewports === 3 && panelScroll.contentY > 0
    }
}
"""

app = QGuiApplication([])
engine = QQmlApplicationEngine()
warnings = []
engine.warnings.connect(lambda items: warnings.extend(w.toString() for w in items))
with tempfile.TemporaryDirectory() as tmp:
    folder = Path(tmp)
    fixtures["prepare"](folder)
    for name in ("FocusReveal", "QuickControls", "SceneSwitcher", "Slider", "ActionButton", "NotificationCard", "NotificationCenter"):
        shutil.copy(source / f"Valora{name}.qml", folder)
    (folder / "ValoraDevicePicker.qml").write_text("""
        import QtQuick
        Item { property string mode; signal passwordRequested(); signal modeRequested(string mode); signal closeRequested() }
    """)
    (folder / "ValoraAdaptiveIcon.qml").write_text("""
        import QtQuick
        Item { property string iconSource; property int iconSize; property color fallbackColor }
    """)
    theme = folder / "ValoraTheme.qml"
    theme.write_text(theme.read_text().rstrip()[:-1] + """
        property int radiusHero: 20
        property int typeMicro: 9
        property color surfaceContainerLow: "gray"
        property color divider: "gray"
    }""")
    services = folder / "qs/modules/valora/services"
    singleton(services, "ValoraScenes", """
        property bool autoSceneActive: false
        property bool autoSwitchEnabled: true
        property string activeSceneId: "balanced"
    """)
    singleton(services, "ValoraNotifications", """
        property int unread: 2
        property var list: []
        property bool focusActive: false
        property bool silent: false
    """)
    singleton(services, "ValoraDisplay", """
        property bool backlight: true
        function getMonitorForScreen(s) { return backlight ? { ready:true, brightness:0.5, name:"Panel" } : null }
        function compositeValue(s) { return 0.5 }
        property real gamma: 100
        property bool temperatureActive: false
        property int activeKelvin: 0
        property bool nightLightAvailable: true
        property bool temperatureBusy: false
        property string temperatureError: ""
    """)
    singleton(services, "ValoraAudio", """
        property bool ready: true
        property bool microphoneReady: true
        property var outputDevices: []
        property var inputDevices: []
        property string volumeIcon: ready ? "volume_up" : "volume_off"
        property string volumePercent: ready ? Math.round(volume * 100) + "%" : "—"
        property bool muted: false
        property real volume: 0.6
        property real microphoneVolume: 0.2
        property bool microphoneMuted: false
        property string sinkName: "Speaker"
        property string sourceName: "Microphone"
    """)
    singleton(services, "ValoraIdle", "property bool inhibit: false")
    singleton(services, "ValoraEasyEffects", """
        property bool available: false
        property bool active: false
        property bool busy: false
        property string lastError: ""
    """)
    (folder / "Check.qml").write_text(CHECK.replace("FOCUS_HANDLER", focus))
    engine.addImportPath(tmp)
    engine.load(str(folder / "Check.qml"))
    win = engine.rootObjects()[0]
    QTest.qWait(120)
    standard = ["network", "bluetooth", "nightLight", "gameMode", "keepAwake", "easyEffects"]
    for order, width, labels, compact in [
        (standard, 480, True, 4), (standard[1::-1] + standard[2:5], 390, True, 3),
        (standard[2:] + standard[:2], 440, True, 0), (standard[1:], 440, True, 0),
        (standard, 480, False, 6), (standard, 318, True, 6),
    ]:
        win.change(order, width, labels)
        QTest.qWait(60)
        tiles = win.tiles().toVariant()
        assert [t[0] for t in tiles] == order, tiles
        assert sum(t[1] for t in tiles) == compact, tiles
        assert all(t[2] >= 0 and t[4] >= 42 and t[2] + t[4] <= width + 1 for t in tiles), tiles
        if 0 < compact < len(tiles):
            assert tiles[0][3] == tiles[1][3] < tiles[2][3] == tiles[-1][3], tiles
        sliders = win.sliders().toVariant()
        assert len(sliders) == 2 and sliders[0] == sliders[1] and sliders[0][1] == 16, sliders
    for availability, messages in [
        ((False, False, False), ["Brightness unavailable", "No output device", "No input device"]),
        ((False, True, False), ["Brightness unavailable", "No input device"]),
        ((True, False, True), ["No output device"]),
        ((True, True, True), []),
    ]:
        win.devices(*availability)
        QTest.qWait(60)
        assert len(win.sliders().toVariant()) == sum(availability), availability
        assert win.unavailable().toVariant() == messages, (availability, win.unavailable().toVariant())
    for scale in (0.85, 1, 1.15):
        win.fill(scale)
        QTest.qWait(100)
        win.focusAction()
        # Nested Flickables reveal focus after layout. Wait for the event
        # loop to deliver both scrolls, including on a loaded software host.
        for _ in range(25):
            QTest.qWait(20)
            if win.verify():
                break
        assert win.verify(), scale
    win.empty()
    QTest.qWait(120)
    assert win.velaMoving(), "empty inbox has no arrival"
    QTest.qWait(980)
    assert not win.velaMoving(), "empty inbox still animates at rest"
    assert not warnings, warnings
    print("Drawer layout, notification sizing and nested focus passed")
