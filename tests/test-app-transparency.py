"""Exercise the Qt app matcher and ensure background edits never reconfigure Hyprland."""
import json
import os
from pathlib import Path
import runpy
import sys
import tempfile
from unittest.mock import Mock, patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))

from PySide6.QtCore import QCoreApplication
from PySide6.QtQml import QJSEngine

ROOT = Path(__file__).resolve().parents[1]
app = QCoreApplication([])
engine = QJSEngine()


def evaluate(code):
    value = engine.evaluate(code)
    if value.isError():
        raise AssertionError(value.toString())
    return value.toVariant()


evaluate((ROOT / "modules/valora/config/AppTransparency.js").read_text())
evaluate("""
const firefox = { id: "firefox.desktop", name: "Firefox", startupClass: "firefox" }
var apps = catalog([{runningId: "Firefox", entry: firefox}, {runningId: "WezTerm"}],
                     [{entry: firefox}, {entry: {id:"org.kde.kate.desktop", name:"Kate"}},
                      {entry: {id:"org.gnome.Terminal", name:"Терминал", startupClass:"Gnome-terminal"}}])
""")
assert evaluate("apps.length") == 4
assert set(evaluate('matches(apps, "").map(a => a.appId)')) == {"Firefox", "WezTerm"}
assert evaluate('matches(apps, "fire")[0].appId') == "Firefox"
assert evaluate('matches(apps, "FIREFOX").length') == 1
assert evaluate('matches(apps, "терминал")[0].appId') == "Gnome-terminal"
assert evaluate('matches(apps, "Kate")[0].appId') == "org.kde.kate"
assert evaluate('matches(apps, "C++ App")[0].manual') is True
assert evaluate('matches(apps, ".*")') == []
assert evaluate('matches(apps, "fir").length') == 1
assert evaluate('adapter("com.mitchellh.ghostty.desktop")') == "ghostty"
assert evaluate('adapter("org.alacritty.Alacritty")') == "alacritty"
assert evaluate('adapter("demo.kitty")') == ""
assert evaluate('adapter("com.rioterm.Rio.desktop")') == "rio"
assert evaluate('adapter("org.wezfurlong.wezterm")') == "wezterm"
assert evaluate('capability("zen-browser")') == "manual"
assert evaluate('capability("org.kde.konsole.desktop")') == "manual"
assert evaluate('adapter("app.zen_browser.zen")') == ""
assert evaluate('guide("app.zen_browser.zen")') == "zen"
assert evaluate('capability("firefox")') == "unsupported"
assert evaluate('matches([], "Zen Browser")[0].capability') == "manual"
assert evaluate('sanitize([{appId:"zen",percent:10,background:true}])') == [{"appId":"zen","percent":10}]
assert evaluate('sanitize([{appId:"foot",percent:42,background:true},{appId:"footclient",percent:32}])') == [
    {"appId": "foot", "percent": 42, "background": True}]
assert evaluate('sanitize([{appId:"Firefox",percent:10,background:true}])') == [{"appId": "Firefox", "percent": 10}]

valid = [{"appId": "org.mozilla.firefox", "percent": 18},
         {"appId": "C++ App", "percent": 70},
         {"appId": "Заметки", "percent": 0}]
rules = valid + [{"appId": "ORG.mozilla.Firefox", "percent": 65}, None, {}, 1,
                 {"appId": "broken", "percent": True}, {"appId": "a", "percent": 15.5},
                 {"appId": "b", "percent": 101}, {"appId": "c", "percent": -1}]
rules += [{"appId": value, "percent": 12} for value in (
    "", " ", ".*", "a,b", "code\nexec = sample", 'A"})', "# test", "x" * 97,
    "demo|other", "x$", "app;test", "test\\w", "$HOME")]
assert evaluate(f"sanitize({json.dumps(rules)})") == valid

with tempfile.TemporaryDirectory() as temp, patch.dict(os.environ, {"XDG_CONFIG_HOME": ""}):
    os.environ["XDG_CONFIG_HOME"] = temp
    os.environ.pop("HYPRLAND_INSTANCE_SIGNATURE", None)
    sync = runpy.run_path(str(ROOT / "scripts/hyprland-sync.py"))
    write = sync["sync"]
    document = {"apps": {"transparency": rules}}
    limit = [{"appId": f"app-{i}", "percent": 15} for i in range(75)]
    assert evaluate(f"sanitize({json.dumps(limit)}).length") == 64
    config = sync["VALORA_CONFIG"]
    config.parent.mkdir()
    assert write() == (None, False)
    sync["HYPR_DIR"].mkdir()
    for fmt, marker, rule_line in (
        ("LEGACY", "# local", "windowrule = match:class (?i)^org[.]mozilla[.]firefox$, opacity 0.82 override"),
        ("LUA", "-- local", 'hl.window_rule({ match = { class = "(?i)^org[.]mozilla[.]firefox$" }, opacity = "0.82 override" })')
    ):
        snippet = sync[fmt + "_SNIPPET"]
        config.write_text(json.dumps(document))
        # Migrate only the previous Valora block. A hand-written rule with
        # similar syntax outside those markers belongs to the user.
        original = marker + "\n" + rule_line.replace("firefox", "myapp") + "\n"
        snippet.write_text(original + sync[fmt + "_START"] + "\n" + rule_line + "\n" + sync[fmt + "_END"] + "\n")
        assert write() == (snippet, True)
        first = snippet.read_text()
        assert first.startswith(original) and rule_line not in first
        assert first.count(" override") == 1
        before = snippet.stat()
        with patch.dict(write.__globals__, {"reload_hyprland": Mock(side_effect=AssertionError("unexpected reload"))}), \
                patch("sys.argv", ["hyprland-sync.py", "--apply", "--check-apply"]):
            for entries in ([], valid, valid[:1], [{"appId": "kitty", "percent": 100}], [], limit):
                config.write_text(json.dumps({"apps": {"transparency": entries}}))
                assert sync["main"]() == 0
                assert snippet.read_text() == first
                assert snippet.stat().st_ino == before.st_ino
                assert snippet.stat().st_mtime_ns == before.st_mtime_ns
        # Actual compositor preferences still work.
        config.write_text(json.dumps({"animations": {"enabled": False}}))
        assert write() == (snippet, True)
        assert write() == (snippet, False)

qml = (ROOT / "modules/valora/config/ValoraConfig.qml").read_text()
assert "onAppTransparencyChanged: scheduleSave()" in qml
signature = qml.split("function hyprlandSignature()", 1)[1].split("function applyDocument", 1)[0]
assert "transparency" not in signature.lower()
print("Qt app matching, user rule preservation, no window opacity rules or compositor reloads passed")
