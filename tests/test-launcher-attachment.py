"""Actual launcher coordinator/field, using a fixture layer host and services."""
import os
from pathlib import Path
import re
import runpy
import shutil
import tempfile

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")

from PySide6.QtCore import QMetaObject, Qt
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


app = QGuiApplication([])
engine = QQmlApplicationEngine()
warnings = []
engine.warnings.connect(lambda items: warnings.extend(w.toString() for w in items))
with tempfile.TemporaryDirectory() as tmp:
    folder = Path(tmp)
    fixtures["prepare"](folder)
    prepare_chrome(folder)
    for name in ("State", "SurfaceRegistry", "BarModuleRegistry", "LauncherSearchBar",
                 "LauncherResultsView", "LauncherModeBar", "LauncherFooter"):
        shutil.copy(source / f"Valora{name}.qml", folder)
    with (folder / "qmldir").open("a") as out:
        for name in ("State", "SurfaceRegistry", "BarModuleRegistry"):
            out.write(f"singleton Valora{name} 1.0 Valora{name}.qml\n")
    model = folder / "qs/modules/valora/models"
    helper = folder / "qs/modules/valora/helpers"
    model.mkdir(parents=True)
    helper.mkdir(parents=True)
    shutil.copy(source / "models/ValoraSelectionModel.qml", model)
    shutil.copy(source / "helpers/ValoraUtils.qml", helper)
    (model / "qmldir").write_text("ValoraSelectionModel 1.0 ValoraSelectionModel.qml\n")
    (helper / "qmldir").write_text("singleton ValoraUtils 1.0 ValoraUtils.qml\n")

    # Preserve the actual launcher presentation and state. Remove only native
    # layer-shell operations, substitute screen geometry for the host, and
    # name the two objects the fixture must inspect.
    raw = (source / "ValoraLauncher.qml").read_text()
    raw = re.sub(r"^import Quickshell.*\n", "", raw, flags=re.M)
    raw = raw.replace("Scope {", "Item {", 1).replace("PanelWindow {", "Item {", 1)
    raw = raw.replace("        screen: root.focusedScreen", "        property var screen: root.focusedScreen")
    raw = re.sub(r"^        (exclusionMode|exclusiveZone):.*\n", "", raw, flags=re.M)
    raw = re.sub(r"        mask: Region \{.*?\n        \}\n", "", raw, count=1, flags=re.S)
    raw = raw.replace('        color: "transparent"\n', "", 1)
    raw = re.sub(r"        WlrLayershell.namespace:.*?WlrKeyboardFocus.None\n", "", raw, count=1, flags=re.S)
    raw = raw.replace("        anchors.top: true\n", """        objectName: "layer"
        width: implicitWidth
        height: implicitHeight
        x: Math.floor((root.focusedScreen.width - width) / 2)
        y: margins.top
""", 1)
    raw = raw.replace("        margins.top: root.dockedToIsland", "        property real topMargin: root.dockedToIsland", 1)
    needle = "            : ValoraTheme.barHeight + ValoraTheme.spacingSmall\n"
    raw = raw.replace(needle, needle + "        readonly property var margins: ({top: topMargin})\n", 1)
    raw = raw.replace("            id: launcherSurface\n", '            id: launcherSurface\n            objectName: "surface"\n', 1)
    raw = raw.replace("                    id: resultsView\n", '                    id: resultsView\n                    objectName: "results"\n', 1)
    (folder / "ValoraLauncher.qml").write_text(raw)

    config = folder / "qs/modules/valora/config"
    extend(config / "ValoraConfig.qml", """
        property int barHeight: 43
        property int launcherWidth: 620
        property int launcherResults: 5
        property bool barVertical: false
        property bool barBottom: false
        property bool barShowBackground: true
        property bool contextIslandEnabled: true
        property string barSurfaceStyle: "hug"
        property string barStylePreset: "mosaic"
        property var barScreenList: []
        property var barOutputLayouts: ({})
        property var barModuleLayout: ({left:["launcher"], center:["context"], right:["clock"]})
    """)
    services = folder / "qs/modules/valora/services"
    singleton(services, "ValoraUiFeedback", "function play(key) {}")
    singleton(folder, "ValoraContext", "property bool privacyActive: false")
    singleton(folder, "ValoraSearch", """
        property string query: ""
        readonly property string body: query
        property string mode: "app"
        property int modeIndex: 0
        property string hint: ""
        readonly property bool clipboardMode: mode === "clipboard"
        property var modes: [{prefix:"",label:"Apps",icon:"apps"}]
        property var results: [{name:"Fixture app",iconType:"material",iconName:"apps",comment:"Test",verb:"Open"}]
        function browseResults(count) { return results.slice(0,count) }
    """)
    singleton(folder, "Quickshell", """
        property var screens: [{name:"DP-1",width:1280,height:720},{name:"DP-2",width:853,height:480}]
    """)
    singleton(folder, "Hyprland", """
        property var focusedMonitor: ({name:"DP-1"})
        function monitorFor(screen) { return ({activeWorkspace:{hasFullscreen:false}}) }
    """)
    singleton(folder, "ValoraFocusGrab", """
        signal dismissed()
        function addDismissable(win) {}
        function removeDismissable(win) {}
    """)
    extend(folder / "ValoraMotion.qml", """
        property bool conserving: false
        property int panelHoldDuration: 1000
    """)
    extend(folder / "ValoraTheme.qml", """
        property int barHeight: 44
        property int panelPadding: 14
    """)
    # The fixture has no GPU/Wayland/QtMultimedia. The real Loader evaluates
    # its actual software gate; it must never instantiate the optical texture.
    (folder / "ValoraGlassBackdrop.qml").write_text("""import QtQuick
Item {
    property bool transientPanel
    property string outputName
    property size viewport
    property point offset
    property real paneRadius
    property vector4d paneCorners
    property vector4d paneJoins
    property vector4d coatingJoins
    property bool ready: false
    property bool fallback: false
    Component.onCompleted: { throw Error("optical texture loaded in the software fixture") }
}
""")
    (folder / "ValoraAdaptiveIcon.qml").write_text("""import QtQuick
Item {
    property string iconSource
    property int iconSize
    property color fallbackColor
}
""")

    (folder / "Check.qml").write_text("""import QtQuick
import qs.modules.valora.config
import "ValoraPanelPlacement.js" as Placement
Window {
    id: win
    visible: true
    width: 1280
    height: 720
    color: "#10141a"
    readonly property bool opened: ValoraState.launcherOpen
    readonly property real reveal: ValoraState.launcherReveal
    readonly property string query: ValoraSearch.query
    readonly property bool docked: launcher.dockedToIsland
    readonly property real islandWidth: launcher.islandWidth
    readonly property real attachmentTop: Placement.launcherAttachmentTop(launcher.dockGeometry, reveal)
    readonly property int expectedSeam: Math.round(islandWidth + 2 * launcher.launcherFlare)
    ValoraLauncher { id: launcher; anchors.fill: parent }
    function crowdedResults(prefix) {
        return Array.from({length: 8}, (_, i) => ({name:prefix+i,iconType:"material",iconName:"apps",comment:"Test",verb:"Open"}))
    }
    function openCrowded() {
        Quickshell.screens = [{name:"DP-1",width:1280,height:720},{name:"DP-2",width:853,height:320}]
        Hyprland.focusedMonitor = ({name:"DP-2"})
        ValoraState.setLauncherIslandWidth("DP-2", 151)
        ValoraConfig.launcherResults = 8
        ValoraSearch.results = crowdedResults("Initial ")
        ValoraMotion.panelMotionEnabled = true
        ValoraMotion.panelEnterDuration = 150
        ValoraState.setPrimaryOpen("launcher", true)
    }
    function updateCrowded() { ValoraSearch.results = crowdedResults("Live ") }
    function restoreFixture() {
        Quickshell.screens = [{name:"DP-1",width:1280,height:720},{name:"DP-2",width:853,height:480}]
        Hyprland.focusedMonitor = ({name:"DP-1"})
        ValoraConfig.launcherResults = 5
        ValoraSearch.results = [{name:"Fixture app",iconType:"material",iconName:"apps",comment:"Test",verb:"Open"}]
        ValoraMotion.panelMotionEnabled = false
    }
    function openFirst() {
        ValoraState.setLauncherIslandWidth("DP-1", 260)
        ValoraState.setLauncherIslandWidth("DP-2", 151)
        ValoraState.setPrimaryOpen("launcher", true)
    }
    function openOther() {
        Hyprland.focusedMonitor = ({name:"DP-2"})
        ValoraState.setPrimaryOpen("launcher", true)
    }
    function disableDock() { ValoraConfig.barVertical = true }
    function enableDock() { ValoraConfig.barVertical = false }
    function forgetOther() { ValoraState.setLauncherIslandWidth("DP-2", 0) }
    function oversize() { ValoraState.setLauncherIslandWidth("DP-2", 800) }
    function restoreOther() { ValoraState.setLauncherIslandWidth("DP-2", 151) }
    function useMotion() {
        ValoraMotion.panelMotionEnabled = true
        ValoraMotion.panelEnterDuration = 150
        ValoraMotion.panelExitDuration = 500
    }
    function closeSearch() { ValoraState.setPrimaryOpen("launcher", false) }
    function reopen() { ValoraState.setPrimaryOpen("launcher", true) }
}
""")

    engine.addImportPath(str(folder))
    engine.load(str(folder / "Check.qml"))
    assert engine.rootObjects(), "\n".join(warnings)
    window = engine.rootObjects()[0]
    layer = window.findChild(QQuickItem, "layer")
    surface = window.findChild(QQuickItem, "surface")
    results = window.findChild(QQuickItem, "results")
    assert layer and surface and results

    def invoke(name):
        assert QMetaObject.invokeMethod(window, name)
        QTest.qWait(20)

    def verify(output_width, expected_island):
        assert window.property("docked") and window.property("opened")
        assert window.property("islandWidth") == expected_island
        assert layer.property("screen").toVariant()["width"] == output_width
        assert abs(layer.y() - window.property("attachmentTop")) < .001
        assert surface.property("connectionEdge") == "top"
        assert surface.property("connectionActive")
        span = surface.property("connectionEnd") - surface.property("connectionStart")
        assert abs(span - window.property("expectedSeam")) <= 1

    # Exercise a first presentation with a small output and delayed row
    # population. Qt's real key events arrive before the first frame callbacks.
    window.requestActivate()
    QTest.qWait(50)
    assert QMetaObject.invokeMethod(window, "openCrowded")
    assert not results.property("populate")
    for _ in range(7):
        QTest.keyClick(window, Qt.Key.Key_Down)
    assert results.property("selectedIndex") == 7
    for _ in range(20):
        if results.property("populate") and results.property("contentHeight") > results.height():
            break
        QTest.qWait(30)
    QTest.qWait(60)  # allow the selected delegate's layout polish
    assert results.property("populate") and results.property("contentHeight") > results.height()
    assert results.property("contentY") + results.height() >= results.property("contentHeight") - 1, "early keyboard selection is hidden after population"
    invoke("updateCrowded")
    QTest.qWait(60)
    assert results.property("selectedIndex") == 7
    assert results.property("contentY") + results.height() >= results.property("contentHeight") - 1, "same-count live results hid the selected row"
    # The seam's exact full-open span is checked only after the finite reveal,
    # not during an intermediate contour frame on a slow renderer.
    for _ in range(20):
        if window.property("reveal") >= 1:
            break
        QTest.qWait(30)
    assert window.property("reveal") >= 1
    verify(853, 151)
    QTest.keyClick(window, Qt.Key.Key_A)
    assert window.property("query") == "a" and results.property("selectedIndex") == 0
    QTest.qWait(70)
    assert results.property("contentY") <= 1
    QTest.keyClick(window, Qt.Key.Key_Escape)
    for _ in range(45):
        if not layer.isVisible():
            break
        QTest.qWait(30)
    assert not layer.isVisible()
    invoke("restoreFixture")

    invoke("openFirst")
    verify(1280, 260)
    # This is the real search field, not a synthetic property update.
    window.requestActivate()
    QTest.keyClick(window, Qt.Key.Key_A)
    assert window.property("query") == "a"
    QTest.keyClick(window, Qt.Key.Key_Escape)
    QTest.qWait(40)
    assert not window.property("opened") and window.property("reveal") == 0
    assert not surface.property("connectionActive")
    invoke("openOther")
    verify(853, 151)
    invoke("disableDock")
    assert not window.property("docked") and not surface.property("connectionActive")
    invoke("enableDock")
    verify(853, 151)
    invoke("forgetOther")
    assert not window.property("docked")  # never reuse DP-1 width
    invoke("oversize")
    assert not window.property("docked")  # preserve standalone fallback
    invoke("restoreOther")
    verify(853, 151)
    invoke("useMotion")
    invoke("closeSearch")
    for _ in range(10):
        if 0 < window.property("reveal") < 1:
            break
        QTest.qWait(25)
    assert 0 < window.property("reveal") < 1
    assert abs(layer.y() - window.property("attachmentTop")) < .001
    invoke("reopen")
    for _ in range(20):
        if window.property("reveal") >= 1:
            break
        QTest.qWait(50)
    verify(853, 151)
    assert not warnings, "\n".join(warnings)
    print("Launcher native input, early selection, live scroll, shared edge, per-output width and interrupted reveal checks passed")
    window.close()
