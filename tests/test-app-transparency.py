"""Exercise the actual Qt matcher and both window-rule emitters without a compositor."""
import json
import os
from pathlib import Path
import re
import runpy
import tempfile
from unittest.mock import patch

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

valid = [{"appId": "org.mozilla.firefox", "percent": 18},
         {"appId": "C++ App", "percent": 70},
         {"appId": "Заметки", "percent": 0}]
rules = valid + [{"appId": "ORG.mozilla.Firefox", "percent": 65}, None, {}, 1,
                 {"appId": "broken", "percent": True}, {"appId": "a", "percent": 15.5},
                 {"appId": "b", "percent": 71}, {"appId": "c", "percent": -1}]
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
    patterns = sync["transparency_rules"](document)
    assert len(patterns) == len(valid)
    for (pattern, percent), rule in zip(patterns, valid):
        assert percent == rule["percent"]
        assert re.fullmatch(pattern, rule["appId"].upper())
        assert not re.fullmatch(pattern, "x" + rule["appId"])
    assert not re.fullmatch(patterns[0][0], "orgxmozilla.firefox")
    assert not re.fullmatch(patterns[1][0], "C App")
    limit = [{"appId": f"app-{i}", "percent": 15} for i in range(75)]
    assert evaluate(f"sanitize({json.dumps(limit)}).length") == 64
    assert len(sync["transparency_rules"]({"apps": {"transparency": limit}})) == 64
    config = sync["VALORA_CONFIG"]
    config.parent.mkdir()
    assert write() is None
    sync["HYPR_DIR"].mkdir()
    for fmt, marker, rule_line in (
        ("LEGACY", "# local", "windowrule = match:class (?i)^org[.]mozilla[.]firefox$, opacity 0.82 override"),
        ("LUA", "-- local", 'hl.window_rule({ match = { class = "(?i)^org[.]mozilla[.]firefox$" }, opacity = "0.82 override" })')
    ):
        snippet = sync[fmt + "_SNIPPET"]
        config.write_text(json.dumps(document))
        snippet.write_text(marker + "\n")
        assert write() == snippet
        first = snippet.read_text()
        assert first.startswith(marker + "\n") and rule_line in first
        assert first.count(" override") == 3 and "0.30 override" in first and "1.00 override" in first
        write()
        assert snippet.read_text() == first, "repeated sync duplicated rules"
        config.write_text("{}")
        write()
        assert " override" not in snippet.read_text() and marker in snippet.read_text()
    with patch.dict(write.__globals__, {"legacy_windowrule_v2": lambda: True}):
        assert sync["window_rule_lines"](document, lua=False)[1].startswith("windowrulev2 = opacity 0.82 override, class:")

print("Qt app matching, literal identities, limits and reversible Lua/Hyprlang opacity rules passed")
