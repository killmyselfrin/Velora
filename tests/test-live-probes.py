"""Exercise the shipped live validators with private session and IPC fixtures."""
import json
import os
from pathlib import Path
import pty
import shutil
import stat
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]
SECRET = "PERSONAL_TEST_DATA"
QS = r'''#!/usr/bin/env python3
from pathlib import Path
import json, os, sys
root = Path(os.environ["HOME"])
assert sys.argv[1:5] == ["-c", "valora", "ipc", "call"]
target, action = sys.argv[5:7]
with (root / "calls").open("a") as log:
    print(target, action, file=log)
state = json.loads((root / "session").read_text())
native = root / "valora/native.json"
settings = json.loads(native.read_text())
bar = state["bar"]
bar["vertical"] = settings.get("bar", {}).get("vertical", False)
if target == "runtime" and action == "phase4":
    # Quickshell versions may quote a string result.
    raw = json.dumps(state)
    print(json.dumps(raw) if os.getenv("WRAPPED") else raw)
elif target == "bar" and action == "mode":
    print("vertical" if bar["vertical"] else "horizontal")
elif target == "bar":
    bar["open"] = action == "open"
    if os.getenv("EDIT") and bar["vertical"]:
        settings["wallpaper"] = "changed by another process"
        native.write_text(json.dumps(settings))
elif target == "lock":
    assert action == "status" or os.getenv("INTERACTIVE")
    print("true" if action == "secure" else "unlocked")
elif target == "region":
    assert os.getenv("INTERACTIVE")
    (root / "captured").touch()
else:
    section, key = {"taskManager": ("tasks", "open"), "overlay": ("chrome", "overlayOpen"),
                    "settings": ("settings", "open"), "osk": ("chrome", "oskOpen"),
                    "dropShelf": ("chrome", "dropShelfOpen"),
                    "screenTranslator": ("capture", "screenTranslatorOpen")}[target]
    if action != "status":
        state[section][key] = action != "close"
(root / "session").write_text(json.dumps(state))
'''


def fixture(root):
    scripts = root / SECRET / "scripts"
    scripts.mkdir(parents=True)
    for name in ("live-probe", "product-live-check", "release-live-check", "phase4-live-check", "runtime-smoke-check"):
        shutil.copyfile(ROOT / "scripts" / (name + ".sh"), scripts / (name + ".sh"))
    (scripts / "validate-runtime-payload.sh").write_text(f"echo {SECRET}\n")
    (scripts / "runtime-tools.py").write_text("import sys\nassert sys.argv[1:] == ['--core']\n")
    for item in ("VERSION", "REVISION", "shell.qml", "qmldir", "panelFamilies/ValoraFamily.qml", "scripts/lyrics-resolve.py",
                 "modules/valora/pam/fprintd.conf", "modules/valora/services/ValoraProcesses.qml",
                 "modules/valora/services/ValoraLyrics.qml"):
        path = scripts.parent / item
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(SECRET)
    for name in ("TaskManager", "Overlay", "RuntimeProbe", "Lock", "VerticalBar", "ScreenFrame",
                 "ScreenCorners", "RegionSelector", "ScreenTranslator", "SettingsSearch"):
        (scripts.parent / "modules/valora" / ("Valora" + name + ".qml")).touch()
    tools = root / "bin"
    tools.mkdir()
    commands = {
        "qs": QS,
        "hyprctl": r'''#!/bin/sh
if [ "$2" = monitors ]; then
    echo "$MONITORS"
else
    echo '{"title":"PERSONAL_TEST_DATA","fullscreen":2,"class":"PERSONAL_TEST_DATA"}'
fi
''',
        "wl-paste": r'''#!/bin/sh
test -e "$HOME/captured" || exit 1
printf '\211PNG\r\n\032\n\000\000\000\015IHDR\000\000\000\001\000\000\000\001'
exit "${CLIP_STATUS:-0}"
''',
        "lspci": f"#!/bin/sh\necho '00:01.0 0300: 8086:ab12 {SECRET}'\n",
        "pacman": f"#!/bin/sh\necho '{SECRET}'\necho 'qt6-base 6.12.1-1'\n",
        "systemctl": '#!/bin/sh\nexit "${INACTIVE:-0}"\n',
        "pgrep": f"#!/bin/sh\necho {SECRET}\n",
        "journalctl": "#!/bin/sh\nexit 0\n",
        "sleep": "#!/bin/sh\nexit 0\n",
    }
    for name, script in commands.items():
        path = tools / name
        path.write_text(script)
        path.chmod(0o700)
    env = dict(PATH=f"{tools}:{os.environ['PATH']}", HOME=str(root), VALORA_RUNTIME=str(scripts.parent),
               WAYLAND_DISPLAY=SECRET, HYPRLAND_INSTANCE_SIGNATURE=SECRET, XDG_CURRENT_DESKTOP="Hyprland:" + SECRET,
               XDG_CONFIG_HOME=str(root), XDG_STATE_HOME=str(root / SECRET),
               MONITORS=json.dumps([dict(name=SECRET, serial=SECRET, width=1280, height=800, refreshRate=165,
                                         activeWorkspace=dict(name=SECRET), scale=1.25, x=0, y=0)]))
    return scripts, env


def exercise(home):
    scripts, env = fixture(home)
    calls = home / "calls"
    native = home / "valora/native.json"
    native.parent.mkdir()
    original = '{"wallpaper":"Лето #1"}\n'
    native.write_text(original)
    session = home / "session"

    def run(script, *args, code=0, tty=None, **extra):
        master, slave = pty.openpty() if tty is not None else (None, subprocess.DEVNULL)
        try:
            if master is not None:
                os.write(master, tty)
                extra["INTERACTIVE"] = "yes"
            data = subprocess.run(["bash", scripts / (script + ".sh"), *args], env=env | extra,
                                  capture_output=True, text=True, timeout=16, stdin=slave)
        finally:
            if master is not None:
                os.close(master)
                os.close(slave)
        assert data.returncode == code, (script, code, data.returncode, data.stdout[-1300:], data.stderr[-500:])
        return data.stdout

    def reset(**changes):
        snapshot = dict(ready=True, primaryOpen=False, restartBlocker="", monitors=[dict(name=SECRET)],
                        bar=dict(ready=True, open=False, vertical=False), settings=dict(open=False),
                        lock=dict(locked=False), chrome=dict(overlayOpen=False), capture=dict(translationReady=True),
                        tasks=dict(open=False, busy=False, processCount=7), media=dict(available=True, title=SECRET, artist=SECRET),
                        lyrics=dict(status="matched", available=True, synced=True, loading=False, error=SECRET))
        session.write_text(json.dumps(snapshot | changes))
        calls.write_text("")

    def report(name, *args, **kwargs):
        path = home / (name + " report.txt")
        run("release-live-check", "--report", path, *args, **kwargs)
        assert stat.S_IMODE(path.stat().st_mode) == 0o600
        text = path.read_text()
        assert SECRET not in text and str(home) not in text, text
        return text

    reset()
    ok = report("normal", "--phase4", WRAPPED="1")
    assert "RELEASE VALIDATION: PASS" in ok and "8086:ab12" in ok and "qt6-base 6.12.1-1" in ok
    assert "Active fullscreen mode 2" in ok and '"refreshRate":165' in ok
    assert not json.loads(session.read_text())["tasks"]["open"]
    assert not json.loads(session.read_text())["chrome"]["overlayOpen"]
    previous = home / "normal report.txt"
    link = home / "linked"
    link.symlink_to(previous)
    for path in (previous, link):
        run("release-live-check", "--report", path, code=2)
        assert previous.read_text() == ok
    run("release-live-check", code=3, INACTIVE="1")
    run("release-live-check", code=3, INACTIVE="1")
    reports = list((home / SECRET / "valora/reports").glob("release-validation*.txt"))
    assert len(reports) == 2 and all(SECRET not in p.read_text() for p in reports)
    assert "PARTIAL" in report("nonTTY", "--full", code=3)
    assert not any(token in calls.read_text() for token in ("lock activate", "region screenshot", "screenTranslator translate"))
    reset()
    assert "FAIL" in report("broken", MONITORS='[{"name":"bad","width":0}]', code=1)
    assert not calls.read_text()
    assert "FAIL" in report("wrong compositor", HYPRLAND_INSTANCE_SIGNATURE="", code=1)
    assert not calls.read_text()
    reset(primaryOpen=True)
    assert "PARTIAL" in report("busy", code=3)
    assert "taskManager open" not in calls.read_text()
    reset(bar=dict(ready=False))
    run("runtime-smoke-check", "--log-file", calls, code=1)
    assert "FAIL" in report("bar", code=1)
    assert "taskManager open" not in calls.read_text()
    reset(media=dict(available=False))
    assert "PARTIAL" in report("no song", code=3)
    reset(lyrics=dict(status="matched", available=True, synced=False))
    run("product-live-check", code=3)
    reset(lyrics=dict(status="network-error", error=SECRET))
    assert "FAIL" in report("network", code=1)
    reset()
    run("runtime-smoke-check", "--log-file", calls, "--strict-logs")
    run("phase4-live-check", "--exercise", "--vertical")
    assert native.read_text() == original and not json.loads(session.read_text())["bar"]["open"]
    run("phase4-live-check", "--vertical", EDIT="1")
    assert json.loads(native.read_text()) == dict(wallpaper="changed by another process")
    assert not list(native.parent.glob(".phase4-*"))
    target = native.with_suffix(".bak")
    native.rename(target)
    native.symlink_to(target)
    run("phase4-live-check", "--vertical", code=1)
    assert native.is_symlink() and "changed by another process" in target.read_text()
    run("phase4-live-check", "--translate", code=3, tty=b"n\n")
    assert "screenTranslator translate" not in calls.read_text()
    run("phase4-live-check", "--translate", "--capture", "--lock", tty=b"yes\n")
    assert "screenTranslator translate" in calls.read_text() and "lock secure" in calls.read_text()
    (home / "captured").unlink()
    run("phase4-live-check", "--capture", tty=b"", CLIP_STATUS="1", code=1)


with tempfile.TemporaryDirectory() as test_home:
    exercise(Path(test_home))
print("Live validation gates, private reports, clipboard failures and reversible bar exercises passed.")
