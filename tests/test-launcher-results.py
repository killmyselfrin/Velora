"""Offscreen results viewport test: QML=/path/to/qml python3 tests/test-launcher-results.py."""
import importlib.util
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

SCRIPTS = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("radio_fixture", SCRIPTS / "test-control-radios.py")
fixture = importlib.util.module_from_spec(spec)
spec.loader.exec_module(fixture)

CHECK = """
import QtQuick

Window {
    width: 400
    height: 330
    visible: true

    ValoraLauncherResultsView {
        id: viewport
        width: 290
        height: 120
        results: Array.from({length: 8}, (_, i) => ({
            name: "Application " + i, iconType: "material",
            iconName: "apps", comment: "Description", verb: "Open"
        }))
    }

    LauncherModel { id: search }
    ValoraLauncherModeBar {
        id: modes
        width: 380
        height: implicitHeight
        anchors.bottom: parent.bottom
        modes: search.modes
        currentIndex: search.modeIndex
        onModeRequested: prefix => search.query = prefix
    }

    Timer {
        repeat: true
        running: true
        interval: 60
        property int step: 0
        property Item firstRow
        readonly property Item modeIndicator: modes.children.find(c => c instanceof ValoraSelectionHighlight) ?? null
        property real initialX
        property int firstFrameWaits: 0

        function apps(size, prefix) {
            return Array.from({ length: size }, (_, i) => ({
                name: prefix + i, iconType: "material",
                iconName: "apps", comment: "Description", verb: "Open"
            }))
        }

        function rowAt(index) {
            for (const group of viewport.contentItem.children) {
                const row = group.children.find(child => child.rowIndex === index)
                if (row) return row
            }
            return null
        }

        function mark() {
            return viewport.contentItem.children.find(child => child instanceof ValoraSelectionHighlight)
        }

        function check(ok, label) {
            if (!ok) {
                console.error(label)
                Qt.exit(1)
                throw Error(label)
            }
        }

        onTriggered: {
            switch (step++) {
            case 0:
                const list = search.browseResults(3)
                check(list.length === 3 && list[0].id === "beta" && list[1].id === "alpha"
                      && list[2].surface && !list[2].execute, "pin order, duplicate app or unsafe idle command")
                list[0].execute()
                check(DesktopEntries.launched === "beta", "pin did not execute its own entry")
                search.query = "alpha"
                search.results[0].execute()
                check(DesktopEntries.launched === "alpha", "typed result changed the wrong application")
                for (const id of ["valora-settings", "valora-settings.desktop"]) {
                    const entry = { id, name: "Valora Settings" }
                    DesktopEntries.applications = {values: [entry, ...DesktopEntries.apps]}
                    const idle = search.browseResults(10).filter(item => item.surface === "settings")
                    check(idle.length === 1 && idle[0].id === id && !idle[0].execute,
                          "installed settings shortcut duplicated the native route")
                    search.query = "valora"
                    check(search.results.filter(item => item.surface === "settings").length === 1,
                          "typed query duplicated settings")
                }
                DesktopEntries.applications = {values: DesktopEntries.apps}
                for (const [index, prefix] of ["", "/", ">", "=", ":"].entries()) {
                    search.query = prefix + "Hello"
                    check(search.modeIndex === index && search.body === "Hello" && search.modes[index].prefix === prefix,
                          "prefix and visible mode order disagree")
                }
                search.query = " /settings"
                check(search.mode === "action" && search.results[0].surface === "settings", "quick settings stole exact target")
                search.query = "/настройки"
                check(search.results[0].surface === "settings", "Cyrillic settings target")
                search.query = "/focus"
                check(search.results[0].iconName === "focus-icon", "scene did not use catalog icon")
                search.results[0].execute()
                check(ValoraScenes.activeSceneId === "focus", "scene was not selected")
                ValoraScenes.activeSceneId = "gaming"
                search.query = "/"
                const speaker = { id: 1, name: "Speaker", isSink: true, ready: true, audio: {} }
                const headset = { id: 2, name: "Headset", isSink: true, ready: true, audio: {} }
                Pipewire.defaultAudioSink = speaker
                Pipewire.nodes = { values: [speaker] }
                check(search.results.length === 4 && !ValoraAudio.cycleDefaultSink(),
                      "unusable audio commands shown for a single sink and no microphone")
                Pipewire.defaultAudioSource = { name: "Mic", ready: true, audio: { muted: false } }
                Pipewire.nodes = { values: [speaker, headset] }
                check(search.results.length === 6 && search.results[0].comment === "Mic"
                    && search.results[1].comment === "Speaker → Headset", "live audio actions missing")
                search.results[0].execute()
                search.results[1].execute()
                check(Pipewire.defaultAudioSource.audio.muted && Pipewire.preferredDefaultAudioSink === headset,
                      "gaming action used the wrong PipeWire node")
                Pipewire.defaultAudioSource = null
                Pipewire.nodes = { values: [] }
                check(search.results.length === 4, "phantom devices after disconnect")
                ValoraScenes.activeSceneId = "balanced"
                search.mathResult = "42"
                check(search.calculatorResults("42")[0].comment === ""
                    && search.calculatorResults("6*7")[0].comment === "6*7", "duplicate or missing expression")
                search.query = ">  Demo Arg"
                check(search.mode === "command" && search.body === "Demo Arg", "command case or whitespace")
                search.query = "= 42"
                check(search.mode === "calculator" && !search.results.length && search.hint.includes("libqalculate"),
                      "missing calculator should present package help")
                search.query = ":x"
                check(search.mode === "clipboard" && !search.readHistory && search.hint.includes("cliphist"),
                      "missing clipboard history should present package help")
                search.query = ""
                DesktopEntries.applications = ({values: []})
                ValoraConfig.launcherPinned = false
                const fallback = search.browseResults(3)
                check(fallback.length === 3 && fallback[0].surface === "settings"
                      && fallback.every(it => it.surface && !it.execute), "empty application catalog")
                check(viewport.clip && viewport.contentHeight > viewport.height, "results must scroll")
                check(viewport.contentWidth === viewport.width, "results must not scroll horizontally")
                viewport.selectedIndex = 7
                viewport.reveal(7)
                check(viewport.contentY + viewport.height >= viewport.contentHeight - 1, "bottom result hidden")
                viewport.selectedIndex = 0
                viewport.reveal(0)
                check(viewport.contentY === 0, "top result hidden")
                viewport.selectedIndex = 7
                viewport.reveal(7)
                viewport.height = 65
                break
            case 1:
                check(viewport.contentY + viewport.height >= viewport.contentHeight - 1, "selection lost after resize")
                viewport.selectedIndex = -1
                viewport.results = []
                break
            case 2:
                check(viewport.contentY === 0 && viewport.contentHeight === 100, "empty state did not replace results")
                ValoraTheme.spacingTiny = 3
                viewport.viewportBudget = 294
                viewport.height = Qt.binding(() => viewport.fittedHeight)
                viewport.results = apps(6, "App ")
                break
            case 3:
                check(viewport.visibleRows === 6 && viewport.contentHeight === viewport.height
                      && viewport.height <= viewport.viewportBudget, "compact screen cut off a result")
                check(viewport.rowHeight >= 44 && viewport.rowHeight <= 52, "invalid target size")
                firstRow = rowAt(0)
                check(firstRow.resultData.name === "App 0", "wrong row")
                viewport.results = apps(6, "Updated ")
                break
            case 4:
                check(rowAt(0) === firstRow && firstRow.resultData.name === "Updated 0",
                      "typing replayed row animations or left a stale result")
                viewport.results = apps(8, "More ")
                viewport.selectedIndex = 7
                break
            case 5:
                check(viewport.contentHeight > viewport.height, "long list no longer scrolls")
                viewport.reveal(7)
                check(viewport.contentY + viewport.height >= viewport.contentHeight - 1, "last result hidden")
                // Keyboard navigation can advance before the delayed rows
                // populate. The row does not exist when reveal is requested.
                viewport.populate = false
                viewport.contentY = 0
                viewport.selectedIndex = 7
                viewport.reveal(7)
                viewport.populate = true
                break
            case 6:
                check(viewport.selectedIndex === 7 && viewport.contentY + viewport.height >= viewport.contentHeight - 1,
                      "selected keyboard row hidden after delayed population")
                // A live service can replace a result array with the same
                // count while the selected index is retained by the coordinator.
                viewport.results = apps(8, "Live result ")
                break
            case 7:
                check(viewport.selectedIndex === 7 && viewport.contentY + viewport.height >= viewport.contentHeight - 1,
                      "live result update hid the selected row")
                viewport.selectedIndex = 4
                viewport.contentY = 37
                viewport.results = apps(8, "Visible live result ")
                break
            case 8:
                check(viewport.contentY === 37, "live results jumped despite visible selection")
                // An ordinary manual scroll may move the selected row out of
                // view. Do not yank it back without a real layout/model event.
                viewport.selectedIndex = 7
                viewport.contentY = 0
                break
            case 9:
                check(viewport.contentY === 0, "ordinary scrolling fought selected-row follow")
                viewport.contentY = 80
                viewport.results = apps(8, "Typed query ")
                viewport.selectedIndex = 0
                break
            case 10:
                check(viewport.contentY === 0, "new typed query did not show reset first selection")
                viewport.browsing = true
                viewport.arrival = 0.3
                // Recreate and discard rows before returning to the event loop,
                // as when filtering just as the launcher receives focus.
                viewport.populate = false
                viewport.populate = true
                viewport.results = apps(1, "First ")
                viewport.results = apps(8, "Second ")
                viewport.results = []
                viewport.arrival = 1
                viewport.results = apps(3, "Latest ")
                break
            case 11:
                check(rowAt(0).resultData.name === "Latest 0" && rowAt(0).opacity === 1,
                      "interrupted opening left a blank or stale result")
                viewport.selectedIndex = 0
                check(mark().visible && mark().y === rowAt(0).y, "marker not on the first row")
                viewport.selectedIndex = 1
                check(mark().y === rowAt(1).y, "disabled motion delayed selection")
                modes.choose(0, false)
                initialX = modeIndicator.x
                ValoraMotion.panelMotionEnabled = true
                ValoraMotion.panelEnterDuration = 440
                modes.choose(2, true)
                viewport.selectedIndex = 2
                break
            case 12:
                check(modes.currentIndex === 2 && modeIndicator.selected.activeFocus && search.query === ">",
                      "mode selection and focus must not wait for the highlight")
                // The first timer tick can precede the render animation tick.
                // Keep requiring a real intermediate frame in both views.
                if ((modeIndicator.x === initialX || mark().y === rowAt(1).y) && firstFrameWaits++ < 4) {
                    step = 12
                    return
                }
                check(modeIndicator.x > initialX && modeIndicator.x < modeIndicator.destination.x,
                      "selected tab vanished between the old and new index")
                check(mark().y > rowAt(1).y && mark().y < rowAt(2).y, "indicator did not move between rows")
                viewport.selectedIndex = 0
                check(rowAt(0).selected && !rowAt(2).selected, "focus waited for animation")
                ValoraMotion.panelMotionEnabled = false
                check(mark().y === rowAt(0).y, "reduced motion did not snap to the current row")
                modes.choose(-1, true)
                check(search.mode === "clipboard" && modeIndicator.selected.activeFocus
                    && modeIndicator.x === Math.round(modeIndicator.destination.x), "compact tabs did not wrap")
                modes.choose(5, true)
                check(search.mode === "app" && modeIndicator.selected.activeFocus, "tab navigation lost focus")
                ValoraMotion.panelMotionEnabled = true
                check(mark().y === rowAt(0).y, "interrupted animation replayed after opt-in")
                viewport.results = []
                check(!mark().visible, "highlight left behind after list emptied")
                console.log("launcher results viewport passed")
                Qt.quit()
            }
        }
    }
}
"""


with tempfile.TemporaryDirectory() as directory:
    folder = Path(directory)
    fixture.prepare(folder)
    shutil.copy(fixture.SOURCE / "ValoraLauncherResultsView.qml", folder)
    shutil.copy(fixture.SOURCE / "ValoraLauncherModeBar.qml", folder)
    # Exercise the actual model. Leave all queries, ranking and actions intact,
    # substituting the desktop and process boundaries of Quickshell.
    service = (fixture.SOURCE / "services/ValoraSearch.qml").read_text()
    service = "\n".join(line for line in service.splitlines() if not line.startswith(
        ("import Quickshell", "import qs.", "pragma Singleton")))
    (folder / "LauncherModel.qml").write_text(service.replace("Singleton {", "Item {", 1))
    audio = (fixture.SOURCE / "services/ValoraAudio.qml").read_text()
    audio = "\n".join(line for line in audio.splitlines() if not line.startswith("import Quickshell"))
    (folder / "ValoraAudio.qml").write_text(audio.replace("Singleton {", "Item {", 1))
    with (folder / "qmldir").open("a") as manifest:
        manifest.write("singleton ValoraAudio 1.0 ValoraAudio.qml\n")
    (folder / "PwObjectTracker.qml").write_text("import QtQuick\nQtObject { property var objects }\n")
    fixture.singleton(folder, "Pipewire", """
        property bool ready: true
        property var defaultAudioSource: null
        property var defaultAudioSink: null
        property var preferredDefaultAudioSink: null
        property var nodes: ({ values: [] })
    """)
    fixture.singleton(folder, "ValoraRecorder", "property bool ownedRecording; property bool available")
    fixture.singleton(folder, "ValoraPerformance", "property bool gameModeActive")
    fixture.singleton(folder, "ValoraMedia", "property bool available; property bool isPlaying")
    fixture.singleton(folder, "ValoraNotifications", "property bool silent")
    shutil.copy(fixture.SOURCE / "services/ClipboardPrivacy.js", folder)
    (folder / "Process.qml").write_text("""import QtQuick
Item {
    property var command
    property bool running
    property var stdout
    signal exited(int exitCode, int exitStatus)
}
""")
    (folder / "StdioCollector.qml").write_text("""import QtQuick
QtObject { property string text; signal streamFinished() }
""")
    fixture.singleton(folder, "DesktopEntries", """
        id: desktop
        property string launched: ""
        property var apps: ["alpha", "beta"].map(key => ({
            id: key, name: key, execute: () => desktop.launched = key
        }))
        property var applications: ({values: [apps[0], apps[1], apps[0]]})
        function byId(id) { return apps.find(it => it.id === id) }
        function heuristicLookup(id) { return null }
    """)
    fixture.singleton(folder, "ValoraConfig", """
        property bool launcherPinned: true
        property int launcherResults: 6
        property var dockPinnedApps: ["beta", "beta"]
    """)
    fixture.singleton(folder, "ValoraScenes", """
        property string activeSceneId: "balanced"
        property bool autoSwitchEnabled
        property bool manualOverride
        property string activeAppId: ""
        property var catalog: [{id:"focus", label:"Focus", keywords:"quiet", icon:"focus-icon"}]
        function matchingRuleFor(id) { return null }
        function activate(id, source) { if (source === "launcher") activeSceneId = id }
    """)
    fixture.singleton(folder, "ValoraTools", "property bool ready: true; function has(name) { return false }")
    # Desktop icon lookup requires Quickshell; it is unrelated to row geometry.
    (folder / "ValoraAdaptiveIcon.qml").write_text("""
import QtQuick
Item {
    property string iconSource
    property int iconSize
    property color fallbackColor
}
""")
    (folder / "Check.qml").write_text(CHECK)
    env = dict(os.environ, QML_IMPORT_PATH=directory, QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
    result = subprocess.run([env.get("QML", "qml"), "Check.qml"], cwd=folder, env=env,
                            timeout=10, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    print(result.stdout, end="")
    if (result.returncode or "launcher results viewport passed" not in result.stdout
            or "file:///" in result.stdout or "Cannot set activeFocusOnTab" in result.stdout):
        raise SystemExit(1)
