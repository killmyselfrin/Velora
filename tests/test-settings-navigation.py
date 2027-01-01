"""Exercise the Settings page Loader, including immediate navigation with motion off."""
import os
from pathlib import Path
import runpy
import shutil
import tempfile
import time

os.environ.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
from PySide6.QtCore import Qt, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickItem, QQuickView
from PySide6.QtTest import QTest

app = QGuiApplication([])
fixture = runpy.run_path(str(Path(__file__).with_name("test-control-radios.py")))
source = fixture["SOURCE"]
single = fixture["singleton"]


with tempfile.TemporaryDirectory() as tmp:
    folder = Path(tmp)
    fixture["prepare"](folder)
    theme = folder / "ValoraTheme.qml"
    theme.write_text(theme.read_text().rstrip()[:-1] + 'property color error: "red"\n}')
    shutil.copy(source / "ValoraSettingsContentV3.qml", folder)
    shutil.copy(source / "ValoraFocusReveal.qml", folder)
    shutil.copy(source / "ValoraSettingsRouter.qml", folder)
    with (folder / "qmldir").open("a") as manifest:
        manifest.write("singleton ValoraSettingsRouter 1.0 ValoraSettingsRouter.qml\n")
    single(folder, "ValoraState", 'function setPrimaryOpen(key, shown) {}')
    single(folder, "ValoraSettingsPageRegistry", """
        readonly property var pages: [
            {key: "home", source: "Home.qml"},
            {key: "interface", source: "Appearance.qml"},
            {key: "widgets", source: "Widgets.qml"},
            {key: "bar", source: "Bar.qml"},
            {key: "services", source: "Section.qml"},
            {key: "notifications", source: "Section.qml"}
        ]
        function resolveRoute(page, control) { return {page, control} }
        function resolvePageIndex(key) { return pages.findIndex(page => page.key === key) }
    """)
    motion = folder / "ValoraMotion.qml"
    motion.write_text(motion.read_text().rstrip()[:-1] + """
        property bool enabled: false
        property int standard: 40
        property int relaxed: 65
    }""")
    (folder / "ValoraSettingsNavigation.qml").write_text("""
import QtQuick
Item {
    property var pages
    property int currentPage
    property bool compact
    property bool flyingHome
    readonly property Item homeMark: null
    signal pageRequested(int index)
    implicitWidth: compact ? 62 : 252
}
""")
    (folder / "ValoraSettingsPageHeader.qml").write_text("""
import QtQuick
Item {
    objectName: "header"
    property var pageInfo
    property string route: pageInfo?.key ?? ""
    property bool compact
    property int direction
}
""")
    for title in ("Home", "Appearance", "Widgets", "Bar", "Section"):
        body = ('property string sectionKey: ""; function openSection(key, target) '
                '{ sectionKey = key; control = target }' if title == "Section"
                else 'function goTo(target) { control = target }')
        (folder / f"{title}.qml").write_text("""
import QtQuick
Item {
    objectName: "%s"
    property string control: ""
    property string initialControl: ""
    %s
}
""" % (title, body))
    (folder / "Check.qml").write_text("""
import QtQuick
ValoraSettingsContentV3 {
    width: 900; height: 600
    property bool animate: false
    onAnimateChanged: ValoraMotion.enabled = animate
    function request(key: string, target: string): void {
        ValoraSettingsRouter.request(key, target)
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
    header = page.findChild(QQuickItem, "header")

    def verify(key, title, target=""):
        deadline = time.monotonic() + 2
        while time.monotonic() < deadline:
            QTest.qWait(8)
            body = page.findChild(QQuickItem, title)
            if (header.property("route") == key and body and body.property("control") == target
                    and page.property("pageReady") and body.isVisible()):
                if title == "Section":
                    assert body.property("sectionKey") == key
                if title == "Appearance":
                    assert body.property("initialControl") == target
                return
        raise AssertionError((header.property("route"), title, target, warnings))

    verify("home", "Home")
    page.setHeight(0)
    page.request("services", "terminal")
    QTest.qWait(40)
    assert page.property("waitingForGeometry") and page.property("pendingControl") == "terminal"
    page.setHeight(600)
    verify("services", "Section", "terminal")
    assert not page.property("waitingForGeometry")
    for animate in (False, True):
        page.setProperty("animate", animate)
        for key, title, target in [
            ("widgets", "Widgets", "desktopWidgetTimer"),
            ("bar", "Bar", "barStylePreset"),
            ("bar", "Bar", "barModuleLayout"),
            ("interface", "Appearance", "appTransparency"),
            ("services", "Section", "terminal"),
            ("notifications", "Section", "uiSounds"),
        ]:
            page.request(key, target)
            verify(key, title, target)
        for key in ("home", "widgets", "interface", "bar"):
            page.request(key, "barWinter" if key == "bar" else "")
        verify("bar", "Bar", "barWinter")
    assert not warnings, warnings
    view.close()

print("Settings header, loaded page and requested control agree with motion on and off")

# Real section loader, panel groups and capture cards. Substitute desktop
# services so keyboard activation can be tested without recording a screen.
with tempfile.TemporaryDirectory() as tmp:
    folder = Path(tmp)
    fixture["prepare"](folder)
    for name in ("SettingsSectionPage", "SettingsTabs", "ActionButton", "SettingsControlRow",
                 "SettingsSummary", "Slider", "Switch", "SettingsChoice", "BarStudio",
                 "BarStudioShell", "BarAppearanceSettings", "Divider", "CaptureSettings"):
        shutil.copy(source / f"Valora{name}.qml", folder)
    for name in ("ValoraSettingsPageRegistry", "ValoraSettingsSectionRegistry", "ValoraBarModuleRegistry"):
        shutil.copy(source / f"{name}.qml", folder)
        with (folder / "qmldir").open("a") as out:
            out.write(f"singleton {name} 1.0 {name}.qml\n")
    shutil.copy(source / "ValoraShortcuts.js", folder)
    single(folder, "ValoraActionRegistry", "function hotCornerOptions() { return [] }")
    single(folder, "ValoraUiFeedback", "function play(effect) {}")
    single(folder / "Quickshell", "Quickshell", """
        property var screens: [{name:"DP-1"}]
        function env(key) { return "" }
    """)
    for name in ("BarPreview", "BarStyles", "BarLayoutEditor", "WinterSettings"):
        (folder / f"Valora{name}.qml").write_text("""
import QtQuick
Item {
    property string wallpaperPreviewUrl
    property string orientation
    property string wallpaper
    property string outputName
    property var previewLayout
    property var draft: null
    property bool previewOnly: false
    property string target
    implicitHeight: 84
}""")

    def extend(path, content):
        path.write_text(path.read_text().rstrip()[:-1] + "\n" + content + "\n}")

    services = folder / "qs/modules/valora/services"
    single(folder, "ValoraState", "property bool screenLocked: false\nproperty bool authenticating: false")
    single(services.parent / "config", "ValoraPaths", """
        property string videos: "/Videos"
        property string pictures: "/Pictures"
        property string home: "/home"
        function join(a, b) { return a + "/" + b }
    """)
    single(services, "ValoraRecorder", """
        property int starts: 0
        property bool available: true
        property bool soundAvailable: true
        property bool screenshotAvailable: true
        property bool externalRecording: false
        property bool recording: false
        property bool busy: false
        property bool stopping: false
        function startRegion(withSound) { ++starts }
        function refreshExternalState() {}
    """)
    single(services, "ValoraTools", """
        property var capture: ({})
        property bool ready: true
        property bool checking: false
        property int checks: 0
        function refresh() { ++checks }
    """)
    extend(folder / "ValoraMotion.qml", "property int standard: 0")
    extend(folder / "ValoraTheme.qml", """
        property int spacingLarge: 16
        property int panelPadding: 14
        property color error: "red"
    """)
    extend(folder / "qs/modules/valora/config/ValoraConfig.qml", """
        property bool captureSave: false
        property bool captureNotification: true
        property var keybinds: ({})
        property var lastControlEdit: null
        property bool barBottom: false
        property bool barRight: false
        property bool barVertical: false
        property bool barShadow: false
        property bool barShowBackground: true
        property int barModuleSpacing: 4
        property int barHeight: 46
        property int barRadius: 12
        property real barOpacity: 1
        property int barEdgeMargin: 5
        property int barHorizontalPadding: 9
        property string barGroupStyle: "pills"
        property string barSurfaceStyle: "hug"
        property string barStylePreset: "custom"
        property var barScreenList: []
        property color wallpaperFlowColorA: "red"
        property color wallpaperFlowColorB: "blue"
    """)
    (folder / "Panel.qml").write_text("""
import QtQuick
import qs.modules.valora.config
import qs.modules.valora.services
ValoraSettingsSectionPage {
    width: 660
    height: 340
    readonly property bool shadow: ValoraConfig.barShadow
    readonly property int gap: ValoraConfig.barModuleSpacing
    readonly property bool saving: ValoraConfig.captureSave
    readonly property int starts: ValoraRecorder.starts
    readonly property int checks: ValoraTools.checks
    function disableRecorder(): void { ValoraRecorder.available = false }
    function reachable(): bool {
        if (!revealTarget?.visible) return false
        let child = revealTarget.Window.window.activeFocusItem
        while (child && child !== revealTarget) child = child.parent
        let view = revealTarget.parent
        while (view && !(view instanceof Flickable)) view = view.parent
        if (!view || !child) return false
        const top = revealTarget.mapToItem(view, 0, 0).y
        return top >= -1 && top + revealTarget.height <= view.height + 1
    }
}
""")
    view = QQuickView()
    view.engine().addImportPath(tmp)
    warnings = []
    view.engine().warnings.connect(lambda errors: warnings.extend(e.toString() for e in errors))
    view.setSource(QUrl.fromLocalFile(str(folder / "Panel.qml")))
    view.show()
    page = view.rootObject()
    assert page, warnings

    def follow(section, target):
        page.openSection(section, target)
        # Both focus and the polished Flickable must settle before the 1100 ms
        # highlight fades. Keep checking while the previous group reflows.
        deadline = time.monotonic() + 0.9
        while time.monotonic() < deadline:
            QTest.qWait(8)
            if page.property("highlightedControl") == target and page.reachable():
                break
        for _ in range(5):
            QTest.qWait(10)
            assert page.reachable(), (page.width(), section, target, warnings)
        assert page.property("highlightedControl") == target

    for width in (660, 380, 930):
        page.setWidth(width)
        # A newer request wins even before the old group's layout has settled.
        page.openSection("bar", "barModuleSpacing")
        page.openSection("bar", "barEdgeMargin")
        for target in ("barShadow", "barModuleSpacing", "barShadow", "barEdgeMargin", "barHeight"):
            follow("bar", target)
            if target == "barShadow":
                before = page.property("shadow")
                QTest.keyClick(view, Qt.Key_Space)
                assert page.property("shadow") != before
            if target == "barModuleSpacing":
                before = page.property("gap")
                QTest.keyClick(view, Qt.Key_Right)
                assert page.property("gap") == before + 1
        follow("bar", "barVertical")

    # Space must activate the new action without editing the last toggle.
    for count, width in enumerate((655, 375), start=1):
        page.setWidth(width)
        follow("screenshot", "captureSave")
        follow("screenshot", "recording")
        QTest.keyClick(view, Qt.Key_Space)
        assert page.property("starts") == count and not page.property("saving")
        follow("screenshot", "captureTools")
        QTest.keyClick(view, Qt.Key_Return)
        assert page.property("checks") == count and not page.property("saving")

    # An unavailable recorder must leave focus in its own card. The sound
    # option and the next card still accept Tab, but neither should fire.
    page.disableRecorder()
    follow("screenshot", "captureSave")
    follow("screenshot", "recording")
    QTest.keyClick(view, Qt.Key_Return)
    assert not page.property("saving")
    assert page.property("starts") == page.property("checks") == 2
    # A short viewport may not fit the full action card. Its actual focused
    # button still has to land on screen; an input on the old form must not
    # be reached by mistake.
    page.setWidth(375)
    page.setHeight(85)
    page.openSection("screenshot", "captureTools")
    QTest.qWait(120)
    target = page.property("revealTarget")
    focus = view.activeFocusItem()
    assert target and focus and target.height() > page.height(), (target, focus, warnings)
    position = focus.mapToItem(page, 0, 0)
    assert position.y() >= -1 and position.y() + focus.height() <= page.height() + 1, (position, focus.height())
    QTest.keyClick(view, Qt.Key_Return)
    assert page.property("checks") == 3 and not page.property("saving")

    assert not warnings, warnings
    view.close()

print("Deep links focus the requested panel editor or capture action without editing stale controls")
