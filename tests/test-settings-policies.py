"""Offline checks for weather, focus statistics, monitor state and scene policies."""
from pathlib import Path
import re
import runpy
import sys
import tempfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))

from PySide6.QtCore import QCoreApplication, QUrl
from PySide6.QtQml import QQmlEngine, QQmlComponent
from PySide6.QtTest import QTest

tests = Path(__file__).resolve().parent
scripts = tests.parent / "scripts"
forecast = runpy.run_path(str(scripts / "current-weather.py"))["forecast"]
calls = []


def mock_fetch(url, **params):
    calls.append((url, params))
    if len(calls) == 1:
        return {"results": [{"name": "Example", "latitude": 10, "longitude": 5}]}
    return {"current": {"temperature_2m": -3.2}}


forecast.__globals__["fetch"] = mock_fetch
assert forecast("Example") == {"city": "Example", "celsius": -3.2}
assert calls[0][1] == {"name": "Example", "count": 1}
assert calls[1][1] == {"latitude": 10, "longitude": 5, "current": "temperature_2m"}

def detailed_fetch(url, **params):
    if "name" in params:
        return {"results": [{"name": "Example", "latitude": 10, "longitude": 5}]}
    assert params["timezone"] == "auto" and params["forecast_days"] == 5
    assert params["current"] == "temperature_2m,weather_code"
    assert "sunrise" in params["daily"] and "weather_code" in params["hourly"]
    return {"current": {"temperature_2m": 0, "weather_code": 71}, "daily": {"time": ["2026-03-01"]},
            "hourly": {"temperature_2m": [-2]}, "utc_offset_seconds": 10800}


forecast.__globals__["fetch"] = detailed_fetch
details = forecast("Example", detailed=True)
assert details["code"] == 71
assert details["offset"] == 10800 and details["hourly"]["temperature_2m"] == [-2]
assert details["daily"]["time"] == ["2026-03-01"]

sync = runpy.run_path(str(scripts / "hyprland-sync.py"))
keys = sync["keybinds_from"]({})
assert keys["calendar"] == "SUPER + S"
for mode in ("legacy", "lua"):
    generate = sync[mode + "_bind_lines"]
    assert sum("quickshell:calendarToggle" in line for line in generate(keys)) == 1
    for key, action in (("Super_L", "barRevealLeft"), ("Super_R", "barRevealRight")):
        rows = [line for line in generate(keys) if "quickshell:" + action in line]
        assert len(rows) == 1 and key in rows[0]
        if mode == "legacy":
            assert rows[0].startswith("bindnt = ")
        else:
            assert "non_consuming = true" in rows[0] and "transparent = true" in rows[0]
    repeated = dict(keys, app1Keys="WIN + r", app1Command="duplicate", app2Keys="SHIFT+META+s",
                    app2Command="duplicate2", app3Keys="Control + K", app3Command="unique")
    assert len(generate(repeated)) == len(generate(keys)) + 1
    assert "duplicate" not in str(generate(repeated)) and "unique" in str(generate(repeated))
    assert "unique" not in str(generate(dict(repeated, app3Command="unique\nsecond")))
with tempfile.TemporaryDirectory() as test:
    path = Path(test) / "valora.conf"
    partial = "# local settings\n# Valora managed user preferences\nkeep this line\n"
    path.write_text(partial)
    try:
        sync["replace_block"](path, sync["LEGACY_START"], sync["LEGACY_END"],
                              sync["OLD_LEGACY_START"], sync["OLD_LEGACY_END"], [])
    except ValueError:
        pass
    else:
        raise AssertionError("an incomplete managed block was rewritten")
    assert path.read_text() == partial

app = QCoreApplication([])
engine = QQmlEngine()
# Drive the resident shortcut policy without a Wayland global-shortcuts server.
router = (tests.parent / "modules/valora/ValoraSurfaceRouter.qml").read_text()
hold = router[router.index("readonly property bool superHeld:"):]
hold = hold[:hold.index("CompositorGlobalShortcut {")].replace("Timer {", "property Timer delay: Timer {")
for owner in ("ValoraState", "ValoraConfig"):
    hold = hold.replace(owner + ".", "root.")
component = QQmlComponent(engine)
component.setData(("""import QtQml
QtObject {
    id: root
    property bool left: false
    property bool right: false
    property QtObject leftSuper: QtObject { property bool pressed: root.left }
    property QtObject rightSuper: QtObject { property bool pressed: root.right }
    property bool barShowOnSuper: true
    property int barShowOnSuperDelay: 40
    property bool screenLocked: false
    property bool authenticating: false
    property bool superDown: false
""" + hold + "}").encode(), QUrl())
assert component.isReady(), component.errorString()
seat = component.create()
seat.setProperty("left", True)
assert seat.property("superHeld") and not seat.property("superDown")
seat.setProperty("left", False)
QTest.qWait(95)
assert not seat.property("superDown")
seat.setProperty("right", True)
QTest.qWait(95)
assert seat.property("superDown")
seat.setProperty("left", True)
seat.setProperty("right", False)
assert seat.property("superDown")
seat.setProperty("left", False)
assert not seat.property("superDown")
for key, blocked in (("screenLocked", True), ("authenticating", True), ("barShowOnSuper", False)):
    seat.setProperty("left", True)
    seat.setProperty(key, blocked)
    QTest.qWait(95)
    assert not seat.property("superDown")
    seat.setProperty("left", False)
    seat.setProperty(key, not blocked)
print("Super hold, dual-key release, cancellation and lock gating passed")

# Drive the actual resident special-workspace event listener and each bar's
# fullscreen/visibility bindings. The fake monitor snapshots intentionally
# stay stale until the native refresh call, matching Quickshell's raw IPC cache
# contract. No compositor or layer-shell protocol is simulated.

refresh = router[router.index("    // Quickshell 0.3.x"):router.index("    // The two bar loaders")]
refresh = refresh.replace("Connections {", "property Connections specialEvents: Connections {")
refresh = refresh.replace("Timer {", "property Timer specialTimer: Timer {").replace("Hyprland", "ipc")


def bar_policy(filename, typename):
    source = (tests.parent / "modules/valora" / filename).read_text()
    policy = source[source.index("readonly property var hyprMonitor:"):source.index("readonly property bool liveContent:")]
    policy = policy.replace("Hyprland.", "ipc.")
    visible = re.search(r"^\s*visible: (ValoraState.barOpen[^\n]*)", source, re.M)[1]
    mask = re.search(r"mask: Region \{\s*width: ([^\n]+)\s*height: ([^\n]+)", source)
    exclusive = re.search(r"exclusiveZone: (fullscreenSuppressed.*?)(?:\n\s*\n)", source, re.S)[1]
    layer = re.search(r"WlrLayershell.layer: (\(monitorHasFullscreen.*?WlrLayer.Top)", source, re.S)[1]
    reveal = re.search(r"readonly property bool (normalReveal|mustShow):[^\n]+(?:\n\s*\|\|[^\n]+)?", source)[0]
    extra = "" if "mustShow:" in reveal else re.search(r"readonly property bool mustShow:[^\n]+", source)[0]
    return ("""component """ + typename + """: QtObject {
        id: barWindow
        property string screen: "A"
        property bool superShow: root.superDown
        property bool autoHide: root.autoHide
        property bool contextAttention: false
        property bool controlCenterAttached: false
        property bool launcherDockActive: false
        property QtObject hoverRegion: QtObject { property bool containsMouse: root.hovered }
        property int width: 120
        property int height: 900
        property int implicitWidth: 48
        property QtObject dockGeometry: QtObject { property int baseHeight: 40 }
    """ + reveal + "\n" + extra + "\n" + policy
        + "\nreadonly property bool visible: " + visible
        + "\nreadonly property int maskWidth: " + mask[1]
        + "\nreadonly property int maskHeight: " + mask[2]
        + "\nreadonly property int exclusiveZone: " + exclusive
        + "\nreadonly property bool overlay: " + layer + "\n}").replace(
        "ValoraState.", "root.").replace("ValoraConfig.barAutoHidePushWindows", "root.pushWindows").replace(
        "ValoraRecorder.ownedRecording", "false").replace("WlrLayer.Overlay", "true").replace("WlrLayer.Top", "false")


component = QQmlComponent(engine)
component.setData(("""
import QtQml
QtObject {
    id: root
    property bool superDown: false
    property bool autoHide: false
    property bool hovered: false
    property bool pushWindows: true
    property bool barOpen: true
    property bool screenLocked: false
    property QtObject ipc: QtObject {
        property bool opened: false
        property int refreshCount: 0
        signal rawEvent(var event)
        property QtObject a: QtObject {
            property QtObject activeWorkspace: QtObject { property bool hasFullscreen: true }
            property var lastIpcObject: ({specialWorkspace: {name: ""}})
        }
        property QtObject b: QtObject {
            property QtObject activeWorkspace: QtObject { property bool hasFullscreen: false }
            property var lastIpcObject: ({specialWorkspace: {name: ""}})
        }
        function monitorFor(screen) { return screen === "A" ? a : screen === "B" ? b : null }
        function refreshMonitors() {
            refreshCount++
            a.lastIpcObject = {specialWorkspace: {name: opened ? "special:scratch" : ""}}
        }
    }
    function raw(name) { ipc.rawEvent({name: name}) }
    function special(opened, dual) {
        ipc.opened = opened
        raw(dual ? "activespecial" : "activespecialv2")
        if (dual) raw("activespecialv2")
    }
    property int refreshCount: ipc.refreshCount
    property bool fullscreenA: ipc.a.activeWorkspace.hasFullscreen
    onFullscreenAChanged: if (ipc.a.activeWorkspace.hasFullscreen !== fullscreenA)
        ipc.a.activeWorkspace.hasFullscreen = fullscreenA
""" + refresh + bar_policy("ValoraBar.qml", "Horizontal")
    + bar_policy("ValoraVerticalBar.qml", "Vertical") + """
    property Horizontal barA: Horizontal {}
    property Vertical verticalA: Vertical {}
    property Horizontal barB: Horizontal { screen: "B" }
    property Vertical verticalB: Vertical { screen: "B" }
    property Horizontal missing: Horizontal { screen: "missing" }
    property bool suppressed: [barA, verticalA].every(b => b.visible && b.fullscreenSuppressed &&
        !b.contentShown && b.exclusiveZone === 0 && b.maskWidth === 0 && b.maskHeight === 0 && !b.overlay)
    property bool revealed: [barA, verticalA].every(b => b.visible && !b.fullscreenSuppressed &&
        b.contentShown && b.exclusiveZone > 0 && b.maskWidth > 0 && b.maskHeight > 0 && b.overlay)
    property bool normal: [barA, verticalA].every(b => b.visible && b.contentShown && !b.overlay)
    property bool otherOutputsNormal: [barB, verticalB, missing].every(b => b.visible && b.contentShown && !b.overlay)
    property bool manuallyHidden: [barA, verticalA].every(b => !b.visible)
    property bool autoHidden: [barA, verticalA].every(b => b.visible && !b.contentShown && b.exclusiveZone === 0)
}""").encode(), QUrl())
assert component.isReady(), component.errorString()
panel = component.create()
assert panel.property("suppressed") and panel.property("otherOutputsNormal")
panel.raw("workspacev2")  # Native Quickshell handles ordinary workspace changes.
QTest.qWait(70)
assert panel.property("refreshCount") == 0
panel.special(True, True)
assert panel.property("suppressed")  # stale cache before event-driven refresh
QTest.qWait(70)
assert panel.property("refreshCount") == 1
assert panel.property("revealed") and panel.property("otherOutputsNormal")
panel.special(False, False)
QTest.qWait(70)
assert panel.property("refreshCount") == 2 and panel.property("suppressed")
panel.setProperty("superDown", True)
assert panel.property("revealed")
panel.setProperty("superDown", False)
assert panel.property("suppressed")
panel.setProperty("barOpen", False)
panel.special(True, True)
QTest.qWait(70)
assert panel.property("refreshCount") == 3 and panel.property("manuallyHidden")
panel.setProperty("barOpen", True)
panel.setProperty("screenLocked", True)
assert panel.property("manuallyHidden")
panel.setProperty("screenLocked", False)
assert panel.property("revealed")
panel.setProperty("autoHide", True)
assert panel.property("autoHidden")
panel.setProperty("hovered", True)
assert panel.property("revealed")
panel.setProperty("autoHide", False)
panel.special(False, True)
QTest.qWait(70)
assert panel.property("suppressed")
panel.setProperty("fullscreenA", False)
assert panel.property("normal")
print("Special-workspace refresh, both bar orientations, fullscreen exit, hide intent and other outputs passed")

with tempfile.TemporaryDirectory() as tmp:
    folder = Path(tmp)
    helpers = runpy.run_path(str(tests / "test-control-radios.py"))
    config = folder / "qs/modules/valora/config"
    helpers["singleton"](config, "ValoraConfig", "property bool trackFocusTime: false")
    helpers["singleton"](config, "ValoraScenes", 'property string activeAppId: "demo"')
    engine.addImportPath(tmp)
    source = (helpers["SOURCE"] / "services/ValoraFocusTime.qml").read_text()
    source = source.replace("pragma Singleton", "").replace("import Quickshell", "")
    source = source.replace("Singleton {", "QtObject {").replace("Timer {", "property Timer ticker: Timer {")
    source = source.rstrip()[:-1] + """
    function probe(): bool {
        if (foreground || ranking.length) return false
        ValoraConfig.trackFocusTime = true
        since = Date.now() - 40000
        locked = true
        if (foreground || ranking[0] !== "app:demo" || totals["app:demo"] < 40000) return false
        const elapsed = totals["app:demo"]
        since = Date.now() - 60000
        locked = false
        if (totals["app:demo"] !== elapsed) return false
        ValoraConfig.trackFocusTime = false
        return !foreground && !ranking.length
    }
}"""
    component = QQmlComponent(engine)
    component.setData(source.encode(), QUrl.fromLocalFile(str(folder / "Probe.qml")))
    assert component.isReady(), component.errors()
    probe = component.create()
    assert probe.probe()

    # Keep process I/O outside the test and exercise the real response handler.
    manager = (helpers["SOURCE"] / "services/ValoraMonitorManager.qml").read_text()

    def function(name):
        start = manager.index("    function " + name + "(")
        return manager[start:manager.index("\n    }", start) + 6]

    monitor = """
import QtQuick
QtObject {
    id: root
    property bool refreshing: true
    property bool ready: false
    property string errorMessage: ""
    property var monitors: []
    property int applied: 0
    property int failedChecks: 0
    function verifyRestores(valid) { if (!valid) failedChecks++ }
    function applySavedProfiles() { applied++ }
""" + function("normalizeMode") + "\n" + function("readMonitorOutput") + """
    function probe(): bool {
        readMonitorOutput(0, '[{"name":"A","width":1680,"availableModes":["1680x1050@60Hz"]}]')
        if (refreshing || !ready || errorMessage || monitors[0].availableModes[0] !== "1680x1050@60")
            return false
        readMonitorOutput(1, '[{"name":"B"}]')
        if (!errorMessage || monitors[0].name !== "A" || applied !== 1)
            return false
        for (const bad of ["{", "{}", "[null]"]) {
            readMonitorOutput(0, bad)
            if (!errorMessage || monitors[0].name !== "A" || applied !== 1)
                return false
        }
        readMonitorOutput(0, '[{"name":"B"},{"name":"C"}]')
        if (errorMessage || failedChecks !== 4 || monitors.length !== 2 || monitors[1].name !== "C" || applied !== 2)
            return false
        readMonitorOutput(0, "[]")
        return !errorMessage && monitors.length === 0
    }
}"""
    component.setData(monitor.encode(), QUrl.fromLocalFile(str(folder / "Outputs.qml")))
    assert component.isReady(), component.errors()
    outputs = component.create()
    assert outputs.probe()
print("Weather, focus and monitor policies passed")

# Run the actual policy and rule code without a compositor or file I/O. Timers
# are inert here, so evaluateAutoScene is called explicitly after each input.
scenes = (helpers["SOURCE"] / "services/ValoraScenes.qml").read_text()
fields = scenes[scenes.index("    property bool ready:"):scenes.index("    function captureBaseline")]
methods = scenes[scenes.index("    function applyScene("):scenes.index("    function saveNow()")]
events = scenes[scenes.index("    onActiveAppIdChanged:"):scenes.index("    Connections {")]
source = """
import QtQuick
Item {
    id: root
    property string mockApp: ""
    QtObject { id: scheduleClock; property date date: new Date(2027, 0, 4, 10, 0) }
    Timer { id: saveTimer }
    Timer { id: sceneApplyTimer }
    Timer { id: startupApply }
    Timer { id: autoEvaluate }
""" + fields.replace("ToplevelManager.activeToplevel?.appId", "root.mockApp") + methods + events + """
    function probe(): string {
        loadState("{}")
        if (sceneIds.join() !== "balanced,gaming,focus,work") return "scene catalog"
        mockApp = "Steam_App_139"
        evaluateAutoScene()
        if (!activeRuleBuiltin || activeSceneId !== "gaming") return "builtin"
        setRule(" Steam_App_139 ", "exact", "work")
        evaluateAutoScene()
        if (activeRuleBuiltin || activeSceneId !== "work") return "precedence"
        activate("focus", "settings")
        evaluateAutoScene()
        if (!manualOverride || autoSceneActive || activeSceneId !== "focus") return "manual"
        clearManualOverride()
        evaluateAutoScene()
        if (activeSceneId !== "work") return "resume"
        mockApp = "unknown"
        evaluateAutoScene()
        if (activeSceneId !== "focus") return "return to selection"
        setPolicyValue("gaming", "gameMode", false)
        if (policySummary("gaming").includes("Game Mode")) return "stale policy"
        setPolicyValue("gaming", "gameMode", true)
        if (hasPolicyOverride("gaming")) return "reset to defaults"
        if (setPolicyValue("balanced", "keepAwake", true)) return "balanced edit"
        for (let i = 1; i < ruleLimit; i++) setRule("trial" + i, "prefix", "work")
        const saved = JSON.stringify(snapshot())
        if (setRule("overflow", "contains", "gaming") || saved !== JSON.stringify(snapshot()))
            return "full list displaced a rule"
        if (!setRule("trial1", "prefix", "focus") || matchingSceneFor("trial1.app") !== "focus")
            return "update at capacity"
        loadState(saved)
        if (appRules.length !== ruleLimit || matchingSceneFor("trial1.app") !== "work") return "round trip"
        if (!removeRule("Trial1", "prefix") || matchingSceneFor("trial1.app")) return "removal"
        loadState(JSON.stringify({version: 3, policies: {work: {keepAwake: false}}}))
        clearManualOverride()
        mockApp = "unknown"
        if (timeRules.length || policyFor("work").widgetPolicy !== "inherit" || policyFor("work").themePreset !== "")
            return "migration"
        if (!setTimeRule("09:00", "18:00", "weekdays", "work")
                || setTimeRule("23:60", "07:00", "daily", "focus")
                || setTimeRule("08:00", "08:00", "daily", "focus")) return "schedule validation"
        evaluateAutoScene()
        if (activeSceneId !== "work" || !autoTimeRule || !autoSceneActive || autoSourceAppId) return "scheduled work"
        if (!setTimeRule("09:30", "11:00", "daily", "focus")) return "overlap"
        evaluateAutoScene()
        if (activeSceneId !== "focus") return "newest schedule precedence"
        mockApp = "steam_app_demo"
        evaluateAutoScene()
        if (activeSceneId !== "gaming" || autoTimeRule || !activeRuleBuiltin) return "app precedence over schedule"
        activate("balanced", "settings")
        evaluateAutoScene()
        if (activeSceneId !== "balanced" || !manualOverride || autoTimeRule) return "manual override"
        mockApp = "other"
        evaluateAutoScene()
        if (activeSceneId !== "focus") return "app change releases manual"
        activate("balanced", "settings")
        clearManualOverride()
        evaluateAutoScene()
        if (activeSceneId !== "focus") return "resume scheduled scene"
        setAutoSwitch(false)
        evaluateAutoScene()
        if (activeSceneId !== "balanced" || autoTimeRule) return "disable return"
        setAutoSwitch(true)
        setTimeRule("22:00", "06:00", "weekdays", "gaming")
        for (const [date, expected] of [
            [new Date(2027, 0, 8, 22, 0), "gaming"], // Friday start
            [new Date(2027, 0, 9, 5, 59), "gaming"], // Saturday belongs to Friday
            [new Date(2027, 0, 9, 6, 0), "balanced"], // end exclusive
            [new Date(2027, 0, 9, 22, 0), "balanced"]]) {
            scheduleClock.date = date
            evaluateAutoScene()
            if (activeSceneId !== expected) return "overnight weekday boundary " + date
        }
        const original = timeRules[0]
        if (setTimeRule("09:00", "18:00", "weekdays", "focus", original)) return "editing duplicate"
        if (!setTimeRule("21:00", "07:00", "weekdays", "gaming", original)
                || timeRules.length !== 3 || timeRules[0].start !== 1260) return "replace schedule"
        if (!setPolicyValue("work", "themePreset", "paper") || !setPolicyValue("work", "widgetPolicy", "hide")
            || setPolicyValue("work", "themePreset", "../bad")) return "presentation validation"
        if (setPolicyValue("work", "wallpaperPath", "https://example.com/image.jpg")
                || setPolicyValue("work", "wallpaperPath", "/tmp/video.mp4")
                || setPolicyValue("work", "wallpaperPath", "/tmp/../other.jpg")
                || !setPolicyValue("work", "wallpaperPath", "/tmp/scene.jpg")
                || !setPolicyValue("work", "soundPolicy", "quiet")
                || !setPolicyValue("work", "osdPolicy", "quiet")) return "scene wallpaper and quiet policies"
        const saved4 = JSON.stringify(snapshot())
        loadState(saved4)
        if (timeRules.length !== 3 || policyFor("work").themePreset !== "paper"
                || policyFor("work").widgetPolicy !== "hide"
                || policyFor("work").wallpaperPath !== "/tmp/scene.jpg"
                || policyFor("work").soundPolicy !== "quiet" || policyFor("work").osdPolicy !== "quiet")
            return "v4 round trip"
        if (!removeTimeRule(timeRules[0]) || timeRules.length !== 2) return "remove schedule"
        if (!resetScenePolicy("work") || policyFor("work").themePreset || policyFor("work").widgetPolicy !== "inherit")
            return "reset overlays"
        return ""
    }
}"""
component = QQmlComponent(engine)
component.setData(source.encode(), QUrl())
assert component.isReady(), component.errorString()
policies = component.create()
failure = policies.probe()
assert failure == "", failure
print("Scene precedence, resume, summaries, full rule lists and persistence passed")

# Exercise the production updater's response parser without a network or a
# systemd process. An older or failed channel must invalidate a prior offer.
updater = (helpers["SOURCE"] / "services/ValoraUpdater.qml").read_text()
source = "import QtQuick\nQtObject {\n"
source += updater[updater.index("    id: root"):updater.index("    readonly property string preferencePath")]
source += updater[updater.index("    function invalidateCheck"):updater.index("    function checkNow")]
source += updater[updater.index("    function consumeCheckPayload"):updater.index("    Component.onCompleted")]
source += """
    function probe(): string {
        const offer = { ok: true, channel: "main", current: "1".repeat(40),
            latest: "2".repeat(40), latest_version: "2.0.0-rc.2", available: true, older: false }
        for (const invalid of ["malformed", { ok: false, error: "offline" },
                Object.assign({}, offer, { channel: "experimental" }), Object.assign({}, offer, { latest: "z".repeat(40) }),
                Object.assign({}, offer, { available: "false" })]) {
            consumeCheckPayload(JSON.stringify(offer))
            if (!updateAvailable || latestVersion !== offer.latest_version || errorText || channelOlder) return "offer"
            consumeCheckPayload(typeof invalid === "string" ? invalid : JSON.stringify(invalid))
            if (channel !== "main" || !errorText || latestRevision || latestVersion || updateAvailable || lastCheckedText)
                return "stale offer"
        }
        consumeCheckPayload(JSON.stringify(Object.assign({}, offer, { older: true })))
        if (errorText || !channelOlder || updateAvailable || !lastCheckedText) return "downgrade"
        consumeCheckPayload(JSON.stringify(Object.assign({}, offer, { latest: offer.current })))
        if (errorText || channelOlder || updateAvailable) return "unchanged revision"
        return ""
    }
}"""
component = QQmlComponent(engine)
component.setData(source.encode(), QUrl())
assert component.isReady(), component.errorString()
updater_probe = component.create()
failure = updater_probe.probe()
assert failure == "", failure
print("Updater channel, stale checks, malformed revisions and downgrade guards passed")

# Exercise the exact restart gate and apply dispatch. Capture the transient
# unit arguments without ever contacting a system service or GitHub.
policy = updater[updater.index("    property bool captureSelecting"):updater.index("    readonly property string updaterScript:")]
dispatch = updater[updater.index("    function applyUpdate("):updater.index("    function consumeCheckPayload")]
source = """import QtQuick
QtObject {
    id: root
    property QtObject recorder: QtObject { property bool blocked: false; property bool busy: false }
    property QtObject displays: QtObject { property bool pending: false; property bool writing: false; property bool verifying: false }
    property QtObject backup: QtObject { property bool busy: false }
    property QtObject profile: QtObject {
        property bool ready: true
        property bool localChangesPending: false
        property bool applyingHyprland: false
    }
    property QtObject applyProcess: QtObject { property bool running: false; property var command: [] }
    property bool applying: false
    property bool checking: false
    property bool updateAvailable: true
    property bool channelOlder: false
    property string errorText: ""
    property string lastApplyError: ""
    property string latestRevision: "b".repeat(40)
    property string latestShortRevision: "bbbbbbb"
    property string updaterScript: "/tmp/updater"
    property string channel: "main"
""" + policy + dispatch + """
    function probe(): string {
        for (const [owner,key] of [[recorder,"blocked"], [recorder,"busy"], [root,"captureSelecting"],
                [displays,"pending"], [displays,"writing"], [displays,"verifying"], [backup,"busy"], [profile,"ready"],
                [profile,"localChangesPending"], [profile,"applyingHyprland"]]) {
            owner[key] = !owner[key]
            applyUpdate()
            if (!restartBlocker || applying || applyProcess.running) return key
            owner[key] = !owner[key]
        }
        applyUpdate()
        if (restartBlocker || !applying || !applyProcess.running) return "stuck"
        return ""
    }
}"""
for name, mock in (("ValoraRecorder", "recorder"), ("ValoraMonitorManager", "displays"),
                   ("ValoraBackup", "backup"), ("ValoraConfig", "profile")):
    source = source.replace(name + ".", mock + ".")
component = QQmlComponent(engine)
component.setData(source.encode(), QUrl())
assert component.isReady(), component.errorString()
gate_probe = component.create()
failure = gate_probe.probe()
assert failure == "", failure
print("Updater waits for capture, authentication, backup, writes and display confirmation")
