"""Exercise the actual seasonal coordinator, greeting, and passive snow brush in Qt."""
import os
from pathlib import Path
import runpy
import shutil
import tempfile

os.environ.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
from PySide6.QtCore import QPoint, Qt, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest

app = QGuiApplication([])
fx = runpy.run_path(str(Path(__file__).with_name("test-control-radios.py")))
source, single = fx["SOURCE"], fx["singleton"]


def extend(file, properties):
    file.write_text(file.read_text().rstrip()[:-1] + properties + "\n}")


with tempfile.TemporaryDirectory() as tmp:
    folder = Path(tmp)
    fx["prepare"](folder)
    module = folder / "qs/modules/valora"
    for name in ("ValoraBarWinter.qml", "ValoraSnow.js", "ValoraNewYearScene.qml",
                 "ValoraTimeSource.qml", "ValoraSeasonalCalendar.js"):
        shutil.copy(source / name, folder)
    single(module / "services", "ValoraTools", "function has(tool) { return false }")
    extend(folder / "ValoraTheme.qml", """
        property color winterGold: "gold"
        property color winterFrost: "snow"
        property bool dark: true
    """)
    extend(module / "config/ValoraConfig.qml", """
        property bool ready: true
        property bool barWinter: false
        property bool barCanvasPainter: true
        property bool barSnow: true
        property bool barLights: true
        property bool barNewYearIntro: true
    """)
    single(module / "config", "ValoraPaths",
           'property string stateDirectory: ""; function join(a, b) { return b }')
    single(module / "services", "ValoraMonitorManager", 'property bool pending: false')
    single(folder, "Quickshell", 'property var screens: ["screen"]')
    single(folder, "ValoraState", 'property bool screenLocked: false; property bool authenticating: false; property bool settingsOpen: false')
    single(folder, "ValoraStartupState", 'property bool started: true; property bool introVisible: false')
    single(module / "config", "ValoraLocale", "property bool ready: true")
    single(folder, "ValoraContext", """
        property bool camera: false
        property bool microphone: false
        property bool recording: false
    """)
    policy = (source / "ValoraSeasonalEvents.qml").read_text()
    policy = policy.replace("pragma Singleton", "").replace("import Quickshell.Io", "")
    policy = policy.replace("import Quickshell", "").replace("Singleton {", "Item {")
    # Replace filesystem and process I/O only. Don't depend on today's date.
    start = policy.index("    ValoraUserFile {")
    end = policy.index("    ValoraTimeSource {")
    policy = policy[:start] + """
    property string saved: ""
    QtObject {
        id: stateFile
        function setText(contents) { root.saved = contents }
    }
    """ + policy[end:]
    policy = policy.replace("new Date()", "new Date(2027, 0, 1, 0, 0)").replace("root.checkAt(now)", "root.checkNow()")
    (folder / "Calendar.qml").write_text(policy)
    (folder / "Check.qml").write_text("""
import QtQuick
import qs.modules.valora.config
import qs.modules.valora.services

Item {
    id: win
    width: 800
    height: 540
    property int taps: 0
    property int presentations: 0
    property int closed: 0
    property bool vertical: false
    Calendar { id: policy }
    function check(ok, text): void { if (!ok) throw Error(text) }
    function verify(): bool {
        policy.ready = policy.stateDirectoryReady = true
        policy.checkNow()
        check(!policy.celebrationVisible, "winter is opt-in")
        policy.previewCelebration()
        policy.acknowledgePresentation()
        check(policy.activeEventKey === "preview" && policy.saved === "", "preview consumed event")
        policy.dismissCelebration()
        ValoraConfig.barNewYearIntro = false
        ValoraConfig.barWinter = true
        policy.checkNow()
        check(!policy.celebrationVisible, "disabled greeting")
        ValoraState.screenLocked = true
        ValoraConfig.barNewYearIntro = true
        policy.checkNow()
        check(!policy.celebrationVisible, "locked")
        ValoraState.screenLocked = false
        check(policy.celebrationVisible && !policy.saved, "not yet drawn")
        ValoraState.settingsOpen = true
        check(!policy.celebrationVisible, "automatic greeting over settings")
        policy.previewCelebration()
        check(policy.celebrationVisible && !policy.sceneBlocked, "preview from winter settings")
        policy.acknowledgePresentation()
        check(policy.activeEventKey === "preview" && !policy.saved, "preview consumed midnight")
        ValoraState.screenLocked = true
        check(!policy.celebrationVisible, "preview survived lock")
        ValoraState.screenLocked = false
        policy.checkNow()
        check(!policy.celebrationVisible && !policy.saved, "greeting before settings closed")
        ValoraState.settingsOpen = false
        check(policy.celebrationVisible, "automatic event should resume")
        for (const [service, key] of [[ValoraState,"authenticating"], [ValoraStartupState,"introVisible"],
                [ValoraState,"screenLocked"], [ValoraContext,"recording"], [ValoraContext,"camera"],
                [ValoraContext,"microphone"], [ValoraPerformance,"gameModeActive"], [ValoraMonitorManager,"pending"]]) {
            service[key] = true
            policy.previewCelebration()
            policy.acknowledgePresentation()
            check(!policy.celebrationVisible && !policy.saved, key)
            service[key] = false
            check(policy.celebrationVisible, key + " recovery")
        }
        check(policy.activeYear === 2027, "unexpected year")
        policy.acknowledgePresentation()
        check(policy.saved.trim() === "last-presented=new-year:2027", "marker")
        policy.dismissCelebration()
        policy.parseState(policy.saved)
        policy.checkNow()
        check(!policy.celebrationVisible, "duplicate greeting")
        return true
    }

    MouseArea { anchors.fill: parent; onClicked: ++win.taps }
    ValoraBarWinter {
        id: brush
        width: win.vertical ? 48 : 500
        height: win.vertical ? 500 : 48
        vertical: win.vertical
    }
    function fallback(): bool {
        brush.visible = false
        const quiet = !brush.active && !brush.animated && !brush.accelerated
        brush.visible = true
        return quiet && brush.active && !brush.accelerated
    }
    function sample(): real { return brush.field.drift[50] }
    function showGreeting(animate: bool): void {
        ValoraMotion.transformMotionEnabled = animate
        sceneLoader.active = true
    }
    Loader {
        id: sceneLoader
        anchors.fill: parent
        active: false
        focus: true
        sourceComponent: ValoraNewYearScene {
            year: 2027
            picture: ""
            onPresented: ++win.presentations
            onClosed: { ++win.closed; sceneLoader.active = false }
        }
    }
}
""")

    view = QQuickView()
    view.engine().addImportPath(tmp)
    warnings = []
    view.engine().warnings.connect(lambda errors: warnings.extend(e.toString() for e in errors))
    view.setSource(QUrl.fromLocalFile(str(folder / "Check.qml")))
    view.show()
    QTest.qWait(120)
    page = view.rootObject()
    assert page and page.verify() and page.fallback(), warnings
    for i, vertical in enumerate((False, True)):
        page.setProperty("vertical", vertical)
        QTest.qWait(30)
        assert page.sample() > 0
        for offset in (32, 90, 449):
            QTest.mouseMove(view, QPoint(27, offset) if vertical else QPoint(offset, 27))
            QTest.qWait(16)
        assert page.sample() == 0, page.sample()
        QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, QPoint(21, 21))
        assert page.property("taps") == i + 1
    page.showGreeting(False)
    QTest.qWait(100)
    assert page.property("presentations") == 1
    QTest.keyClick(view, Qt.Key_Space)
    assert page.property("closed") == 1
    page.showGreeting(True)
    QTest.qWait(200)
    QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, QPoint(363, 256))
    QTest.qWait(400)
    assert page.property("closed") == 2 and page.property("presentations") == 2, (page.property("closed"),page.property("presentations"),page.property("taps"),warnings)
    assert page.property("taps") == 2
    assert not warnings, warnings
    view.close()
print("Seasonal gates, once-only delivery, keyboard, click-through and both brush axes passed")
