"""Real portable profile, older format, archive deduplication and interrupted commit."""
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
from unittest.mock import patch
import zipfile

script = Path(__file__).resolve().parents[1] / "scripts" / "valora-backup.py"
spec = importlib.util.spec_from_file_location("backup", script)
backup = importlib.util.module_from_spec(spec)
spec.loader.exec_module(backup)


def call(*args, ok=True):
    result = subprocess.run([sys.executable, script, *args], text=True, capture_output=True, timeout=15)
    assert result.returncode == (0 if ok else 1), result
    data = json.loads(result.stdout)
    if not ok:
        assert data["ok"] is False and data["error"]
    return data


def files(directory):
    return {path.relative_to(directory): path.read_bytes() for path in directory.rglob("*") if path.is_file()}


with tempfile.TemporaryDirectory() as tmp, patch.dict(os.environ, {
    "HOME": tmp, "XDG_CONFIG_HOME": tmp + "/config", "XDG_STATE_HOME": tmp + "/state",
    "XDG_DATA_HOME": tmp + "/data",
}):
    config, state = backup.config_dir(), backup.state_dir()
    config.mkdir(parents=True)
    state.mkdir(parents=True)
    active = config / "native.json"
    modes = config / "monitors.json"
    scenes = state / "scenes.json"
    wall, other, avatar = [Path(tmp) / name for name in ("море #1.jpg", "forest.png", "avatar.png")]
    for path in (wall, other, avatar):
        path.write_bytes(path.name.encode())
    profile = {
        "schemaVersion": 12,
        "wallpaper": {"path": str(wall), "lockPath": wall.as_uri(),
                      "monitors": {"DP-1": str(wall), "HDMI-A-1": str(other)}},
        "profile": {"avatarPath": str(avatar)}, "keybinds": {"launcher": "SUPER + R"},
        "style": {"customAccent": "#657987"}, "futureSetting": ["keep"],
    }
    active.write_text(json.dumps(profile))
    modes.write_text('{"monitors":{"DP-1":{"vrr":1,"mode":"1920x1080@144.00"}}}')
    scenes.write_text('{"value":1}')
    local = config / "old.valora-backup"
    local.write_bytes(b"other local copy")
    output = Path(call("export", "--output", config / "archive")["path"])
    assert output.name == "archive.valora-backup"
    assert output.stat().st_mode & 0o777 == 0o600
    manifest = call("inspect", "--input", output)
    summary = call("inspect", "--summary", "--input", output)
    assert len(manifest["assets"]) == 5 and summary["files"] == 3
    with zipfile.ZipFile(output) as archive:
        assert not any(name.endswith(".valora-backup") for name in archive.namelist())
        assert len([name for name in archive.namelist() if name.startswith("assets/")]) == 3

    # Installation on a new account should no longer need the source files.
    for path in (wall, other, avatar, modes):
        path.unlink()
    active.write_text('{"schemaVersion":19,"keybinds":{"launcher":"SUPER + X"}}')
    scenes.write_text('{"value":2}')
    before = files(config)
    original_state = scenes.read_bytes()
    call("restore", "--input", output, "--revision", "file-changed", ok=False)
    assert files(config) == before and not (state / "restore-points").exists()

    # Simulate the config directory rename failing after state application.
    rename = os.replace

    def fail_final(source, target):
        if Path(target) == config and Path(source).name == "config":
            raise OSError("test interrupted activation")
        return rename(source, target)

    with patch.object(backup.os, "replace", fail_final):
        try:
            backup.restore_archive(output)
        except OSError as exc:
            assert "interrupted activation" in str(exc)
        else:
            raise AssertionError("an interrupted restore reported success")
    assert files(config) == before and scenes.read_bytes() == original_state
    assert not list((backup.data_dir() / "restored-assets").iterdir())

    result = call("restore", "--input", output, "--revision", summary["revision"])
    assert output.is_file() and local.read_bytes() == b"other local copy"
    restored = json.loads(active.read_text())
    for key in ("style", "keybinds", "futureSetting"):
        assert restored[key] == profile[key]
    assert json.loads(modes.read_text())["monitors"]["DP-1"]["vrr"] == 1
    assert json.loads(scenes.read_text())["value"] == 1
    wallpaper = restored["wallpaper"]
    assert wallpaper["path"] == wallpaper["lockPath"] == wallpaper["monitors"]["DP-1"]
    for original, new in ((wall, wallpaper["path"]), (other, wallpaper["monitors"]["HDMI-A-1"]),
                          (avatar, restored["profile"]["avatarPath"])):
        assert Path(new).read_bytes() == original.name.encode()
        assert backup.data_dir() in Path(new).parents
    recovery = Path(result["restorePoint"])
    assert recovery.exists() and len(list(recovery.parent.glob("*.valora-backup"))) == 2
    with zipfile.ZipFile(recovery) as archive:
        assert sorted(archive.namelist()) == ["config/native.json", "manifest.json", "state/scenes.json"]
    call("restore", "--input", recovery)
    assert json.loads(active.read_text())["keybinds"]["launcher"] == "SUPER + X"
    assert scenes.read_bytes() == original_state

    # An invalid archive must never enter the commit phase.
    preserved = files(config)
    for extra in ("state/restore-points/a", "config//native.json", "assets/missing.jpg"):
        bad = Path(tmp) / "incomplete.valora-backup"
        with zipfile.ZipFile(bad, "w") as archive:
            archive.writestr("config/native.json", json.dumps(profile))
            archive.writestr("manifest.json", json.dumps(dict(manifest, assets=[] if extra.startswith(("config", "state")) else manifest["assets"])))
            archive.writestr(extra, b"incomplete")
        call("inspect", "--input", bad, ok=False)
        call("restore", "--input", bad, ok=False)
        assert files(config) == preserved and scenes.read_bytes() == original_state

print("Private portable backup, per-monitor assets, profile rollback and safety restore passed")
