"""Actual Plugin Studio QML with fixture process delivery; no foreign plugins."""
import importlib.util
import ctypes
import ctypes.util
import json
import os
from pathlib import Path
import runpy
import shutil
import tempfile

os.environ.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
from PySide6.QtCore import QPointF, Qt, QUrl, QTranslator
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickItem, QQuickView
from PySide6.QtTest import QTest

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("plugin_studio", ROOT / "scripts/plugin_studio.py")
studio = importlib.util.module_from_spec(spec)
spec.loader.exec_module(studio)
fixture = runpy.run_path(str(ROOT / "tests/test-control-radios.py"))
app = QGuiApplication([])


def find_item(parent, name):
    if parent.objectName() == name:
        return parent
    for child in parent.childItems():
        result = find_item(child, name)
        if result is not None:
            return result
    return None


def wait_for(predicate):
    for _ in range(100):
        QTest.qWait(20)
        if predicate():
            return
    assert predicate()


def verify_lua(text, mock, after):
    """Use the host Lua parser when available, never the real compositor."""
    library = ctypes.util.find_library("lua5.4")
    if not library:
        print("Lua 5.4 parser unavailable; exact clipboard bytes still checked")
        return
    lua = ctypes.CDLL(library)
    lua.luaL_newstate.restype = ctypes.c_void_p
    lua.luaL_openlibs.argtypes = [ctypes.c_void_p]
    lua.luaL_loadstring.argtypes = [ctypes.c_void_p, ctypes.c_char_p]
    lua.lua_pcallk.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_longlong, ctypes.c_void_p]
    lua.lua_close.argtypes = [ctypes.c_void_p]
    state = lua.luaL_newstate()
    assert state
    try:
        lua.luaL_openlibs(state)
        assert lua.luaL_loadstring(state, (mock + text + after).encode()) == 0
        assert lua.lua_pcallk(state, 0, 0, 0, 0, None) == 0
        no_plugin = "hl={plugin={},config=function() error('config called') end,window_rule=function() error('rule called') end}\n"
        assert lua.luaL_loadstring(state, (no_plugin + text).encode()) == 0
        assert lua.lua_pcallk(state, 0, 0, 0, 0, None) == 0
    finally:
        lua.lua_close(state)


class Russian(QTranslator):
    def isEmpty(self):
        return False

    def translate(self, context, text, disambiguation=None, n=-1):
        return values.get(text, "")


values = {}
for path in sorted((ROOT / "translations/valora").glob("ru_RU*.json")):
    values.update(json.loads(path.read_text()))

with tempfile.TemporaryDirectory() as tmp:
    folder = Path(tmp)
    fixture["prepare"](folder)
    fixture["singleton"](folder, "ValoraUiFeedback", "function play(effect) {}")
    for name in ("ValoraPluginStudio.qml", "ValoraSettingsSummary.qml", "ValoraDynamicCursorDraft.qml",
                 "ValoraGlassPluginDraft.qml", "ValoraSettingsChoice.qml", "ValoraSlider.qml", "ValoraSwitch.qml"):
        shutil.copy(fixture["SOURCE"] / name, folder)
    # Stub only Quickshell's native process/launch boundary. Preserve the
    # product QML, shared controls/layout, request guard, and exact argv.
    qs = folder / "Quickshell"
    qs.mkdir()
    (qs / "qmldir").write_text("module Quickshell\nsingleton Quickshell 1.0 Quickshell.qml\n")
    (qs / "Quickshell.qml").write_text("""
pragma Singleton
import QtQuick
QtObject {
    property var commands: []
    property string stateOutput
    property string clipboardText
    property int launchCode: 0
    function shellPath(name) { return name }
}
""")
    io = qs / "Io"
    io.mkdir()
    (io / "qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nStdioCollector 1.0 StdioCollector.qml\n")
    (io / "StdioCollector.qml").write_text("import QtQuick\nQtObject { property string text; signal streamFinished() }\n")
    (io / "Process.qml").write_text("""
import QtQuick
import Quickshell
Item {
    property var stdout
    property bool running: false
    signal exited(int exitCode, int exitStatus)
    function exec(cmd) {
        running = true
        Quickshell.commands = Quickshell.commands.concat([cmd])
        Qt.callLater(() => {
            if (stdout) {
                stdout.text = Quickshell.stateOutput
                stdout.streamFinished()
            }
            running = false
            exited(cmd[2] === "launch" ? Quickshell.launchCode : 0, 0)
        })
    }
}
""")
    theme = folder / "ValoraTheme.qml"
    text = theme.read_text()
    theme.write_text(text.rstrip()[:-1] + '\nproperty color error: "red"\n}\n')
    offline = {"state": "offline", "version": "", "terminal": False, "actions": [],
               "entries": [studio.item_status(e, False, [], None) for e in studio.CATALOG]}
    ready = {"state": "ready", "version": "0.57.0", "terminal": True, "actions": ["update", "reload"],
             "entries": [studio.item_status(e, True, [], set()) for e in studio.CATALOG]}
    cursor = next(row for row in ready["entries"] if row["id"] == "cursor")
    cursor.update(state="enabled", loaded="yes", actions=["disable"],
                  draftFormats=["hyprlang", "lua"], draftSource=cursor["url"] + "/blob/fixture/README.md")
    with_glass = json.loads(json.dumps(ready))
    glass = next(row for row in with_glass["entries"] if row["id"] == "glass")
    glass.update(state="enabled", loaded="yes", actions=["disable"],
                 draftFormats=["lua"], draftSource=glass["url"] + "/blob/fixture/README.md")
    (folder / "Check.qml").write_text("""
import QtQuick
import Quickshell
Item {
    width: 640; height: 600
    property string offline: OFFLINE
    property string ready: READY
    property string withGlass: WITH_GLASS
    property int commands: Quickshell.commands.length
    readonly property string clipboard: Quickshell.clipboardText
    property string last: Quickshell.commands.length ? Quickshell.commands[Quickshell.commands.length - 1].join("|") : ""
    property alias pageWidth: page.width
    function stageReady() { Quickshell.stateOutput = ready; page.refresh() }
    function stageGlassReady() { Quickshell.stateOutput = withGlass; page.refresh() }
    function stageOffline() { Quickshell.stateOutput = offline; page.refresh() }
    function route(key) { page.goTo(key) }
    function attempt(action, id) { page.requestAction(action, id) }
    Component.onCompleted: Quickshell.stateOutput = offline
    ValoraPluginStudio { id: page; width: parent.width; height: parent.height; objectName: "page" }
}
""".replace("OFFLINE", json.dumps(json.dumps(offline))).replace("WITH_GLASS", json.dumps(json.dumps(with_glass))).replace("READY", json.dumps(json.dumps(ready))))
    view = QQuickView()
    view.engine().addImportPath(str(folder))
    warnings = []
    view.engine().warnings.connect(lambda errors: warnings.extend(e.toString() for e in errors))
    view.setSource(QUrl.fromLocalFile(str(folder / "Check.qml")))
    view.show()
    root = view.rootObject()
    assert root, warnings
    wait_for(lambda: find_item(root, "plugin-card-glass") is not None)
    assert root.property("commands") == 1
    assert root.property("last") == "python3|scripts/plugin_studio.py|status"
    update = find_item(root, "plugin-update")
    assert not update.isEnabled()
    assert not find_item(root, "plugin-add-glass")
    root.attempt("add", "glass")
    assert root.property("commands") == 1

    root.stageReady()
    wait_for(lambda: find_item(root, "plugin-add-glass") is not None)
    assert update.isEnabled()
    assert not find_item(root, "plugin-add-chroma")
    root.route("glass")
    QTest.qWait(120)
    guide = find_item(root, "plugin-guide-glass")
    assert guide.hasActiveFocus()
    add = find_item(root, "plugin-add-glass")
    target = add.mapToScene(QPointF(add.width() / 2, add.height() / 2)).toPoint()
    assert 0 < target.y() < root.height(), target
    QTest.mouseClick(view, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier, target)
    wait_for(lambda: root.property("commands") == 3)
    assert root.property("last") == "python3|scripts/plugin_studio.py|launch|add|glass"
    assert find_item(root, "plugin-feedback").isVisible()

    translator = Russian()
    assert app.installTranslator(translator)
    view.engine().retranslate()
    for width in (240, 380, 640):
        root.setProperty("pageWidth", width)
        QTest.qWait(120)
        for key in ("glass", "liquid", "shade", "cursor", "overview", "chroma"):
            root.route(key)
            QTest.qWait(60)
            card = find_item(root, f"plugin-card-{key}")
            guide = find_item(root, f"plugin-guide-{key}")
            assert guide.hasActiveFocus(), key
            assert guide.width() > 0 and card.width() > 0
            bounds = card.mapToItem(root, 0, 0)
            assert bounds.x() >= 0 and bounds.x() + card.width() <= width + 1
            right = guide.mapToItem(card, guide.width(), 0)
            assert right.x() <= card.width() + 1
            assert guide.property("label") == "Исходники и настройки"
    # Open the actual draft through its card and exercise real controls:
    # selecting a format is explicit where both are eligible, and changing
    # options never writes to the clipboard or invokes a process.
    root.setProperty("pageWidth", 640)
    root.route("cursor")
    QTest.qWait(120)
    draft_button = find_item(root, "plugin-cursor-draft")
    assert draft_button is not None
    draft_button.forceActiveFocus()
    QTest.keyClick(view, Qt.Key.Key_Return)
    wait_for(lambda: find_item(root, "cursor-draft-copy") is not None)
    draft = find_item(root, "plugin-cursor-config")
    wait_for(lambda: 0 <= draft.mapToScene(QPointF(0, 0)).y() < root.height() - 70)
    copy = find_item(root, "cursor-draft-copy")
    assert not copy.isEnabled() and root.property("clipboard") == ""
    before = root.property("commands")
    lua = find_item(root, "cursor-draft-format-lua")
    lua.forceActiveFocus()
    QTest.keyClick(view, Qt.Key.Key_Return)
    assert copy.isEnabled() and draft.property("format") == "lua"
    mode = find_item(root, "cursor-draft-mode")
    mode.forceActiveFocus()
    QTest.keyClick(view, Qt.Key.Key_Down)
    assert draft.property("mode") == "rotate"
    shake = find_item(root, "cursor-draft-shake")
    shake.forceActiveFocus()
    QTest.keyClick(view, Qt.Key.Key_Space)
    assert not draft.property("shake")
    limit = find_item(root, "cursor-draft-limit")
    limit.forceActiveFocus()
    QTest.keyClick(view, Qt.Key.Key_Right)
    assert draft.property("limit") == 7
    assert root.property("clipboard") == "" and root.property("commands") == before
    copy.forceActiveFocus()
    QTest.keyClick(view, Qt.Key.Key_Return)
    lua_expected = ('if hl.plugin.dynamic_cursors then\n'
                    '    hl.config { plugin = { dynamic_cursors = {\n'
                    '        mode = "rotate",\n'
                    '        shake = { enabled = false, limit = 7.0 },\n'
                    '    }}}\nend\n')
    assert root.property("clipboard") == lua_expected
    verify_lua(lua_expected, """
local calls=0
hl={plugin={dynamic_cursors={}},config=function(data)
 local cursor=data.plugin.dynamic_cursors
 assert(cursor.mode=="rotate" and cursor.shake.enabled==false and cursor.shake.limit==7.0)
 calls=calls+1
end}
""", "\nassert(calls==1)")
    legacy = find_item(root, "cursor-draft-format-hyprlang")
    legacy.forceActiveFocus()
    QTest.keyClick(view, Qt.Key.Key_Return)
    assert root.property("clipboard") == lua_expected
    copy.forceActiveFocus()
    QTest.keyClick(view, Qt.Key.Key_Return)
    legacy_expected = ('plugin:dynamic-cursors {\n'
                       '    mode = rotate\n'
                       '    shake {\n'
                       '        enabled = false\n'
                       '        limit = 7.0\n'
                       '    }\n}\n')
    assert root.property("clipboard") == legacy_expected
    assert root.property("commands") == before
    # Even direct property tampering cannot turn the draft into arbitrary
    # executable text. The copy button follows the sanitized draft only.
    draft.setProperty("mode", 'tilt"; injected')
    assert draft.property("snippet") == "" and not copy.isEnabled()
    draft.setProperty("mode", "rotate")
    draft.setProperty("limit", 999)
    assert draft.property("snippet") == "" and not copy.isEnabled()
    draft.setProperty("limit", 7)
    assert root.property("clipboard") == legacy_expected
    before = root.property("commands")
    root.stageOffline()
    wait_for(lambda: find_item(root, "plugin-add-glass") is None)
    root.attempt("add", "glass")
    assert root.property("commands") == before + 1
    assert not update.isEnabled()
    assert not copy.isEnabled() and draft.property("snippet") == ""
    assert root.property("clipboard") == legacy_expected
    # Switch the single lazy draft owner to HyprGlass. Its sample class is
    # never implicit, and only the selected app's exact bytes can be copied.
    root.stageGlassReady()
    wait_for(lambda: find_item(root, "plugin-glass-draft") is not None
             and find_item(root, "plugin-disable-glass") is not None)
    root.route("glass")
    QTest.qWait(120)
    glass_button = find_item(root, "plugin-glass-draft")
    glass_button.forceActiveFocus()
    QTest.keyClick(view, Qt.Key.Key_Return)
    wait_for(lambda: find_item(root, "plugin-glass-config") is not None)
    glass_draft = find_item(root, "plugin-glass-config")
    wait_for(lambda: 0 <= glass_draft.mapToScene(QPointF(0, 0)).y() < root.height() - 70)
    assert not find_item(root, "plugin-cursor-config")
    glass_copy = find_item(root, "glass-draft-copy")
    assert not glass_copy.isEnabled()
    before = root.property("commands")
    assert root.property("clipboard") == legacy_expected
    app_choice = find_item(root, "glass-draft-app")
    app_choice.forceActiveFocus()
    QTest.keyClick(view, Qt.Key.Key_Down)
    assert glass_draft.property("appClass") == "kitty"
    blur = find_item(root, "glass-draft-blur")
    blur.forceActiveFocus()
    QTest.keyClick(view, Qt.Key.Key_Right)
    assert abs(glass_draft.property("blurValue") - 0.9) < 1e-8
    assert root.property("clipboard") == legacy_expected and root.property("commands") == before
    glass_copy.forceActiveFocus()
    QTest.keyClick(view, Qt.Key.Key_Return)
    kitty_expected = ('if hl.plugin.hyprglass then\n'
                      '    local hg = hl.plugin.hyprglass\n'
                      '    hg.preset("valora_example_kitty", {\n'
                      '        inherits = "subtle",\n'
                      '        glass_opacity = 0.80,\n'
                      '        blur_strength = 0.90,\n'
                      '        refraction_strength = 0.50,\n'
                      '        noise_strength = 0.10,\n'
                      '        self_sample = 0.0, xray = 0,\n'
                      '    })\n'
                      '    hl.window_rule({ match = { class = "^kitty$", fullscreen = false },\n'
                      '        tag = "+hyprglass_enabled" })\n'
                      '    hl.window_rule({ match = { class = "^kitty$", fullscreen = false },\n'
                      '        tag = "+hyprglass_preset_valora_example_kitty" })\n'
                      'end\n')
    assert root.property("clipboard") == kitty_expected
    assert "hg.config" not in kitty_expected and "hg.layer" not in kitty_expected
    verify_lua(kitty_expected, """
local preset_count=0
local rules={}
hl={plugin={hyprglass={preset=function(name, data)
 assert(name=="valora_example_kitty" and data.inherits=="subtle")
 assert(data.glass_opacity==0.8 and data.blur_strength==0.9 and data.refraction_strength==0.5)
 assert(data.noise_strength==0.1 and data.self_sample==0.0 and data.xray==0)
 preset_count=preset_count+1
end}},window_rule=function(rule)
 assert(rule.match.class=="^kitty$" and rule.match.fullscreen==false)
 rules[#rules+1]=rule.tag
end}
""", """
assert(preset_count==1 and #rules==2)
assert(rules[1]=="+hyprglass_enabled" and rules[2]=="+hyprglass_preset_valora_example_kitty")
""")
    app_choice.forceActiveFocus()
    QTest.keyClick(view, Qt.Key.Key_Down)
    assert glass_draft.property("appClass") == "foot"
    assert root.property("clipboard") == kitty_expected
    glass_copy.forceActiveFocus()
    QTest.keyClick(view, Qt.Key.Key_Return)
    foot_expected = kitty_expected.replace("kitty", "foot")
    assert root.property("clipboard") == foot_expected
    assert root.property("commands") == before
    glass_draft.setProperty("appClass", 'foot"; injected')
    assert glass_draft.property("snippet") == "" and not glass_copy.isEnabled()
    glass_draft.setProperty("appClass", "foot")
    glass_draft.setProperty("opacityValue", 100.0)
    assert glass_draft.property("snippet") == "" and not glass_copy.isEnabled()
    glass_draft.setProperty("opacityValue", 0.8)
    for width in (240, 380, 640):
        root.setProperty("pageWidth", width)
        QTest.qWait(120)
        bounds = glass_draft.mapToItem(root, 0, 0)
        assert bounds.x() >= 0 and bounds.x() + glass_draft.width() <= width + 1
        assert glass_copy.mapToItem(glass_draft, glass_copy.width(), 0).x() <= glass_draft.width()
    root.stageOffline()
    wait_for(lambda: glass_draft.property("snippet") == "")
    assert not glass_copy.isEnabled() and root.property("clipboard") == foot_expected
    assert not warnings, warnings

print("Plugin Studio QML: real cards, explicit pointer action, copy-only draft, exact Lua/Hyprlang cursor and single-app glass clipboard, deep-link and localized 240/380/640px layouts passed")
