"""No compositor, audio device or real clipboard needed."""
import json
import os
from pathlib import Path
import runpy
import shutil
import signal
import subprocess
import tempfile
import time

root = Path(__file__).resolve().parents[1]
scripts = root / "scripts"
sync = runpy.run_path(str(scripts / "hyprland-sync.py"))
defaults = json.loads((root / "defaults/native.json").read_text())
keybinds = defaults["keybinds"]
assert keybinds["screenshot"] == "SUPER + SHIFT + S"
assert keybinds["regionRecord"] == "SUPER + SHIFT + R"
assert sync["keybinds_from"]({}) == sync["keybinds_from"](defaults)
for mode in ("legacy", "lua"):
    lines = sync[mode + "_bind_lines"](sync["keybinds_from"](defaults))
    for action, key in (("regionScreenshot", "S"), ("regionRecord", "R")):
        matching = [line for line in lines if "quickshell:" + action in line]
        combo = f"SUPER SHIFT, {key}, global," if mode == "legacy" else f'"SUPER + SHIFT + {key}"'
        assert len(matching) == 1 and combo in matching[0], matching

with tempfile.TemporaryDirectory() as tmp:
    home = Path(tmp)
    commands = home / "bin"
    temp = home / "temp"
    commands.mkdir()
    temp.mkdir()
    env = dict(PATH=f"{commands}:{os.environ['PATH']}", HOME=tmp, XDG_CONFIG_HOME=tmp, XDG_RUNTIME_DIR=str(temp))
    runtime = home / "qs"
    shutil.copytree(scripts, runtime / "scripts")
    for item in ("qmldir", "shell.qml", "defaults/native.json", "panelFamilies/ValoraFamily.qml"):
        (runtime / item).parent.mkdir(exist_ok=True, parents=True)
        shutil.copy(root / item, runtime / item)
    (runtime / "modules/valora").mkdir(parents=True)
    native = home / "valora/native.json"
    native.parent.mkdir()

    def migrate(before, expected, version=18):
        native.write_text(json.dumps({"schemaVersion": version, "keybinds": before}))
        subprocess.run(["bash", scripts / "prune-runtime.sh", runtime], env=env, check=True, capture_output=True)
        after = json.loads(native.read_text())["keybinds"]
        assert after["regionRecord"] == expected, after
        assert all(after[k] == v for k, v in before.items() if k != "regionRecord")
        for mode in ("legacy", "lua"):
            binds = sync[mode + "_bind_lines"](sync["keybinds_from"]({"keybinds": after}))
            assert sum("quickshell:regionRecord" in line for line in binds) == bool(expected)

    migrate({"regionRecord": "", "screenshot": "ALT + F2"}, "SUPER + SHIFT + R")
    migrate({"regionRecord": "CTRL + Print"}, "CTRL + Print")
    migrate({"regionRecord": "", "app1Keys": "SHIFT + Win + r", "app1Command": "editor"}, "")
    migrate({"regionRecord": "", "launcher": "SUPER + SHIFT + R"}, "")
    migrate({"regionRecord": ""}, "", defaults["schemaVersion"])

    def executable(name, body, interpreter="bash"):
        path = commands / name
        path.write_text(f"#!/usr/bin/env {interpreter}\n{body}\n")
        path.chmod(0o700)

    executable("xdg-user-dir", """printf '%s/%s # снимки\\n' "$HOME" "$1" """)
    executable("grim", r"""
printf '%s\n' "$1" "$2" > "$HOME/target"
printf 'PNG' > "$3"
exit "${GRIM_EXIT:-0}"
""")
    executable("wl-copy", r"""
[[ $1 == --type && $2 == image/png ]] || exit 2
if [[ -n $NO_CLIP ]]; then exit 1; fi
cat > "$HOME/clipboard"
""")
    executable("pactl", r"""
case "$*" in
  get-default-sink) echo 'speaker.0' ;;
  'list short sources')
    printf '1\tinternal-mic\tmodule\n'
    if [[ -z $NO_AUDIO ]]; then printf '2\tspeaker.0.monitor\tmodule\n'; fi ;;
  *) exit 1 ;;
esac
""")
    executable("wf-recorder", """
from pathlib import Path
import json, os, signal, sys
home = Path(os.environ["HOME"])
out = Path(sys.argv[sys.argv.index("--file") + 1])
if os.environ.get("FAIL"): sys.exit(1)
def finish(*_):
    out.write_bytes(b"mp4-trailer")
    sys.exit(0)
signal.signal(signal.SIGINT, finish)
(home / "encoder").write_text(json.dumps(sys.argv[1:]))
signal.alarm(5)
signal.pause()
""", "python3")
    executable("ffprobe", """printf 'video\\n'; if [[ -z $MUTE ]]; then echo audio; fi""")

    def run(script, code, *args, **changes):
        result = subprocess.run(["bash", scripts / script, *args], env=dict(env, **changes),
                                capture_output=True, timeout=6)
        assert result.returncode == code, (result.returncode, result.stderr)

    screenshot = "screenshot.sh"
    record = "videos/record.sh"
    crop = "-1900,8 144x200"
    captures = home / "PICTURES # снимки/Screenshots"
    clipboard = home / "clipboard"
    run(screenshot, 0, "clipboard", "--region", crop)
    assert (home / "target").read_text().splitlines() == ["-g", crop]
    assert clipboard.read_bytes() == b"PNG" and not list(temp.iterdir()) and not captures.exists()
    clipboard.write_text("unchanged")
    run(screenshot, 6, "save", "--region", crop, GRIM_EXIT="1")
    assert clipboard.read_text() == "unchanged" and not list(captures.iterdir())
    run(screenshot, 4, "clipboard", "--region", crop, NO_CLIP="1")
    assert not list(temp.iterdir())
    run(screenshot, 7, "save", "--output", "DP-2", NO_CLIP="1")
    run(screenshot, 0, "save", "--output", "DP-2")
    assert (home / "target").read_text().splitlines() == ["-o", "DP-2"]
    files = list(captures.glob("*.png"))
    assert len(files) == 2 and all(p.stat().st_mode & 0o777 == 0o600 for p in files)
    run(screenshot, 2, "save", "--region", "0,0 1x0")
    run(record, 2, "--region", "0,0 1x2")
    run(record, 22, "--output", "DP-2", "--sound", NO_AUDIO="1")
    run(record, 24, "--output", "DP-2", FAIL="1")
    assert not list(home.rglob("*.mp4")) and not (home / "encoder").exists()

    def exercise(args, code=0, **changes):
        ready = home / "encoder"
        with subprocess.Popen(["bash", scripts / record, "--owned", *args], env=dict(env, **changes),
                              stdout=subprocess.PIPE, stderr=subprocess.PIPE) as process:
            limit = time.monotonic() + 3
            while not ready.exists() and process.poll() is None and time.monotonic() < limit:
                time.sleep(0.01)
            process.send_signal(signal.SIGTERM)
            stdout, stderr = process.communicate(timeout=6)
            assert process.returncode == code, (stdout, stderr)
            assert ("saved" in stdout.decode().splitlines()) == (code == 0)
            cmd = json.loads(ready.read_text())
            ready.unlink()
            file = Path(cmd[cmd.index("--file") + 1])
            assert file.stat().st_mode & 0o777 == 0o600 and file.read_bytes() == b"mp4-trailer"
            return cmd, file

    silent, mp4 = exercise(["--region", crop, "--output", "DP-1"])
    assert mp4.parent == home / "VIDEOS # снимки"
    assert not any(arg.startswith("--audio") for arg in silent)
    assert silent[silent.index("--geometry") + 1] == crop
    assert silent[silent.index("--output") + 1] == "DP-1"
    sound, mp4 = exercise(["--fullscreen", "--output", "DP-2", "--sound"], VALORA_RECORDING_DIR="My videos")
    assert "--audio=speaker.0.monitor" in sound and "--audio" not in sound
    assert mp4.parent == home / "My videos" and "--geometry" not in sound
    exercise(["--output", "DP-2", "--sound"], 25, MUTE="true")
    # xdg-user-dir is present but no user-dirs.dirs was created at login.
    executable("xdg-user-dir", 'echo "$HOME/"')
    run(screenshot, 0, "save", "--region", crop)
    assert len(list((home / "Pictures/Screenshots").glob("*.png"))) == 1
    _, default_mp4 = exercise(["--fullscreen", "--output", "DP-2"])
    assert default_mp4.parent == home / "Videos"
print("Capture bindings, migration, clipboard safety, private storage, monitor audio and graceful stop passed")
