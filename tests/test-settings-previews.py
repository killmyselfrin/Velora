"""Measure purpose-built Settings previews with isolated, synthetic service data."""
import math
import os
from pathlib import Path
import runpy
import shutil
import tempfile

os.environ.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
from PySide6.QtCore import QPointF, Qt, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlComponent
from PySide6.QtQuick import QQuickItem, QQuickView
from PySide6.QtTest import QTest

app = QGuiApplication([])
fixture = runpy.run_path(str(Path(__file__).with_name("test-control-radios.py")))
source = fixture["SOURCE"]
single = fixture["singleton"]


def extend(path, content):
    path.write_text(path.read_text().rstrip()[:-1] + "\n" + content + "\n}")


def find(item, name):
    if item.objectName() == name:
        return item
    for child in item.childItems():
        found = find(child, name)
        if found is not None:
            return found
    return None


with tempfile.TemporaryDirectory() as tmp:
    folder = Path(tmp) / "modules/valora"
    folder.mkdir(parents=True)
    fixture["prepare"](folder)
    service = folder / "qs/modules/valora/services"
    config = service.parent / "config"
    for name in ("SettingsPreview", "SettingsSummary", "SettingsDevices", "AudioStudio", "TimeSource", "ForecastStrip", "SettingsLanguage",
                 "SettingsPreferences", "SettingsFilter", "SettingsTabs", "SettingsControlRow",
                 "Slider", "Switch", "SettingsChoice", "Divider"):
        shutil.copy(source / f"Valora{name}.qml", folder)
    shutil.copy(source / "ValoraShortcuts.js", folder)
    (folder / "config").mkdir()
    shutil.copy(source / "config/AudioProfile.js", folder / "config")
    extend(config / "ValoraConfig.qml", "property bool ready: true; property var audioCustomProfile: null")
    shutil.copy(source / "ValoraSettingsPageRegistry.qml", folder)
    with (folder / "qmldir").open("a") as out:
        out.write("singleton ValoraSettingsPageRegistry 1.0 ValoraSettingsPageRegistry.qml\n")
    single(config, "ValoraLocale", """
        property string language: "en_US"
        property bool saveFailed: false
        property bool catalogFailed: false
        property var supportedLanguages: [{code: "en_US", nativeName: "English"}, {code: "ru_RU", nativeName: "Русский"}]
        function setLanguage(value) { language = value }
    """)
    single(folder, "ValoraUiFeedback", "function play(effect) {}")
    # Exercise the production motion singleton, not a stand-in for the
    # spring constants or reduced-motion policy. Mock only host services.
    shutil.copy(source / "ValoraMotion.qml", folder)
    single(service, "ValoraScenes", 'property var activePolicy: ({motionHint: "balanced"})')
    single(folder / "Quickshell/Services/UPower", "UPower", """
        property bool onBattery: false
        property QtObject displayDevice: QtObject {
            property bool ready: true
            property real percentage: 1
        }
    """)
    theme = folder / "ValoraTheme.qml"
    theme.write_text(theme.read_text().replace("import QtQuick", "import QtQuick\nimport qs.modules.valora.config", 1))
    extend(theme, """
        readonly property real motionScale: Number(ValoraConfig.style.motionScale)
        readonly property real motionAmount: Number(ValoraConfig.style.motionAmount)
        readonly property int animationFast: Math.round(100 * motionScale)
        readonly property int animationDuration: Math.round(160 * motionScale)
        readonly property int animationSlow: Math.round(210 * motionScale)
    """)
    # Quickshell's native icon provider is not available in offscreen Qt.
    (folder / "ValoraAdaptiveIcon.qml").write_text("""
import QtQuick
Item { property string iconSource; property int iconSize; implicitWidth: iconSize; implicitHeight: iconSize }
""")
    (folder / "ValoraNotificationCard.qml").write_text("""
import QtQuick
Item { property var notification; implicitHeight: 40 }
""")
    single(service, "ValoraAudio", """
        property var inputDevices: []
        property var outputDevices: []
        property bool microphoneReady: false
        property bool ready: false
        property bool microphoneMuted: false
        property bool muted: false
        property real microphoneVolume: 0
        property real volume: 0
        function setDefaultSource(d) {}
        function setDefaultSink(d) {}
        function toggleMicrophoneMute() {}
        function toggleMute() {}
        function setMicrophoneVolume(v) {}
        function setVolume(v) {}
    """)
    single(service, "ValoraAudioEffects", """
        property bool available: true
        property bool busy: false
        property bool running: false
        property bool linked: false
        property bool compressor: false
        property string error: ""
        property var targets: [{serial: "123", label: "Fixture speakers"}]
        property int launches: 0
        property int stops: 0
        function refresh() {}
        function bypass() { ++stops; running = false; linked = false }
        function start(serial, gains, balance, compress) {
            if (serial === "123" && gains.length === 5 && !compress) {
                ++launches; running = true; linked = true
            }
        }
    """)
    single(service, "ValoraWeather", """
        property string city: ""
        property bool available: false
        property bool loading: false
        property string currentIcon: "sunny"
        property string temperature: "21 °C"
        property var result: ({ city: "Fixture City" })
        property int refreshCount: 0
        function refresh() { ++refreshCount }
        function hourIndex(now) { return -1 }
        function cityTime(now) { return now }
        function formatTemperature(n) { return String(n) }
        function symbol(n) { return "sunny" }
    """)
    single(service, "ValoraFocusTime", """
        property bool enabled: true
        property var ranking: ["app:one", "app:two"]
        property var totals: ({ "app:one": 180000, "app:two": 60000 })
        function clearSession() { ranking = []; totals = ({}) }
    """)
    single(service, "ValoraSearch", """
        property var pinnedApps: []
        property var modes: [
            {icon: "apps", label: "Apps"}, {icon: "bolt", label: "Actions"},
            {icon: "terminal", label: "Commands"}, {icon: "calculate", label: "Calculator"},
            {icon: "content_paste", label: "Clipboard"}
        ]
        function browseResults(limit) {
            return Array.from({length: limit}, (_, index) =>
                ({ iconType: "system", iconName: "apps", name: "Fixture app " + index }))
        }
    """)
    single(service, "ValoraSystemInfo", 'property string username: ""; property string hostname: ""')
    single(config, "ValoraPaths", 'property string pictures: ""; function fileUrl(path) { return "" }')
    single(folder, "ValoraState", 'function toggleSurface(key) {}')
    single(folder, "ValoraDialogs", 'function show(dialog, owner) {}')
    single(folder, "ValoraActionRegistry", 'function definition(key) { return null } function hotCornerOptions() { return [] }')
    extend(config / "ValoraConfig.qml", """
        property var keybinds: ({launcher: "SUPER+R"})
        property var animations: ({enabled: true, windowMs: 200, workspaceMs: 250,
            layerMs: 200, fadeMs: 120, workspaceDistance: 14, curve: "balanced"})
        property var lastControlEdit: null
        function sanitizeKeybinds(value) { return value }
        function editGroup(value) { for (const key of Object.keys(value)) this[key] = value[key] }
        property bool weatherEnabled: false
        property int weatherMinutes: 30
        property int launcherWidth: 750
        property int launcherResults: 4
        property bool launcherPinned: true
        property string profileDisplayName: ""
        property string profileAvatarPath: ""
        property bool frameEnabled: false
        property int frameThickness: 2
        property int screenRoundingMode: 0
        property int screenCornerRadius: 16
        property bool hotCornersEnabled: false
        property int hotCornerRegionWidth: 15
        property int hotCornerRegionHeight: 15
        property string hotCornerBottomLeftAction: ""
        property string hotCornerBottomRightAction: ""
    """)
    extend(folder / "ValoraTheme.qml", "property color error: 'red'; property int spacingLarge: 16; property int panelPadding: 14")
    cfg = config / "ValoraConfig.qml"
    # Retain the production profile sanitizers (without native file/process
    # services) to exercise legacy profiles and round trips in the same UI.
    config_source = (source / "config/ValoraConfig.qml").read_text()
    functions = []
    for name in ("clampNumber", "sanitizeMaterialOverrides", "sanitizeStyle", "sanitizeAnimations"):
        start = config_source.index("    function " + name + "(")
        end = config_source.index("\n    }", start) + len("\n    }")
        functions.append(config_source[start:end])
    cfg.write_text(cfg.read_text().replace("QtObject {", "QtObject {\n    id: root", 1)
        .replace("property var style: ({})", 'property var style: sanitizeStyle({motionScale: 0, motionAmount: 1, settingsTransition: "off"})'))
    extend(cfg, "\n".join(functions))
    (folder / "Preview.qml").write_text("""
import QtQuick
import qs.modules.valora.config
import qs.modules.valora.services
ValoraSettingsPreview {
    sectionKey: "weather"
    width: 650
    height: implicitHeight
    function configureWeather(state: int): void {
        ValoraConfig.weatherEnabled = state > 0
        ValoraWeather.city = state >= 2 ? "fixture" : ""
        ValoraWeather.available = state === 3
    }
    readonly property int refreshCount: ValoraWeather.refreshCount
    function clearUsage(): void { ValoraFocusTime.clearSession() }
}
""")

    (folder / "LanguageCheck.qml").write_text("""
import QtQuick
import qs.modules.valora.config
ValoraSettingsLanguage { width: 650; height: 480; readonly property string language: ValoraLocale.language }
""")
    (folder / "PreferencesCheck.qml").write_text("""
import QtQuick
import qs.modules.valora.config
import qs.modules.valora.services
import Quickshell.Services.UPower
ValoraSettingsPreferences {
    width: 650; height: 620
    function motion(on: bool): void { edit("motionScale", on ? 1 : 0) }
    function edit(name: string, value: real): void {
        const next = Object.assign({}, ValoraConfig.style)
        next[name] = value
        ValoraConfig.style = next
    }
    function game(on: bool): void { ValoraPerformance.gameModeActive = on }
    function lowBattery(on: bool): void {
        UPower.onBattery = on
        UPower.displayDevice.percentage = on ? 0.1 : 1
    }
    function restorePhysics(spring: var, inertia: var): void {
        const previous = Object.assign({}, ValoraConfig.style)
        previous.motionSpring = spring
        previous.motionInertia = inertia
        ValoraConfig.style = ValoraConfig.sanitizeStyle(JSON.parse(JSON.stringify(previous)))
    }
    function restoreCurve(value: var): void {
        ValoraConfig.animations = ValoraConfig.sanitizeAnimations({curve: value})
    }
    readonly property real spring: ValoraMotion.response
    readonly property real damping: ValoraMotion.resistance
    readonly property bool canMove: ValoraMotion.transformMotionEnabled
    readonly property var savedStyle: ValoraConfig.style
    readonly property string compositorCurve: ValoraConfig.animations.curve
}
""")

    view = QQuickView()
    view.engine().addImportPath(str(folder))
    # The audio and radios panels share a lazy loader. A broken artwork
    # binding must fail this test even when the preview opens on Weather.
    devices = QQmlComponent(view.engine(), QUrl.fromLocalFile(str(folder / "ValoraSettingsDevices.qml")))
    assert devices.isReady(), devices.errorString()
    # Real Settings entry, with only hardware/service operations isolated.
    (folder / "AudioCheck.qml").write_text("""
import QtQuick
import qs.modules.valora.services
import qs.modules.valora.config
import "config/AudioProfile.js" as AudioProfile
ValoraSettingsDevices {
    width: 650
    height: implicitHeight
    sectionKey: "general"
    property int launches: ValoraAudioEffects.launches
    property int stops: ValoraAudioEffects.stops
    property string savedProfile: JSON.stringify(ValoraConfig.audioCustomProfile)
    function profileContract(): bool {
        const profile = AudioProfile.sanitize({gains: [6, 0, -6, 3, 0], balance: 0.3,
            compressor: true, target: "forbidden", enabled: true})
        return profile?.gains[0] === 6 && profile?.balance === 0.3 && profile.compressor
            && profile.target === undefined && profile.enabled === undefined
            && AudioProfile.sanitize({gains: [9,0,0,0,0], balance: 0, compressor: false}) === null
            && AudioProfile.sanitize({gains: ["0",0,0,0,0], balance: 0, compressor: false}) === null
            && AudioProfile.sanitize(undefined) === null
            && AudioProfile.sanitize({gains: [0,0,0,0,0], balance: 2, compressor: true}) === null
            && Math.abs(AudioProfile.responseAt([0,0,0,0,0], 1000, 48000)) < 0.00001
            && Math.abs(AudioProfile.responseAt([0,0,6,0,0], 1000, 48000) - 6) < 0.00001
            && Math.abs(AudioProfile.responseAt([0,0,-6,0,0], 1000, 48000) + 6) < 0.00001
            && AudioProfile.responseCurve([4,2,0,-1,0]).length === 101
    }
    function selectedRoute(): bool { return controlTarget("audioEngine").objectName === "audio-engine-studio" }
}
""")
    audio_view = QQuickView()
    audio_view.engine().addImportPath(str(folder))
    audio_view.setSource(QUrl.fromLocalFile(str(folder / "AudioCheck.qml")))
    audio_view.show()
    QTest.qWait(120)
    audio_page = audio_view.rootObject()
    assert audio_page and audio_page.selectedRoute() and audio_page.profileContract(), audio_view.errors()
    engine_card = find(audio_page, "audio-engine-studio")
    assert engine_card
    toggle = find(audio_page, "audio-engine-toggle")
    target = find(audio_page, "audio-engine-target")
    assert not toggle.isEnabled()
    # Activate the only real choice through keyboard navigation.
    target.forceActiveFocus()
    QTest.keyClick(audio_view, Qt.Key_Down)
    QTest.qWait(70)
    assert engine_card.property("selectedSerial") == "123"
    assert toggle.isEnabled()
    preset = find(audio_page, "audio-engine-preset")
    preset.forceActiveFocus()
    QTest.keyClick(audio_view, Qt.Key_Down)
    assert engine_card.property("gains").toVariant() == [4, 2, 0, -1, 0]
    save = find(audio_page, "audio-engine-save")
    load = find(audio_page, "audio-engine-load")
    assert audio_page.property("savedProfile") == "null" and not load.isEnabled()
    save.forceActiveFocus()
    QTest.keyClick(audio_view, Qt.Key_Return)
    assert '"gains":[4,2,0,-1,0]' in audio_page.property("savedProfile")
    preset.forceActiveFocus()
    QTest.keyClick(audio_view, Qt.Key_Down)
    assert engine_card.property("gains").toVariant() != [4, 2, 0, -1, 0]
    load.forceActiveFocus()
    QTest.keyClick(audio_view, Qt.Key_Return)
    assert engine_card.property("gains").toVariant() == [4, 2, 0, -1, 0]
    assert audio_page.property("launches") == 0
    assert find(audio_page, "audio-engine-response").height() > 0
    toggle.forceActiveFocus()
    QTest.keyClick(audio_view, Qt.Key_Return)
    QTest.qWait(40)
    assert audio_page.property("launches") == 1
    assert not find(audio_page, "audio-engine-band-0").isEnabled()
    toggle.forceActiveFocus()
    QTest.keyClick(audio_view, Qt.Key_Return)
    QTest.qWait(40)
    assert audio_page.property("stops") == 1
    balance = find(audio_page, "audio-engine-balance")
    readout = find(audio_page, "audio-engine-balance-value")
    balance.forceActiveFocus()
    QTest.keyClick(audio_view, Qt.Key_Right)
    assert readout.property("text") == "10% →"
    QTest.keyClick(audio_view, Qt.Key_Left)
    assert readout.property("text") == "Center"
    for width in (240, 380, 650, 860):
        audio_page.setWidth(width)
        QTest.qWait(60)
        assert engine_card.width() <= width and engine_card.height() > 0
        first = find(audio_page, "audio-engine-band-0")
        second = find(audio_page, "audio-engine-band-1")
        y1 = first.mapToScene(first.boundingRect().topLeft()).y()
        y2 = second.mapToScene(second.boundingRect().topLeft()).y()
        if width == 860:
            assert abs(y1 - y2) < 1
        if width == 240:
            assert y2 > y1
        for item in (target, preset, toggle, first, second, balance, readout):
            right = item.mapToItem(engine_card, item.boundingRect().topRight()).x()
            assert right <= engine_card.width() + 1 and item.width() > 0, (width, right)
    audio_view.close()
    warnings = []
    view.engine().warnings.connect(lambda errors: warnings.extend(e.toString() for e in errors))
    view.setSource(QUrl.fromLocalFile(str(folder / "Preview.qml")))
    view.show()
    page = view.rootObject()
    assert page, warnings
    QTest.qWait(100)
    for width in (240, 380, 650):
        page.setWidth(width)
        for state, status, enabled in ((0, "Weather is off", False),
                                       (1, "Enter a city", False),
                                       (2, "Check the city name and connection", True),
                                       (3, "Fixture City", True)):
            page.configureWeather(state)
            QTest.qWait(25)
            card = find(page, "weather-current-preview")
            refresh = find(page, "weather-refresh")
            temperature = find(page, "weather-temperature")
            assert card.width() <= width and card.height() > 0, (width, card.width(), card.height())
            assert find(page, "weather-status").property("text") == status
            assert refresh.isEnabled() == enabled
            assert temperature.property("text") == ("21 °C" if state == 3 else "—")
            origin = refresh.mapToItem(card, refresh.boundingRect().topRight())
            assert origin.x() <= card.width() + 1 and origin.y() >= 0, (width, origin)

    previous = page.property("refreshCount")
    find(page, "weather-refresh").trigger()
    assert page.property("refreshCount") == previous + 1

    page.setProperty("sectionKey", "launcher")
    QTest.qWait(80)
    for width in (240, 380, 650):
        page.setWidth(width)
        QTest.qWait(50)
        assert page.property("implicitHeight") > 100, page.property("implicitHeight")
    page.setProperty("sectionKey", "wellbeing")
    QTest.qWait(70)
    initial = page.property("implicitHeight")
    page.clearUsage()
    QTest.qWait(70)
    assert page.property("implicitHeight") < initial

    assert not warnings, warnings

    # Load both actual specialized pages, with the same mocked config owner.
    view.setSource(QUrl.fromLocalFile(str(folder / "LanguageCheck.qml")))
    page = view.rootObject()
    assert page, warnings
    QTest.qWait(70)
    for width in (240, 650):
        page.setWidth(width)
        QTest.qWait(50)
        ru = find(page, "language-ru_RU")
        assert ru.width() > 0 and ru.width() <= width
        ru.choose()
        assert page.property("language") == "ru_RU"
        find(page, "language-en_US").choose()
        assert page.property("language") == "en_US"

    view.setSource(QUrl.fromLocalFile(str(folder / "PreferencesCheck.qml")))
    page = view.rootObject()
    assert page, warnings
    QTest.qWait(120)
    assert find(page, "shortcut-launcher").isVisible()
    find(page, "shortcut-category-CAPTURE").trigger()
    QTest.qWait(80)
    assert not find(page, "shortcut-launcher").isVisible() and find(page, "shortcut-screenshot").isVisible()
    page.goTo("bind-launcher")
    QTest.qWait(80)
    assert find(page, "shortcut-launcher").isVisible()
    page.goTo("motion")
    QTest.qWait(90)
    motion = find(page, "motion-gallery")
    replay = find(page, "motion-replay")
    assert motion and replay and not replay.isEnabled()
    # Old profiles supply neither new field; neutral defaults preserve the
    # prior response. Invalid imported values clamp and retain other keys.
    assert page.property("savedStyle").toVariant()["motionSpring"] == 1
    assert page.property("savedStyle").toVariant()["motionInertia"] == 0.5
    page.restorePhysics(99, -10)
    assert page.property("savedStyle").toVariant()["motionSpring"] == 1.35
    assert page.property("savedStyle").toVariant()["motionInertia"] == 0
    assert page.property("savedStyle").toVariant()["settingsTransition"] == "off"
    page.restorePhysics("invalid", "invalid")
    assert page.property("savedStyle").toVariant()["motionSpring"] == 1
    assert page.property("savedStyle").toVariant()["motionInertia"] == 0.5
    page.restoreCurve("invalid")
    assert page.property("compositorCurve") == "balanced"
    page.motion(True)
    base_response = 0.24 * (150 / 160) ** 2
    assert math.isclose(page.property("spring"), base_response, abs_tol=0.000001)
    assert math.isclose(page.property("damping"), 1.58 * math.sqrt(base_response), abs_tol=0.000001)
    replay.trigger()
    QTest.qWait(48)
    halfway = motion.property("phase")
    assert 0.31 <= halfway < 1
    replay.trigger()
    assert abs(motion.property("phase") - halfway) < 0.001
    QTest.qWait(300)
    assert motion.property("phase") == 1
    # Actual Settings route and keyboard-driven slider updates adjust the
    # production spring coefficients, not only the sample.
    old_spring = page.property("spring")
    page.goTo("motionSpring")
    QTest.qWait(120)
    spring = find(page, "motionSpring")
    assert spring.property("highlighted") and spring.property("currentValue") == 1
    QTest.keyClick(view, Qt.Key_End)
    QTest.qWait(60)
    assert spring.property("currentValue") == 1.35
    assert page.property("spring") > old_spring
    old_damping = page.property("damping")
    page.goTo("motionInertia")
    QTest.qWait(120)
    inertia = find(page, "motionInertia")
    assert inertia.property("highlighted")
    QTest.keyClick(view, Qt.Key_End)
    QTest.qWait(60)
    assert inertia.property("currentValue") == 1
    assert page.property("damping") < old_damping
    page.goTo("motionScale")
    QTest.qWait(120)
    assert find(page, "motionScale").property("highlighted")
    page.goTo("timing-curve")
    QTest.qWait(120)
    curve = find(page, "curve")
    assert curve.property("highlighted") and curve.property("currentValue") == "balanced"
    # Same choice handler used by the real ComboBox.
    curve.setChoice(2)
    assert page.property("compositorCurve") == "soft"

    page.goTo("motion")
    QTest.qWait(120)
    # Use a real pointer on the preview and a quick change of target. On a
    # mid-flight Gaming/reduced-motion transition the marker must snap.
    track = find(page, "motion-workspace-track")
    marker = find(page, "motion-workspace-marker")
    target = find(page, "motion-workspace-2")
    point = target.mapToScene(QPointF(target.width() / 2, target.height() / 2))
    QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, point.toPoint())
    assert track.property("currentIndex") == 2
    switch = find(page, "motion-switch-sample")
    point = switch.mapToScene(QPointF(switch.width() / 2, switch.height() / 2))
    QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, point.toPoint())
    assert switch.property("checked")
    # Change target before the first marker transition has finished.
    find(page, "motion-workspace-1").trigger()
    assert track.property("currentIndex") == 1
    page.game(True)
    QTest.qWait(50)
    assert not page.property("canMove")
    assert marker.property("bounds") == marker.property("destination")
    assert not replay.isEnabled()
    page.game(False)
    page.lowBattery(True)
    assert not page.property("canMove") and replay.isEnabled()
    page.lowBattery(False)
    page.edit("motionAmount", 0)
    assert not page.property("canMove") and replay.isEnabled()
    page.edit("motionAmount", 1)
    assert page.property("canMove")
    for width in (240, 380, 650):
        page.setWidth(width)
        QTest.qWait(80)
        assert track.width() <= width and target.width() > 0
    replay.trigger()
    page.motion(False)
    assert motion.property("phase") == 1

    find(page, "motion-preset-fluid").trigger()
    assert page.property("savedStyle").toVariant()["motionSpring"] == 0.8
    assert page.property("savedStyle").toVariant()["motionInertia"] == 0.75
    assert page.property("compositorCurve") == "soft"
    find(page, "motion-preset-off").trigger()
    assert page.property("savedStyle").toVariant()["motionSpring"] == 0.8
    assert page.property("savedStyle").toVariant()["motionInertia"] == 0.75
    assert not page.property("canMove")
    find(page, "motion-preset-zen").trigger()
    assert page.property("savedStyle").toVariant()["motionSpring"] == 1
    assert page.property("savedStyle").toVariant()["motionInertia"] == 0.5
    assert page.property("compositorCurve") == "balanced"
    assert not warnings, warnings

print("Settings previews: audio routing, custom EQ save/load, calculated response and bypass, weather states, responsive geometry, refresh, real-result launcher, session ranking, language selection, category filtering, live motion tuning and cancellation passed")
