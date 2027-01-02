"""Plugin Studio's actual CLI and fixed-command boundary without third-party code."""
import importlib.util
import io
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "scripts/plugin_studio.py"
spec = importlib.util.spec_from_file_location("plugin_studio", SCRIPT)
studio = importlib.util.module_from_spec(spec)
spec.loader.exec_module(studio)


def entry(status, plugin_id):
    return next(row for row in status["entries"] if row["id"] == plugin_id)


def refuses(action, plugin_id, status):
    try:
        studio.command_for(action, plugin_id, status)
    except ValueError:
        return
    raise AssertionError((action, plugin_id))


def state(root, plugin_id, enabled=False, failed=False, url=None, extra=False, repo=None, rev=""):
    known = studio.CATALOG_BY_ID[plugin_id]
    name = known["repo"] if repo is None else repo
    path = root / name
    path.mkdir(exist_ok=True)
    file = path / "state.toml"
    file.write_text(
        f'[repository]\nname = "{name}"\nurl = "{url or known["url"]}"\nrev = "{rev}"\n'
        f'[{known["plugin"]}]\nenabled = {str(enabled).lower()}\nfailed = {str(failed).lower()}\n'
        + ('[CustardBars]\nenabled = true\nfailed = false\n' if extra else "")
    )
    return file


with tempfile.TemporaryDirectory() as temp:
    root = Path(temp)
    manager = root / "state"
    bin_dir = root / "bin"
    bin_dir.mkdir()
    log = root / "commands"
    ctl = bin_dir / "hyprctl"
    ctl.write_text("#!/usr/bin/env python3\nimport json, os, sys\n"
                   "with open(os.environ['COMMAND_LOG'], 'a') as f: f.write(' '.join(sys.argv[1:])+'\\n')\n"
                   "if 'version' in sys.argv: print(json.dumps({'version':os.environ.get('FIXTURE_VERSION','0.57.0'),"
                   "'commit':os.environ.get('FIXTURE_COMMIT',''), 'dirty':os.environ.get('FIXTURE_DIRTY')=='1'}))\n"
                   "elif 'getoption' in sys.argv:\n"
                   " name=sys.argv[-1]; language='lua' if name.startswith('plugin.') else 'hyprlang'\n"
                   " if name.startswith('plugin:hyprglass:'):\n"
                   "  if os.environ.get('FIXTURE_GLASS_SCHEMA') != '1': print('no such option')\n"
                   "  elif name.endswith('xray'): print(json.dumps({'option':name,'int':0}))\n"
                   "  else: print(json.dumps({'option':name,'float':0.6}))\n"
                   " elif language not in os.environ.get('FIXTURE_FORMATS','').split(','): print('no such option')\n"
                   " elif name.endswith('mode'): print(json.dumps({'option':name,'str':'tilt'}))\n"
                   " elif name.endswith('enabled'): print(json.dumps({'option':name,'bool':True}))\n"
                   " else: print(json.dumps({'option':name,'float': 0.0 if os.environ.get('FIXTURE_BAD_LIMIT')!='1' else 'invalid'}))\n"
                   "elif 'plugins' in sys.argv: print(os.environ.get('FIXTURE_LOADED','[]'))\n"
                   "else: print(os.environ.get('FIXTURE_LOADED','[]'))\n")
    ctl.chmod(0o755)
    for name in ("hyprpm", "kitty"):
        p = bin_dir / name
        p.write_text("#!/bin/sh\nexit 99\n")
        p.chmod(0o755)
    env = dict(os.environ, PATH=str(bin_dir) + ":" + os.environ["PATH"], COMMAND_LOG=str(log))
    env.pop("HYPRLAND_INSTANCE_SIGNATURE", None)
    env.pop("WAYLAND_DISPLAY", None)
    status = json.loads(subprocess.check_output([sys.executable, SCRIPT, "status"], env=env))
    assert status["state"] == "offline" and len(status["entries"]) == 6
    assert not status["actions"] and all(not row["actions"] for row in status["entries"])
    assert not log.exists()
    # The actual CLI refuses mutation on a non-Hyprland session.
    assert subprocess.run([sys.executable, SCRIPT, "launch", "add", "glass"], env=env).returncode == 2

    env.update(HYPRLAND_INSTANCE_SIGNATURE="fixture", WAYLAND_DISPLAY="wayland-test")
    with patch.dict(os.environ, env, clear=True), patch.object(studio, "manager_path", return_value=manager):
        def probe():
            return studio.snapshot()

        status = probe()
        assert status["state"] == "setup" and status["actions"] == ["update"]
        assert studio.command_for("update", "", status) == ["hyprpm", "update"]
        assert all(not row["actions"] for row in status["entries"])
        assert not manager.exists()  # status cannot initialize privilege-owned state
        (manager / "headersRoot").mkdir(parents=True)
        status = probe()
        assert status["state"] == "ready" and status["actions"] == ["update", "reload"]
        assert studio.command_for("add", "glass", status) == ["hyprpm", "add", studio.CATALOG_BY_ID["glass"]["url"]]
        refuses("add", "https://evil.example/;", status)
        refuses("add", "chroma", status)
        refuses("reload", "glass", status)
        refuses("enable", "glass", status)

        state(manager, "glass", enabled=False)
        status = probe()
        assert entry(status, "glass")["actions"] == ["enable", "remove"]
        assert studio.command_for("enable", "glass", status) == ["hyprpm", "enable", "hyprglass"]
        assert studio.command_for("remove", "glass", status) == ["hyprpm", "remove", "HyprGlass"]
        state(manager, "liquid", enabled=True)
        status = probe()
        assert entry(status, "liquid")["state"] == "enabled"
        assert entry(status, "liquid")["loaded"] == "no"
        assert entry(status, "glass")["conflict"]
        refuses("enable", "glass", status)
        assert studio.command_for("disable", "liquid", status) == ["hyprpm", "disable", "hyprliquid"]

        state(manager, "liquid", enabled=False)
        os.environ["FIXTURE_LOADED"] = '[{"name":"hyprliquid"}]'
        status = probe()
        assert entry(status, "liquid")["loaded"] == "yes"
        refuses("enable", "glass", status)
        refuses("remove", "liquid", status)

        os.environ["FIXTURE_LOADED"] = "[]"
        state(manager, "shade", extra=True)
        state(manager, "cursor", failed=True)
        status = probe()
        assert "enable" in entry(status, "shade")["actions"]
        refuses("remove", "shade", status)
        assert entry(status, "cursor")["state"] == "failed"
        refuses("enable", "cursor", status)
        assert "remove" in entry(status, "cursor")["actions"]

        renamed = state(manager, "overview", url="https://github.com/fork/Hyprspace")
        status = probe()
        assert entry(status, "overview")["state"] == "unverified"
        refuses("enable", "overview", status)
        refuses("add", "overview", status)
        renamed.unlink()
        renamed.parent.rmdir()
        state(manager, "overview", url=studio.CATALOG_BY_ID["overview"]["url"] + ".git")
        status = probe()
        assert "enable" in entry(status, "overview")["actions"]
        # Same plugin ID in another repository is ambiguous despite known URL.
        duplicate = state(manager, "overview", repo="Duplicate", url="https://github.com/other/duplicate")
        status = probe()
        assert entry(status, "overview")["state"] == "unverified"
        refuses("enable", "overview", status)
        duplicate.unlink()
        duplicate.parent.rmdir()

        # Missing/unknown live data cannot be interpreted as disabled.
        os.environ["FIXTURE_LOADED"] = "not-json"
        status = probe()
        assert not status["liveKnown"] and "reload" not in status["actions"]
        assert not any(row["actions"] for row in status["entries"])
        os.environ["FIXTURE_LOADED"] = "[]"
        # Verify the terminal path/argv boundary without executing the terminal.
        status = probe()
        with patch.object(studio, "snapshot", return_value=status), \
                patch.object(studio, "terminal_argv", return_value=["/fixture/kitty", "-e"]), \
                patch.object(studio.subprocess, "Popen") as start:
            studio.launch_terminal("enable", "overview")
            argv = start.call_args.args[0]
            assert argv[:2] == ["/fixture/kitty", "-e"]
            assert argv[-3:] == ["run", "enable", "overview"]
            assert start.call_args.kwargs["start_new_session"]
            assert "shell" not in start.call_args.kwargs

        bad = manager / "Bad"
        bad.mkdir()
        (bad / "state.toml").write_text("not toml")
        status = probe()
        assert status["state"] == "unreadable"
        assert not status["actions"] and not any(row["actions"] for row in status["entries"])
        (bad / "state.toml").unlink()
        bad.rmdir()
        os.environ["FIXTURE_VERSION"] = "0.48.1"
        status = probe()
        assert status["state"] == "unsupported" and not status["actions"]
        os.environ["FIXTURE_VERSION"] = "0.57.0"

        # Exact upstream documented pins + live option types; the repo hash
        # is deliberately not treated as the built plugin commit.
        state(manager, "cursor", enabled=True)
        os.environ["FIXTURE_LOADED"] = '[{"name":"dynamic-cursors"}]'
        os.environ["FIXTURE_FORMATS"] = "lua,hyprlang"
        for version, expected in (("0.54.3", ["hyprlang"]), ("0.55.0", ["hyprlang"]),
                                  ("0.56.2", ["hyprlang", "lua"]), ("0.57.2", ["lua"])):
            commit, revision, _ = studio.CURSOR_PINS[version]
            os.environ["FIXTURE_VERSION"] = version
            os.environ["FIXTURE_COMMIT"] = commit
            draft = entry(probe(), "cursor")
            assert draft["draftFormats"] == expected, draft
            assert draft["draftSource"].endswith(revision + "/README.md#configuration")
        count = len(log.read_text().splitlines())
        studio.snapshot(False)
        assert not any("getoption" in line for line in log.read_text().splitlines()[count:])
        os.environ["FIXTURE_BAD_LIMIT"] = "1"
        assert not entry(probe(), "cursor")["draftFormats"]
        os.environ.pop("FIXTURE_BAD_LIMIT")
        os.environ["FIXTURE_DIRTY"] = "1"
        assert not entry(probe(), "cursor")["draftFormats"]
        os.environ.pop("FIXTURE_DIRTY")
        state(manager, "cursor", enabled=True, rev="custom")
        assert not entry(probe(), "cursor")["draftFormats"]
        state(manager, "cursor", enabled=True)
        os.environ["FIXTURE_COMMIT"] = studio.CURSOR_PINS["0.55.0"][0]
        assert not entry(probe(), "cursor")["draftFormats"]  # mismatched exact release
        os.environ["FIXTURE_COMMIT"] = studio.CURSOR_PINS["0.57.2"][0]
        os.environ["FIXTURE_FORMATS"] = "hyprlang"
        assert not entry(probe(), "cursor")["draftFormats"]  # Lua schema absent
        os.environ["FIXTURE_FORMATS"] = "lua"
        os.environ["FIXTURE_LOADED"] = "[]"
        assert not entry(probe(), "cursor")["draftFormats"]
        os.environ["FIXTURE_LOADED"] = '[{"name":"dynamic-cursors"}]'
        state(manager, "cursor", enabled=False)
        assert not entry(probe(), "cursor")["draftFormats"]

        state(manager, "glass", enabled=True)
        state(manager, "liquid", enabled=False)
        os.environ["FIXTURE_LOADED"] = '[{"name":"hyprglass"}]'
        os.environ["FIXTURE_GLASS_SCHEMA"] = "1"
        for version in ("0.57.0", "0.57.2"):
            commit, revision, _ = studio.GLASS_PINS[version]
            os.environ["FIXTURE_VERSION"] = version
            os.environ["FIXTURE_COMMIT"] = commit
            draft = entry(probe(), "glass")
            assert draft["draftFormats"] == ["lua"], draft
            assert draft["draftSource"].endswith(revision + "/README.md#configuration")
        count = len(log.read_text().splitlines())
        studio.snapshot(False)
        assert not any("getoption" in line for line in log.read_text().splitlines()[count:])
        os.environ["FIXTURE_GLASS_SCHEMA"] = "0"
        assert not entry(probe(), "glass")["draftFormats"]
        os.environ["FIXTURE_GLASS_SCHEMA"] = "1"
        state(manager, "liquid", enabled=True)
        assert not entry(probe(), "glass")["draftFormats"]  # competing renderer
        state(manager, "liquid", enabled=False)
        state(manager, "glass", enabled=True, rev="custom")
        assert not entry(probe(), "glass")["draftFormats"]
        state(manager, "glass", enabled=True)
        os.environ["FIXTURE_DIRTY"] = "1"
        assert not entry(probe(), "glass")["draftFormats"]
        os.environ.pop("FIXTURE_DIRTY")
        os.environ["FIXTURE_VERSION"] = "0.57.1"
        os.environ["FIXTURE_COMMIT"] = studio.CURSOR_PINS["0.57.1"][0]
        assert not entry(probe(), "glass")["draftFormats"]  # missing upstream glass pin
        os.environ["FIXTURE_VERSION"] = "0.57.2"
        os.environ["FIXTURE_COMMIT"] = studio.GLASS_PINS["0.57.2"][0]
        os.environ["FIXTURE_LOADED"] = '[{"name":"hyprliquid"}]'
        assert not entry(probe(), "glass")["draftFormats"]
        os.environ["FIXTURE_LOADED"] = '[{"name":"hyprglass"}]'
        state(manager, "glass", enabled=False)
        assert not entry(probe(), "glass")["draftFormats"]

        # No probe ever invoked hyprpm, and no symlink state is accepted.
        (manager / "BadLink").symlink_to(root, target_is_directory=True)
        assert probe()["state"] == "unreadable"
        assert all(line.startswith("-j ") for line in log.read_text().splitlines())

    runtime = root / "runtime"
    runtime.mkdir(mode=0o700)
    class Tty(io.StringIO):
        def isatty(self):
            return True

    # The helper itself, not just its QML button, requires a real terminal and
    # a deliberate yes, and rechecks the consented action after the prompt.
    allowed = {"actions": ["update"], "entries": []}
    denied = {"actions": [], "entries": []}
    with patch.object(studio.os, "geteuid", return_value=1000), \
            patch.object(studio.sys, "stdin", Tty()), patch.object(studio.sys, "stdout", Tty()), \
            patch.object(studio, "snapshot", return_value=allowed), \
            patch("builtins.input", return_value="no"), patch.object(studio.subprocess, "call") as call:
        assert studio.run_terminal("update", "") == 0
        call.assert_not_called()
    with patch.dict(os.environ, {"XDG_RUNTIME_DIR": str(runtime)}), \
            patch.object(studio.os, "geteuid", return_value=1000), \
            patch.object(studio.sys, "stdin", Tty()), patch.object(studio.sys, "stdout", Tty()), \
            patch.object(studio, "snapshot", side_effect=[allowed, denied]), \
            patch("builtins.input", return_value="yes"), patch.object(studio.subprocess, "call") as call:
        try:
            studio.run_terminal("update", "")
        except ValueError:
            pass
        else:
            raise AssertionError("stale confirmation allowed")
        call.assert_not_called()
    with patch.dict(os.environ, {"XDG_RUNTIME_DIR": str(runtime), "PATH": str(bin_dir)}), \
            patch.object(studio.os, "geteuid", return_value=1000), \
            patch.object(studio.sys, "stdin", Tty()), patch.object(studio.sys, "stdout", Tty()), \
            patch.object(studio, "snapshot", return_value=allowed), \
            patch("builtins.input", return_value="yes"), patch.object(studio.subprocess, "call", return_value=0) as call:
        assert studio.run_terminal("update", "") == 0
        call.assert_called_once_with([str(bin_dir / "hyprpm"), "update"])
    with patch.dict(os.environ, {"XDG_RUNTIME_DIR": str(runtime)}):
        fd = studio.acquire_lock()
        try:
            try:
                studio.acquire_lock()
            except BlockingIOError:
                pass
            else:
                raise AssertionError("parallel mutating process allowed")
        finally:
            os.close(fd)
        fd = studio.acquire_lock()
        os.close(fd)

print("Plugin Studio: offline/setup/ready/installed/loaded/failed/conflict/URL ambiguity, terminal guard and lock passed")
