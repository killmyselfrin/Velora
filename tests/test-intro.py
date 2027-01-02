#!/usr/bin/env python3
"""Actual native entry scene and startup policy with filesystem/session fixtures."""
import os
import shutil
import tempfile
from pathlib import Path

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
from PySide6.QtCore import QObject, QPointF, QUrl, Qt, qInstallMessageHandler
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest

source = Path(__file__).resolve().parents[1] / "modules/valora"
app = QGuiApplication([])
warnings = []
qInstallMessageHandler(lambda kind, context, text: warnings.append(text))


def single(folder, name, properties):
    folder.mkdir(parents=True, exist_ok=True)
    (folder / f"{name}.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject {\n" + properties + "\n}\n")
    with (folder / "qmldir").open("a") as out:
        out.write(f"singleton {name} 1.0 {name}.qml\n")


with tempfile.TemporaryDirectory() as tmp:
    folder = Path(tmp)
    for name in ("ValoraIntroScene.qml", "ValoraDesktopVelaWidget.qml"):
        shutil.copy(source / name, folder)
    single(folder, "ValoraTheme", '''
        property color background: "#1d1d2b"
        property color backgroundElevated: "#242437"
        property color accent: "#d2afff"
        property color accentBlue: "#89d4e8"
        property color text: "#e2e1f8"
        property color textMuted: "#bdbcd6"
        property color borderStrong: "#64c7c6ee"
        property color surfaceRaised: "#322d43"
        property color surfaceHover: "#3e3654"
        property string interfaceFont: "Sans Serif"
    ''')
    single(folder, "ValoraMotion", 'property bool panelTransformEnabled: true; property bool transformMotionEnabled: panelTransformEnabled')
    single(folder, "ValoraState", 'property bool screenLocked: false')
    config = folder / "qs/modules/valora/config"
    single(config, "ValoraConfig", 'property bool ready: true')
    single(config, "ValoraLocale", 'property bool ready: true')
    single(config, "ValoraPaths", 'property string stateDirectory: ""; function join(a, b) { return b }')
    # The actual startup code is evaluated with only Quickshell-specific file
    # IO removed; state transitions and persisted marker content stay intact.
    policy = (source / "ValoraStartupState.qml").read_text()
    policy = policy.replace("pragma Singleton", "").replace("import Quickshell.Io", "")
    policy = policy.replace("import Quickshell", "").replace("import qs.modules.valora.services", "")
    policy = policy.replace("Singleton {", "Item {")
    start = policy.index("    ValoraUserFile {")
    end = policy.index("    Connections {", start)
    policy = policy[:start] + '''
    property string saved: ""
    QtObject {
        id: stateFile
        function setText(contents) { root.saved = contents }
    }
    ''' + policy[end:]
    (folder / "Policy.qml").write_text(policy)
    (folder / "Check.qml").write_text('''
import QtQuick
Item {
    id: win
    width: 900; height: 650
    property bool motion: true
    property bool showing: true
    property int closed: 0
    property bool policyPassed: false
    function check(ok, text): void { if (!ok) throw Error(text) }
    Policy { id: policy }
    function verifyPolicy(): void {
        // A locked start cannot consume the first-run marker.
        ValoraState.screenLocked = true
        policy.initialize("", true)
        check(policy.started && policy.waitingForUnlock && !policy.introVisible, "locked startup")
        ValoraState.screenLocked = false
        check(policy.introVisible && !policy.introSeen && !policy.saved.length, "unlock presentation")
        ValoraState.screenLocked = true
        check(!policy.introVisible && policy.waitingForUnlock && !policy.introSeen, "interrupted intro")
        ValoraState.screenLocked = false
        check(policy.introVisible, "resumed intro")
        policy.finishIntro()
        check(policy.introSeen && !policy.introVisible && policy.saved === "intro-seen\\n", "persisted completion")
        // First-run low-motion policy skips the overlay; a manual replay
        // still opens a static, immediately dismissible welcome scene.
        ValoraMotion.panelTransformEnabled = false
        policy.introSeen = false
        policy.presentIntroOrContinue()
        check(policy.introSeen && !policy.introVisible, "low-motion skip")
        policy.replayIntro()
        check(policy.introVisible && !policy.introSeen, "explicit replay")
        policy.setIntroEnabled(false)
        check(!policy.introVisible && policy.saved.indexOf("intro-disabled") >= 0, "disable clears intro")
        ValoraMotion.panelTransformEnabled = true
        policyPassed = true
    }
    Component.onCompleted: verifyPolicy()
    ValoraIntroScene {
        id: entry
        objectName: "entry"
        anchors.fill: parent
        shown: win.showing
        visible: shown
        animate: win.motion
        onDismissed: {
            win.closed++
            win.showing = false
        }
    }
}
''')
    view = QQuickView()
    view.engine().addImportPath(str(folder))
    view.setResizeMode(QQuickView.SizeRootObjectToView)
    view.setSource(QUrl.fromLocalFile(str(folder / "Check.qml")))
    assert view.status() == QQuickView.Ready, view.errors()
    view.show()
    root = view.rootObject()
    entry = root.findChild(QObject, "entry")
    scene = root.findChild(QObject, "entryScene")
    action = root.findChild(QObject, "entryContinue")
    assert root.property("policyPassed"), warnings
    # Optional module is intentionally not copied. Software rendering never loads it.
    entry.setProperty("enhancedMotion", True)
    QTest.qWait(20)
    assert not entry.findChild(QObject, "entryVelaReveal").property("active")
    entry.setProperty("picture", QUrl.fromLocalFile(str(source.parents[1] / "assets/wallpapers/nature/08-path.jpg")))
    backdrop = root.findChild(QObject, "entryBackdrop")
    QTest.qWait(250)
    assert entry.property("wallpaperReady"), "wallpaper still did not load"
    QTest.qWait(120)
    # Lock/output loss halfway through a reveal cannot acknowledge it.
    root.setProperty("showing", False)
    QTest.qWait(250)
    assert root.property("closed") == 0
    assert backdrop.property("source").isEmpty(), "hidden overlay retains wallpaper"
    root.setProperty("showing", True)
    QTest.qWait(1050)
    assert entry.property("revealProgress") == 1 and root.property("closed") == 0
    # Normal, narrow and portrait orientations all keep the action visible.
    for width, height in [(1280, 720), (480, 320), (540, 860)]:
        view.resize(width, height)
        QTest.qWait(80)
        assert scene.width() * scene.scale() <= width - 30
        assert scene.height() * scene.scale() <= height - 30
        if os.environ.get("VALORA_TEST_RENDER") and width == 1280:
            view.grabWindow().save("/tmp/valora-intro-fixture.png")
    # Any key and click on the real action immediately exit in reduced motion.
    root.setProperty("motion", False)
    entry.forceActiveFocus()
    QTest.keyClick(view, Qt.Key_Space)
    assert root.property("closed") == 1
    root.setProperty("showing", True)
    QTest.qWait(50)
    pt = action.mapToScene(QPointF(action.width() / 2, action.height() / 2))
    QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, pt.toPoint())
    assert root.property("closed") == 2
    root.setProperty("showing", True)
    QTest.qWait(50)
    QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, QPointF(3, 3).toPoint())
    assert root.property("closed") == 3
    # An interrupted fade never fires the completion signal; a later reveal
    # remains dismissible, even if motion is disabled mid-exit.
    root.setProperty("motion", True)
    root.setProperty("showing", True)
    QTest.qWait(60)
    QTest.keyClick(view, Qt.Key_Escape)
    QTest.qWait(30)
    root.setProperty("showing", False)
    QTest.qWait(260)
    assert root.property("closed") == 3
    root.setProperty("showing", True)
    QTest.qWait(60)
    QTest.keyClick(view, Qt.Key_Return)
    QTest.qWait(30)
    root.setProperty("motion", False)
    assert root.property("closed") == 4
    assert not warnings, "\n".join(warnings)
print("PASS: startup waits for unlock, persists only after dismissal, honors reduced motion; native entry scene adaptive geometry, actual pointer/key actions, cancellation and finite animations")
