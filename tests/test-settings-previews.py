"""Measure purpose-built Settings previews with isolated, synthetic service data."""
import os
from pathlib import Path
import runpy
import shutil
import tempfile

os.environ.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
from PySide6.QtCore import QUrl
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
    for name in ("SettingsPreview", "SettingsSummary", "SettingsDevices", "TimeSource", "ForecastStrip", "SettingsLanguage",
                 "SettingsPreferences", "SettingsFilter", "SettingsTabs", "SettingsControlRow",
                 "Slider", "Switch", "SettingsChoice", "Divider"):
        shutil.copy(source / f"Valora{name}.qml", folder)
    shutil.copy(source / "ValoraShortcuts.js", folder)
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
    extend(folder / "ValoraMotion.qml", "property int standard: 0; property int selectionTravel: 0")
    # Quickshell's native icon provider is not available in offscreen Qt.
    (folder / "ValoraAdaptiveIcon.qml").write_text("""
import QtQuick
Item { property string iconSource; property int iconSize; implicitWidth: iconSize; implicitHeight: iconSize }
""")
    (folder / "ValoraNotificationCard.qml").write_text("""
import QtQuick
Item { property var notification; implicitHeight: 40 }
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
            layerMs: 200, fadeMs: 120, workspaceDistance: 14})
        property var lastControlEdit: null
        function sanitizeStyle(value) { return value }
        function sanitizeAnimations(value) { return value }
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
    cfg.write_text(cfg.read_text().replace("property var style: ({})", 'property var style: ({motionScale: 1, motionAmount: 1, settingsTransition: "off"})'))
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
ValoraSettingsPreferences {
    width: 650; height: 620
    function motion(on: bool): void {
        ValoraMotion.panelMotionEnabled = on
        ValoraMotion.transformMotionEnabled = on
    }
}
""")

    view = QQuickView()
    view.engine().addImportPath(str(folder))
    # The audio and radios panels share a lazy loader. A broken artwork
    # binding must fail this test even when the preview opens on Weather.
    devices = QQmlComponent(view.engine(), QUrl.fromLocalFile(str(folder / "ValoraSettingsDevices.qml")))
    assert devices.isReady(), devices.errorString()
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
    page.motion(True)
    replay.trigger()
    assert motion.property("phase") < 1
    QTest.qWait(260)
    assert motion.property("phase") == 1
    replay.trigger()
    page.motion(False)
    assert motion.property("phase") == 1
    assert not warnings, warnings

print("Settings previews: weather states, responsive geometry, refresh, real-result launcher, session ranking, language selection, category filtering, finite motion and cancellation passed")
