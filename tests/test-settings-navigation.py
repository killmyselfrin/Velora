"""Exercise the Settings page Loader, including immediate navigation with motion off."""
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
        property int easeExit: Easing.InQuad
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
