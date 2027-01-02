"""Exercise the native Overview coordinator/rows using actual Qt input and drag.

Only the layer-shell host, compositor model and screencopy provider are replaced.
No capture, compositor session or window mutation takes place outside the fixture.
"""
import os
import re
import runpy
import shutil
import tempfile
from pathlib import Path

os.environ.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
from PySide6.QtCore import QPointF, Qt, QUrl, qInstallMessageHandler
from PySide6.QtGui import QGuiApplication, QFontDatabase, QAccessible, QAccessibleActionInterface
from PySide6.QtQuick import QQuickView, QQuickItem
from PySide6.QtTest import QTest

app = QGuiApplication([])
warnings = []
qInstallMessageHandler(lambda _, __, message: warnings.append(message))
fixture = runpy.run_path(str(Path(__file__).with_name("test-control-radios.py")))
source = fixture["SOURCE"]
single = fixture["singleton"]


def extend(file, additions):
    file.write_text(file.read_text().rstrip()[:-1] + "\n" + additions + "\n}\n")


def find(item, name):
    if item.objectName() == name:
        return item
    for child in item.childItems():
        found = find(child, name)
        if found is not None:
            return found
    return None


def rows(item):
    result = []
    if item.objectName().startswith("overviewWindowRow-"):
        result.append(item)
    for child in item.childItems():
        result += rows(child)
    return result


def center(item):
    assert item is not None and item.isVisible(), (item, warnings)
    return item.mapToScene(QPointF(item.width() / 2, item.height() / 2)).toPoint()


def click(view, item):
    QTest.mouseClick(view, Qt.LeftButton, Qt.NoModifier, center(item))
    QTest.qWait(50)


def key(view, k):
    QTest.keyClick(view, k)
    QTest.qWait(70)


def indexes(card):
    return sorted(int(row.objectName().rsplit("-", 1)[1]) for row in rows(card))


def verify_geometry(card):
    viewport = find(card, "overviewWindowViewport")
    for row in rows(card):
        top = row.mapToItem(viewport, QPointF(0, 0))
        bottom = row.mapToItem(viewport, QPointF(row.width(), row.height()))
        assert top.y() >= -0.5 and bottom.y() <= viewport.height() + 0.5, (card.height(), viewport.height(), top, bottom)
        assert top.x() >= -0.5 and bottom.x() <= viewport.width() + 0.5


with tempfile.TemporaryDirectory() as tmp:
    folder = Path(tmp)
    fixture["prepare"](folder)
    for filename in ("ValoraOverviewGroup.qml", "ValoraOverviewWindowRow.qml", "ValoraOverviewWorkspaceCard.qml", "ValoraTheme.qml", "ValoraColor.js"):
        shutil.copy(source / filename, folder)
    # Preserve the actual product theme/color math and native sizes.
    single(folder, "ValoraThemeLibrary", "property var presets: []")
    config = folder / "qs/modules/valora/config/ValoraConfig.qml"
    extend(config, '''
        property string themePreset: "valora-dark"
        property var wallpaperAdaptivePalette: ({})
        property bool wallpaperAdaptiveTheme: false
        property string wallpaperPaletteProvider: "matugen"
        property int overviewWorkspaceCount: 6
        property int overviewColumns: 3
    ''')
    single(folder / "Quickshell/Services/UPower", "UPower", "property bool onBattery: false; property var displayDevice: ({ready: false, percentage: 1})")
    services = folder / "qs/modules/valora/services"
    # Keep the actual combined Theme resolver: a neutral scene contributes
    # no override, and missing adaptive colors fall back to the stock preset.
    single(services, "ValoraScenes", "property var activePolicy: ({})")
    single(services, "ValoraWallpapers", "property var effectivePalette: ({})")
    single(services, "ValoraUiFeedback", "function play(name) {}")
    extend(folder / "ValoraMotion.qml", "property bool enabled: false; property int standard: 0; property int staggerStep: 0")
    single(folder, "Quickshell", 'property var screens: [{name:"DP-1",width:1024,height:680}]')
    single(folder, "ValoraState", '''
        property bool overviewOpen: true
        function setPrimaryOpen(name, value) { overviewOpen = value }
        function togglePrimary(name) { overviewOpen = !overviewOpen }
    ''')
    single(folder, "Hyprland", '''
        id: host
        property bool usingLua: false
        property var focusedMonitor: ({name:"DP-1",activeWorkspace:{id:1}})
        property var workspaces: ({ values: [] })
        property string activatedWindow: ""
        property int activatedWorkspace: 0
        property string lastDispatch: ""
        property int previews: 0
        property var sampleTitles: ["Zen Browser", "Dolphin", "Krita", "Terminal", "Music", "Kate", "Files", "Notes", "Settings", "Calculator", "Last window"]
        function dispatch(command) { lastDispatch = command }
        function populate(count) {
            let wins = []
            for (let i=0; i<count; i++) {
                const title = sampleTitles[i] ?? ("Window " + i)
                const address = (0x1234+i).toString(16)
                wins.push({title, address, workspace:{id:1}, activated:i===0, urgent:i===6,
                    wayland:{appId:"fixture.app", activate:()=> { host.activatedWindow = title } }})
            }
            workspaces = ({values:[{id:1, name:"Work", toplevels:{values:wins}, activate:()=> {host.activatedWorkspace=1}},
                {id:2, name:"Personal", toplevels:{values:[]}, activate:()=> {host.activatedWorkspace=2}}]})
        }
        Component.onCompleted: populate(11)
    ''')
    # Replace the actual Wayland window boundary only, not card/key/drag logic.
    group = folder / "ValoraOverviewGroup.qml"
    group.write_text(group.read_text().replace("import Quickshell.Hyprland\n", ""))
    card_file = folder / "ValoraOverviewWorkspaceCard.qml"
    card_file.write_text(card_file.read_text().replace("import Quickshell.Wayland\n", ""))
    raw = (source / "ValoraOverview.qml").read_text()
    raw = re.sub(r"^import Quickshell.*\n", "", raw, flags=re.M)
    raw = raw.replace("Scope {", "Item {", 1).replace("PanelWindow {", "Item {", 1)
    raw = raw.replace("        screen: root.focusedScreen", "        property var screen: root.focusedScreen")
    raw = raw.replace('        color: "transparent"\n', "", 1)
    raw = raw.replace("        exclusionMode: ExclusionMode.Ignore\n", "").replace("        exclusiveZone: 0\n", "")
    raw = re.sub(r"        WlrLayershell.namespace:.*?WlrKeyboardFocus.None\n", "", raw, count=1, flags=re.S)
    raw = re.sub(r"        anchors \{\s+top: true\s+bottom: true\s+left: true\s+right: true\s+\}", "        anchors.fill: parent", raw, count=1)
    (folder / "ValoraOverview.qml").write_text(raw)
    (folder / "ScreencopyView.qml").write_text('''import QtQuick
Item {
    property var captureSource
    property bool live
    property bool paintCursor
    property bool hasContent: false
    Component.onCompleted: Hyprland.previews++
}
''')
    (folder / "ValoraAdaptiveIcon.qml").write_text('''import QtQuick
ValoraIcon {
    property string iconSource
    property color fallbackColor
    text: "apps"
    color: fallbackColor
}
''')
    (folder / "Check.qml").write_text('''import QtQuick
import qs.modules.valora.services
Rectangle {
    width: 1024; height: 680
    color: ValoraTheme.background
    property alias selectedIndex: overview.selectedIndex
    property alias dragging: overview.dragging
    property string activatedWindow: Hyprland.activatedWindow
    property int activatedWorkspace: Hyprland.activatedWorkspace
    property string dispatch: Hyprland.lastDispatch
    property int previews: Hyprland.previews
    property bool opened: ValoraState.overviewOpen
    function reopen() { overview.open() }
    function clearActivation() { Hyprland.activatedWindow = ""; Hyprland.activatedWorkspace = 0 }
    function setCount(count) { Hyprland.populate(count) }
    function setGameMode(active) { ValoraPerformance.gameModeActive = active }
    ValoraOverview { id: overview; anchors.fill: parent }
}
''')
    if font := os.environ.get("VALORA_TEST_SYMBOL_FONT"):
        assert QFontDatabase.addApplicationFont(font) >= 0
    view = QQuickView()
    view.engine().addImportPath(tmp)
    view.setResizeMode(QQuickView.SizeRootObjectToView)
    view.setSource(QUrl.fromLocalFile(str(folder / "Check.qml")))
    assert view.status() == QQuickView.Ready, view.errors()
    view.show()
    root = view.rootObject()
    QTest.qWait(200)
    card = find(root, "overviewWorkspace-1")
    empty = find(root, "overviewWorkspace-2")
    panel = find(root, "overviewPanel")
    assert card and empty and panel, warnings
    assert indexes(card) == [0, 1, 2, 3], (indexes(card), card.height(), warnings)
    assert indexes(empty) == [] and not find(empty, "overviewPager").isVisible()
    verify_geometry(card)
    previous = find(card, "overviewPreviousPage")
    following = find(card, "overviewNextPage")
    loader = find(card, "overviewPreviewLoader")
    first_preview = loader.property("item")
    initial_previews = root.property("previews")
    assert first_preview and initial_previews == 1, (first_preview, initial_previews, warnings)
    # Clicking a disabled pager arrow does not activate the workspace.
    assert not previous.isEnabled()
    click(view, previous)
    assert root.property("opened") and root.property("activatedWorkspace") == 0
    # Global keyboard route from the selected panel, then card-local route
    # while a row owns actual focus.
    panel.forceActiveFocus()
    key(view, Qt.Key_PageDown)
    assert indexes(card) == [4, 5, 6, 7]
    if output := os.environ.get("VALORA_TEST_RENDER_DIR"):
        view.grabWindow().save(str(Path(output) / "overview-window-middle-page.png"))
    assert card.hasActiveFocus(), view.activeFocusItem().objectName()
    key(view, Qt.Key_Tab)
    assert view.activeFocusItem().objectName() == "overviewWindowRow-4", view.activeFocusItem().objectName()
    key(view, Qt.Key_PageDown)
    assert indexes(card) == [8, 9, 10]
    assert card.hasActiveFocus()
    assert loader.property("item") == first_preview and root.property("previews") == initial_previews
    verify_geometry(card)
    last_row = find(card, "overviewWindowRow-10")
    accessible = QAccessible.queryAccessibleInterface(last_row)
    assert accessible and accessible.role() == QAccessible.Role.Button
    assert accessible.text(QAccessible.Text.Name) == "Last window"
    if output := os.environ.get("VALORA_TEST_RENDER_DIR"):
        view.grabWindow().save(str(Path(output) / "overview-window-page.png"))
    # Disabled Next must not click through either.
    assert not following.isEnabled()
    click(view, following)
    assert root.property("opened") and root.property("activatedWorkspace") == 0
    card.forceActiveFocus()
    for index in (8, 9, 10):
        key(view, Qt.Key_Tab)
        assert view.activeFocusItem().objectName() == f"overviewWindowRow-{index}", view.activeFocusItem().objectName()
    key(view, Qt.Key_Return)
    assert root.property("activatedWindow") == "Last window" and not root.property("opened"), warnings

    # Reopen starts at first page; actual next/previous pointer actions,
    # activation via pointer and selected one-shot preview identity.
    root.reopen()
    QTest.qWait(140)
    assert indexes(card) == [0, 1, 2, 3]
    click(view, following)
    assert indexes(card) == [4, 5, 6, 7]
    click(view, previous)
    assert indexes(card) == [0, 1, 2, 3]
    click(view, following)
    click(view, following)
    root.clearActivation()
    action = QAccessible.queryAccessibleInterface(find(card, "overviewWindowRow-10")).actionInterface()
    assert action is not None
    action.doAction(QAccessibleActionInterface.pressAction())
    QTest.qWait(70)
    assert root.property("activatedWindow") == "Last window" and not root.property("opened")
    root.reopen()
    QTest.qWait(140)
    click(view, following)
    click(view, following)
    root.clearActivation()
    click(view, find(card, "overviewWindowRow-10"))
    assert root.property("activatedWindow") == "Last window" and not root.property("opened")
    root.reopen()
    QTest.qWait(140)
    click(view, following)
    click(view, following)
    # Begin dragging the final row; PageDown/Enter cannot change the page
    # or open the workspace/window while the drag owns the interaction.
    root.clearActivation()
    source_row = find(card, "overviewWindowRow-10")
    start = center(source_row)
    target = center(empty)
    QTest.mousePress(view, Qt.LeftButton, Qt.NoModifier, start)
    QTest.mouseMove(view, start + QPointF(25, 0).toPoint(), 30)
    QTest.qWait(50)
    assert root.property("dragging"), warnings
    action = QAccessible.queryAccessibleInterface(source_row).actionInterface()
    assert action is not None
    action.doAction(QAccessibleActionInterface.pressAction())
    assert root.property("activatedWindow") == "" and root.property("opened")
    key(view, Qt.Key_PageUp)
    key(view, Qt.Key_Return)
    assert indexes(card) == [8, 9, 10] and root.property("opened")
    QTest.mouseMove(view, target, 40)
    QTest.qWait(60)
    QTest.mouseRelease(view, Qt.LeftButton, Qt.NoModifier, target)
    QTest.qWait(70)
    assert not root.property("dragging") and root.property("opened")
    assert root.property("dispatch") == "movetoworkspacesilent 2,address:0x123e", root.property("dispatch")
    assert root.property("activatedWorkspace") == 0 and root.property("activatedWindow") == ""

    # Workspace model mutation invalidates the last source row mid-grab.
    # Its drag proxy must be canceled, not activated or orphaned.
    source_row = find(card, "overviewWindowRow-10")
    start = center(source_row)
    QTest.mousePress(view, Qt.LeftButton, Qt.NoModifier, start)
    QTest.mouseMove(view, start + QPointF(25, 0).toPoint(), 30)
    QTest.qWait(50)
    assert root.property("dragging")
    root.setCount(3)
    QTest.qWait(100)
    assert not root.property("dragging") and root.property("opened")
    QTest.mouseRelease(view, Qt.LeftButton, Qt.NoModifier, start)
    QTest.qWait(60)
    assert indexes(card) == [0, 1, 2] and not find(card, "overviewPager").isVisible()
    # Preview is disabled in Game Mode, restored only when leaving Game Mode.
    root.setGameMode(True)
    QTest.qWait(70)
    assert not loader.property("item")
    root.setGameMode(False)
    QTest.qWait(70)
    assert loader.property("item")
    # Existing grid / shortcut routes still switch workspaces.
    card.forceActiveFocus()
    key(view, Qt.Key_Right)
    assert root.property("selectedIndex") == 1 and empty.hasActiveFocus()
    key(view, Qt.Key_2)
    assert root.property("activatedWorkspace") == 2 and not root.property("opened")

    # Real narrow card without the layer host: every row is reachable even
    # when the actual pane cannot fit four, no clipping or pager overlap.
    root.setCount(11)
    (folder / "Narrow.qml").write_text('''import QtQuick
Rectangle {
    color: ValoraTheme.background
    width: 132; height: 172
    ValoraOverviewWorkspaceCard {
        id: card
        anchors.fill: parent
        workspaceId: 1
        workspaceObject: Hyprland.workspaces.values[0]
        presented: true
    }
}
''')
    narrow_view = QQuickView()
    narrow_view.engine().addImportPath(tmp)
    narrow_view.setResizeMode(QQuickView.SizeRootObjectToView)
    narrow_view.setSource(QUrl.fromLocalFile(str(folder / "Narrow.qml")))
    assert narrow_view.status() == QQuickView.Ready, narrow_view.errors()
    narrow_view.show()
    QTest.qWait(100)
    narrow_card = find(narrow_view.rootObject(), "overviewWorkspace-1")
    assert narrow_card and 1 <= narrow_card.property("pageSize") < 4
    seen = []
    for page in range(narrow_card.property("windowPageCount")):
        expected = list(range(narrow_card.property("firstWindowIndex"), min(11, narrow_card.property("firstWindowIndex") + narrow_card.property("pageSize"))))
        assert indexes(narrow_card) == expected
        seen += expected
        verify_geometry(narrow_card)
        pager = find(narrow_card, "overviewPager")
        assert pager and pager.isVisible() and pager.y() >= 0
        for name in ("overviewPreviousPage", "overviewNextPage"):
            button = find(narrow_card, name)
            pos = button.mapToItem(narrow_card, QPointF(0, 0))
            end = button.mapToItem(narrow_card, QPointF(button.width(), button.height()))
            assert pos.x() >= 0 and end.x() <= narrow_card.width() and end.y() <= narrow_card.height(), (name, pos, end, narrow_card.width())
        if page + 1 < narrow_card.property("windowPageCount"):
            click(narrow_view, find(narrow_card, "overviewNextPage"))
            assert narrow_card.property("windowPage") == page + 1, (indexes(narrow_card), page)
    assert seen == list(range(11)), seen
    assert not warnings, "\n".join(warnings)
print("PASS: native Overview paging, pointer and keyboard last-window activation, drag/drop, source cancellation and narrow card bounds")
