"""Real runtime payload and profile. Fake only the unit manager, IPC and package sources."""
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
import runtime_transaction as deploy

spec = importlib.util.spec_from_file_location("update_valora", ROOT / "scripts/update-valora.py")
updater = importlib.util.module_from_spec(spec)
spec.loader.exec_module(updater)


def write(path, data, executable=False):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(data)
    if executable:
        path.chmod(0o755)


def fail_on(*errors):
    import contextlib

    @contextlib.contextmanager
    def expect():
        try:
            yield
        except errors:
            return
        raise AssertionError(f"expected {errors}")
    return expect()


def exercise_updater_serialization(home):
    """The updater's metadata must have the same owner as its runtime transaction."""
    tools = home / "tools"
    os.environ.update(HOME=str(home), XDG_CONFIG_HOME=str(home / "config"),
                      XDG_STATE_HOME=str(home / "state"), PATH=f"{tools}:{os.environ['PATH']}")
    # No actual remote lookup, even when running the pre-fix CLI.
    write(tools / "git", '#!/bin/sh\ntouch "$HOME/lookup"\nprintf "%s\\trefs/heads/main\\n" ' + "b" * 40 + '\n', True)
    updater._write_state({"current_revision": "a" * 40, "last_error": "", "extra": 42})
    updater._reset_log("a" * 40)
    updater._log("First update is still running")
    paths = (updater._state_file(), updater._log_file())
    before = [(p.read_bytes(), p.stat().st_ino, p.stat().st_mtime_ns) for p in paths]
    with deploy.transaction():
        # Invoke the actual CLI in a second process. A denied entrant may
        # report its own error, not change the first transaction's status/log.
        for revision in ("b" * 40, "c" * 40):
            child = subprocess.run([sys.executable, ROOT / "scripts/update-valora.py",
                                    "apply", "--revision", revision],
                                   capture_output=True, text=True, timeout=30)
            result = json.loads(child.stdout)
            assert child.returncode == 1 and not result["ok"]
            assert "Another Valora setup or update" in result["error"], result
            assert [(p.read_bytes(), p.stat().st_ino, p.stat().st_mtime_ns) for p in paths] == before
            assert not (home / "lookup").exists()
            assert not updater._state_file().with_suffix(".tmp").exists()

    # An owner may write both success and failure metadata, but never after
    # releasing its runtime lock. Keep source/activation mock-only for this
    # particular test; the broader deployment fixture verifies real staging.
    real_write, real_log, real_reset = updater._write_state, updater._log, updater._reset_log
    def requires_lock(operation):
        def checked(*args):
            with fail_on(RuntimeError):
                with deploy.transaction():
                    pass
            return operation(*args)
        return checked

    with patch.object(updater, "_write_state", side_effect=requires_lock(real_write)), \
            patch.object(updater, "_log", side_effect=requires_lock(real_log)), \
            patch.object(updater, "_reset_log", side_effect=requires_lock(real_reset)), \
            patch.object(updater, "_latest_revision", return_value="b" * 40), \
            patch.object(updater, "_emit") as output, \
            patch.object(deploy, "check_session"), \
            patch.object(updater, "_download_archive") as download, \
            patch.object(updater, "_safe_extract", return_value=ROOT), \
            patch.object(updater, "_validate_source"), \
            patch.object(updater, "_missing_dependencies", return_value=[]), \
            patch.object(updater, "_run"), \
            patch.object(deploy, "build", return_value=home / "stage"), \
            patch.object(deploy, "activate") as activate:
        assert updater.apply("c" * 40) == 1 and not download.called
        assert "channel changed" in updater._read_state()["last_error"]
        assert updater._read_state()["current_revision"] == "a" * 40
        activate.side_effect = RuntimeError("activation failed")
        assert updater.apply("b" * 40) == 1
        assert updater._read_state() == {"current_revision": "a" * 40, "last_error": "activation failed", "extra": 42}
        assert "ERROR: activation failed" in updater._log_file().read_text()
        activate.side_effect = None
        assert updater.apply("b" * 40) == 0 and activate.called
        assert output.call_args.args[0] == {"ok": True, "revision": "b" * 40, "restart": True}
        assert updater._read_state() == {"current_revision": "b" * 40, "last_error": "", "extra": 42}
        assert "Update installed successfully." in updater._log_file().read_text()
    # The lock is released normally on return, including the stale revision path.
    with deploy.transaction():
        pass


def exercise_updater_metadata_failures(home):
    """A writable runtime can be healthy even if auxiliary state/log writes fail."""
    os.environ.update(HOME=str(home), XDG_CONFIG_HOME=str(home / "config"),
                      XDG_STATE_HOME=str(home / "state"))
    old, new = "a" * 40, "b" * 40
    runtime = deploy.runtime_path()
    for path in ("shell.qml", "modules/valora/qmldir", "panelFamilies/ValoraFamily.qml"):
        write(runtime / path, "")
    write(runtime / "REVISION", old + "\n")
    write(runtime / "VERSION", (ROOT / "VERSION").read_text())
    write(runtime / "DEPENDENCY_PROFILE", "minimal\n")
    updater._write_state({"current_revision": old, "last_error": "prior update failed", "extra": 42})
    real_log = updater._log

    def activate(*args):
        write(runtime / "REVISION", new + "\n")

    def no_final_log(message):
        if message == "Update installed successfully.":
            raise OSError("log write failed")
        real_log(message)

    def no_error_log(message):
        if message.startswith("ERROR:"):
            raise OSError("log write failed")
        real_log(message)

    with patch.object(updater, "_latest_revision", return_value=new), \
            patch.object(updater, "_emit") as output, \
            patch.object(deploy, "check_session"), \
            patch.object(updater, "_download_archive"), \
            patch.object(updater, "_safe_extract", return_value=ROOT), \
            patch.object(updater, "_validate_source"), \
            patch.object(updater, "_missing_dependencies", return_value=[]), \
            patch.object(updater, "_run"), \
            patch.object(deploy, "build", return_value=home / "stage"), \
            patch.object(deploy, "activate", side_effect=activate) as activation:
        with patch.object(updater, "_write_state", side_effect=OSError("state write failed")), \
                patch.object(updater, "_log", side_effect=no_final_log):
            assert updater.apply(new) == 0
        assert updater._installed_revision() == new and activation.call_count == 1
        result = output.call_args.args[0]
        assert result["ok"] and result["revision"] == new and result["restart"]
        assert any("state write failed" in item for item in result["metadata_warnings"])
        assert any("log write failed" in item for item in result["metadata_warnings"])
        assert updater.check() == 0 and output.call_args.args[0]["last_error"] == ""
        # Failure before commit remains a failure, even if the state/log cannot
        # record it. Do not mask an activation error with a bookkeeping error.
        write(runtime / "REVISION", old + "\n")
        activation.side_effect = RuntimeError("activation failed")
        with patch.object(updater, "_write_state", side_effect=OSError("state write failed")), \
                patch.object(updater, "_log", side_effect=no_error_log):
            assert updater.apply(new) == 1
        assert updater._installed_revision() == old
        result = output.call_args.args[0]
        assert not result["ok"] and result["error"] == "activation failed"
        assert len(result["metadata_warnings"]) == 2
        # With metadata writable again, a new failure is tied to the real
        # current revision, so check() displays it rather than an old result.
        assert updater.apply(new) == 1
        assert updater._read_state()["current_revision"] == old
        with patch.object(updater, "_channel_version", return_value=(ROOT / "VERSION").read_text().strip()):
            assert updater.check() == 0 and output.call_args.args[0]["last_error"] == "activation failed"
        # A failed source-directory cleanup happens after the commit boundary.
        from contextlib import contextmanager
        real_temp = tempfile.TemporaryDirectory
        @contextmanager
        def cleanup_failure(*args, **kwargs):
            with real_temp(*args, **kwargs) as folder:
                yield folder
            raise OSError("temporary cleanup failed")
        activation.side_effect = activate
        with patch.object(updater.tempfile, "TemporaryDirectory", side_effect=cleanup_failure):
            assert updater.apply(new) == 0
        assert updater._installed_revision() == new
        assert any("temporary cleanup failed" in item for item in output.call_args.args[0]["metadata_warnings"])
    updater._state_file().write_bytes(b"\xff")
    assert updater._read_state() == {}
    (runtime / "REVISION").write_bytes(b"\xff")
    assert updater._installed_revision() == ""


def exercise(home):
    assert deploy.version_key("2.0.0-dev") < deploy.version_key("2.0.0-rc.1")
    assert deploy.version_key("2.0.0-rc.2") < deploy.version_key("2.0.0-rc.10") < deploy.version_key("2.0.0")
    assert deploy.version_key("2.0.0") < deploy.version_key("2.0.1-dev")
    for invalid in ("", "2-dev", "2.0.0-rc", "2.0.0-rc.0", "2.0.0-rc.01", "2.0.0-dev.1", "2.0.0\n2.0.0"):
        with fail_on(RuntimeError):
            updater._can_upgrade(invalid)
    config = home / "Desktop settings"
    profile = config / "valora"
    state = home / "state"
    tools = home / "tools"
    os.environ.update(HOME=str(home), XDG_CONFIG_HOME=str(config), XDG_STATE_HOME=str(state),
                      XDG_DATA_HOME=str(home / "data"), PATH=f"{tools}:{os.environ['PATH']}")
    os.environ.pop("HYPRLAND_INSTANCE_SIGNATURE", None)
    os.environ.pop("VALORA_RUNTIME", None)
    write(tools / "systemctl", """#!/bin/sh
echo "$*" >> "$HOME/units"
case "$*" in
  *is-active*) test -f "$HOME/running";;
  *" stop "*) rm -f "$HOME/running";;
  *" start "*) test ! -f "$HOME/reject" || { rm -f "$HOME/reject"; exit 1; }
    touch "$HOME/running";;
esac
""", True)
    write(tools / "qs", """#!/bin/sh
if test "$*" = "-c valora list --json"; then
    if test -f "$HOME/instances"; then cat "$HOME/instances"; else echo "No running instances for valora"; fi
    exit 0
fi
test "$*" = "-c valora ipc call runtime phase4" || exit 1
if test -f "$HOME/snapshot"; then cat "$HOME/snapshot"; exit; fi
echo '{"monitors":["DP-1"],"settings":{},"ready":true}'
""", True)
    write(tools / "hyprctl", '#!/bin/sh\ntest "$1" = version && echo "Hyprland 0.57.2"\n', True)
    runtime, cli = deploy.runtime_path(), deploy.cli_path()
    user_lua = config / "hypr/hyprland.lua"
    write(user_lua, '-- existing shortcuts\nhl.bind("SUPER + K", function() end)\n')
    # Fresh stage and setup. This helper never installs an OS package or a greeter.
    setup = ["bash", ROOT / "install/install-valora.sh", "--no-deps", "--no-login-theme", "--no-start"]
    result = subprocess.run(setup, capture_output=True, text=True)
    if result.returncode:
        raise AssertionError(result.stdout[-700:] + result.stderr[-900:])
    assert (runtime / "shell.qml").exists() and cli.stat().st_mode & 0o111
    version = (ROOT / "VERSION").read_text().strip()
    assert subprocess.check_output([cli, "--version"], text=True).split()[:2] == ["Valora", version]
    assert (runtime / "DEPENDENCY_PROFILE").read_text().strip() == "full"
    assert not (runtime / "scripts/valora").exists()
    assert "ValoraLocale.tr(" in (runtime / "modules/valora/ValoraSettingsLanguage.qml").read_text()
    assert (ROOT / "modules/valora/ValoraSettingsLanguage.qml").read_text().count("qsTr(")
    catalog = json.loads((runtime / "translations/ru_RU.json").read_text())
    for file in (ROOT / "translations/valora").glob("ru_RU*.json"):
        for key, value in json.loads(file.read_text()).items():
            assert catalog[key] == value, key
    assert not any((runtime / f).exists() for f in ("docs", "tests", ".git", "site", "install.sh", "assets/showcase", "assets/screenshots"))
    assert not deploy.recovery_path().exists() and not (home / "running").exists()
    managed_lua = config / "hypr/valora.lua"
    assert not (config / "hypr/valora.conf").exists()
    assert "SUPER + SHIFT + S" in managed_lua.read_text()
    for name in ("valoraLauncherToggle", "settingsToggle", "sidebarRightToggle", "valoraMediaOverlayToggle"):
        assert managed_lua.read_text().count("quickshell:" + name) == 1
    assert user_lua.read_text().count('require("valora")') == 1
    assert 'SUPER + K' in user_lua.read_text()
    (runtime / "VERSION").write_text("2.0.0-dev\n")
    (runtime / "REVISION").write_text("a" * 40 + "\n")
    with cli.open("a") as stream:
        stream.write("# old command\n")
    native = profile / "native.json"
    initial = json.loads(native.read_text())
    initial.update(schemaVersion=18, unknown={"x": 1})
    initial["features"].update(themePreset="paper", onlineLyrics=False)
    initial["wallpaper"].update(path="/tmp/Пейзаж #1.jpg", monitors={"DP-1": "/tmp/Пейзаж #1.jpg"})
    initial["desktopWidgets"]["freeLayouts"] = {"DP-1": {"clock": {"x": 0.18, "y": 0.81, "size": 1}}}
    initial["screenshot"]["save"] = True
    initial["settings"]["pins"] = ["glassGrain", "dockAutoHide"]
    initial["style"]["glassGrain"] = 0.57
    initial["bar"]["canvasPainter"] = True
    initial["display"]["nightEnabled"] = True
    # Reproduce the fields the pre-RC serializer does not know.
    delta = {"settings": "pins", "features": "onlineLyrics", "bar": "canvasPainter",
             "display": "nightEnabled", "style": "glassGrain"}
    old_defaults = json.loads((runtime / "defaults/native.json").read_text())
    for group, key in delta.items():
        old_defaults[group].pop(key)
    write(runtime / "defaults/native.json", json.dumps(old_defaults))
    initial["keybinds"].update(screenshot="SUPER+SHIFT+C", regionRecord="SUPER+SHIFT+D")
    write(native, json.dumps(initial))
    personal = {"themes.json": '{"presets":[{"name":"Sunset"}]}',
                "language": "ru_RU", "monitors.json": '{"DP-1":{"refreshRate":164.958}}',
                "autostart.conf": "# user command", "wallpapers/Природа.jpg": "unchanged"}
    for path, data in personal.items():
        write(profile / path, data)
    mode = state / "quickshell/valora/updater-mode.state"
    write(mode, "automatic\n")
    # A manual shell is outside the unit manager. Neither an upgrade nor
    # a second service start may race it, even with no foreground windows.
    instances = home / "instances"
    write(instances, '[{"pid":3124}]')
    with deploy.transaction() as work, fail_on(RuntimeError):
        deploy.activate(work, work / "incoming", ROOT / "scripts/valora")
    assert deploy.instance_pids() == [3124]
    assert subprocess.run([cli, "start"], capture_output=True).returncode == 1
    assert not (home / "running").exists()
    (home / "running").touch()
    write(instances, '[{"pid":3124},{"pid":3215}]')
    with fail_on(RuntimeError):
        deploy.check_session()
    write(instances, '{"pid":"bad"}')
    with fail_on(RuntimeError):
        deploy.instance_pids()
    instances.unlink()
    write(home / "snapshot", json.dumps({"ready": True, "monitors": ["DP-1"],
                                       "settings": {}, "lock": {"locked": True}}))
    for action in ("stop", "restart"):
        assert subprocess.run([cli, action], capture_output=True).returncode == 1
        assert (home / "running").exists()
    (home / "snapshot").unlink()
    with deploy.transaction() as work:
        with fail_on(RuntimeError):
            with deploy.transaction():
                pass
        stage = deploy.build(ROOT, work, "b" * 40, "minimal")
        assert json.loads(native.read_text()) == initial and (home / "running").exists()
        # Starting capture, locking or losing IPC while downloading must
        # leave the original unit, settings and recovery slot untouched.
        ready = {"monitors": ["DP-1"], "settings": {}, "ready": True}
        # systemd can report active while the bar layer is still missing.
        # Wait for the chosen outputs, bound the retry and keep legacy rollback.
        pending = {**ready, "bar": {"ready": False}}
        healthy = {**ready, "bar": {"ready": True}}
        with patch.object(deploy, "_systemctl", return_value=True), patch.object(deploy.time, "sleep"):
            with patch.object(deploy, "_runtime_snapshot", side_effect=[pending, healthy]) as probe:
                deploy._start()
                assert probe.call_count == 2
            with patch.object(deploy, "_runtime_snapshot", return_value=pending) as probe:
                with fail_on(RuntimeError):
                    deploy._start()
                assert probe.call_count == 24
            with patch.object(deploy, "_runtime_snapshot", return_value=ready):
                deploy._start()
        snapshot = home / "snapshot"
        for state_json in ("unreadable", "{}", json.dumps({**ready, "ready": "false"}),
                           json.dumps({**ready, "lock": {"locked": True}}),
                           json.dumps({**ready, "capture": {"recorder": {"owned": True}}}),
                           json.dumps({**ready, "capture": {"regionSelectorOpen": True}}),
                           json.dumps(json.dumps({**ready, "restartBlocker": "Saving settings"}))):
            write(snapshot, state_json)
            before = (home / "units").read_text().count(" stop ")
            with fail_on(RuntimeError):
                deploy.activate(work, stage, ROOT / "scripts/valora")
            assert (home / "units").read_text().count(" stop ") == before
            assert (home / "running").exists() and "old command" in cli.read_text()
            assert json.loads(native.read_text()) == initial and stage.exists()
            assert mode.read_text() == "automatic\n" and not deploy.recovery_path().exists()
        snapshot.unlink()
        unit = config / "systemd/user/valora.service"
        link = unit.parent / "default.target.wants/valora.service"
        launcher = home / "data/applications/valora-settings.desktop"
        icon = home / "data/icons/hicolor/scalable/apps/valora-settings.svg"
        legacy = user_lua.with_suffix(".conf")
        write(legacy, "# keep this too\n")
        saved = {path: (path.read_bytes(), path.stat().st_mode)
                 for path in (user_lua, managed_lua, unit, launcher, icon, legacy)}
        added = legacy.with_name("valora.conf")

        def setup_files():
            for path in saved:
                write(path, "updated")
                path.chmod(0o600)
            write(added, "generated")
            link.parent.mkdir(parents=True, exist_ok=True)
            link.symlink_to(unit)

        (home / "reject").touch()
        with fail_on(subprocess.CalledProcessError):
            deploy.activate(work, stage, ROOT / "scripts/valora", configure=setup_files)
        assert not added.exists() and not link.is_symlink()
        for path, (content, mode_bits) in saved.items():
            assert path.read_bytes() == content and path.stat().st_mode == mode_bits, path
        assert "--user daemon-reload" in (home / "units").read_text()
        assert (home / "running").exists() and "old command" in cli.read_text()
        assert (runtime / "VERSION").read_text().strip() == "2.0.0-dev"
        assert json.loads(native.read_text()) == initial and mode.read_text().strip() == "manual"
    with deploy.transaction() as work:
        stage = deploy.build(ROOT, work, "b" * 40, "minimal")
        # A second staging pass during activation would now fail. The installed
        # profile must still be upgraded after the old shell has stopped.
        localizer = stage / "scripts/localize-runtime.py"
        original_localizer = localizer.read_bytes()
        localizer.write_text('raise RuntimeError("localization ran twice")')
        deploy.activate(work, stage, ROOT / "scripts/valora")
        (runtime / "scripts/localize-runtime.py").write_bytes(original_localizer)
    assert updater._profile() == "minimal" and updater._installed_revision() == "b" * 40
    assert deploy.source_revision(runtime) == "b" * 40
    original = (runtime / "VERSION").read_bytes()
    (runtime / "VERSION").write_text("2.0.0-rc.1\n")
    for candidate, status, available, older in [
            ("2.0.0-dev", 0, False, True), ("2.0.0-rc.1", 0, True, False),
            ("2.0.0-rc.2", 0, True, False), ("2.0.0", 0, True, False), ("preview", 1, False, False)]:
        with patch.object(updater, "_latest_revision", return_value="c" * 40), \
                patch.object(updater, "_channel_version", return_value=candidate), \
                patch.object(updater, "_emit") as output:
            assert updater.check() == status
            result = output.call_args.args[0]
            assert result["ok"] == (status == 0)
            if result["ok"]:
                assert (result["available"], result["older"], result["latest_version"]) == (available, older, candidate)
    with patch.object(updater, "_latest_revision", return_value="b" * 40), \
            patch.object(updater, "_channel_version") as lookup, patch.object(updater, "_emit") as output:
        assert updater.check() == 0 and not output.call_args.args[0]["available"]
        lookup.assert_not_called()
    (runtime / "VERSION").write_bytes(original)
    assert "old command" not in cli.read_text() and (home / "running").exists()
    assert deploy.is_recovery(deploy.recovery_path())
    upgraded = json.loads(native.read_text())
    assert upgraded["schemaVersion"] == json.loads((ROOT / "defaults/native.json").read_text())["schemaVersion"]
    for key in ("features", "wallpaper", "desktopWidgets", "screenshot", "settings", "display", "style", "bar", "unknown"):
        assert upgraded[key] == initial[key], key
    for name in ("screenshot", "regionRecord"):
        assert upgraded["keybinds"][name] == initial["keybinds"][name]
    for path, data in personal.items():
        assert (profile / path).read_text() == data
    # Roll back through the installed command, with the old launcher and its
    # matching runtime restored as a pair. Personal settings remain untouched.
    write(mode, "automatic\n")
    write(home / "snapshot", json.dumps({**ready, "restartBlocker": "Recording"}))
    assert subprocess.run(["bash", cli, "rollback"], capture_output=True).returncode
    assert updater._installed_revision() == "b" * 40 and deploy.is_recovery(deploy.recovery_path())
    assert mode.read_text() == "automatic\n" and (home / "running").exists()
    (home / "snapshot").unlink()
    # A filesystem error at the final rename must leave both launchers
    # paired with their original runtimes, including during rollback.
    rename = Path.rename

    def reject_promotion(path, target):
        if path.name == "outgoing" and target == deploy.recovery_path():
            raise OSError("promotion failed")
        return rename(path, target)

    with patch.object(Path, "rename", reject_promotion), fail_on(OSError):
        deploy.rollback()
    assert (home / "running").exists() and "old command" not in cli.read_text()
    assert updater._installed_revision() == "b" * 40 and deploy.is_recovery(deploy.recovery_path())
    assert "old command" in (deploy.recovery_path() / "valora").read_text()
    assert (deploy.recovery_path() / "runtime/REVISION").read_text().strip() == "a" * 40
    write(mode, "automatic\n")
    subprocess.run(["bash", cli, "rollback"], check=True)
    assert mode.read_text() == "manual\n"
    assert updater._installed_revision() == "a" * 40 and "old command" in cli.read_text()
    assert updater._profile() == "full" and json.loads(native.read_text()) == upgraded
    assert (home / "running").exists() and deploy.is_recovery(deploy.recovery_path())
    assert not list(runtime.parent.glob(".valora-stage-*"))
    assert all((profile / path).read_text() == data for path, data in personal.items())
    data = native.read_bytes()
    write(native, "{bad json")
    with deploy.transaction() as work, fail_on(RuntimeError):
        deploy.activate(work, work / "incoming", ROOT / "scripts/valora")
    assert (home / "running").exists() and native.read_text() == "{bad json"
    native.write_bytes(data)
    copy = deploy.shutil.copy2

    def no_space(source, dest, **kwargs):
        if source == native:
            dest.write_bytes(data[:20])
            raise OSError("no space left")
        return copy(source, dest, **kwargs)

    with deploy.transaction() as work, patch.object(deploy.shutil, "copy2", no_space), fail_on(OSError):
        deploy.activate(work, work / "incoming", ROOT / "scripts/valora")
    assert native.read_bytes() == data and (home / "running").exists()
    assert updater._installed_revision() == "a" * 40 and deploy.is_recovery(deploy.recovery_path())
    with patch.object(updater, "_run", return_value=subprocess.CompletedProcess([], 0, "grim\nwf-recorder\n")) as run:
        assert updater._missing_dependencies(ROOT, updater._profile()) == ["grim", "wf-recorder"]
        assert "--full" in run.call_args.args[0]
        assert updater._missing_dependencies(ROOT, "minimal", preflight=True) == ["grim", "wf-recorder"]
        assert run.call_args.args[0][-2:] == ["--minimal", "--preflight"]
    with patch.object(updater, "_run", return_value=subprocess.CompletedProcess([], 0, "--overwrite\n")):
        with fail_on(RuntimeError):
            updater._missing_dependencies(ROOT, updater._profile())
    with patch.object(updater, "_latest_revision", return_value="b" * 40), patch.object(updater, "_download_archive") as download:
        assert updater.apply("c" * 40) == 1 and not download.called
    with patch.object(updater.shutil, "which", side_effect=lambda command: "/usr/bin/" + command), \
            patch.object(updater, "_run") as run:
        updater._install_dependencies(["grim", "wf-recorder"])
        assert run.call_args.args[0] == ["/usr/bin/pkexec", "/usr/bin/pacman", "-S", "--needed", "--noconfirm", "--", "grim", "wf-recorder"]
    # A legacy save loses RC-only fields. A future upgrade must fill only
    # those it lost and keep both explicit resets and edits to common fields.
    fields = deploy.recovery_path() / "profile-fields.json"
    assert fields.stat().st_mode & 0o777 == 0o600
    assert json.loads(fields.read_bytes()) == {group: {key: upgraded[group][key]} for group, key in delta.items()}
    old_session = json.loads(data)
    for group, key in delta.items():
        del old_session[group][key]
    old_session.pop("settings")
    old_session["bar"]["canvasPainter"] = False
    old_session["keybinds"]["regionRecord"] = ""
    old_session["wallpaper"]["monitors"] = {}
    write(native, json.dumps(old_session))
    (home / "reject").touch()
    with fail_on(subprocess.CalledProcessError):
        deploy.rollback()
    assert fields.exists() and json.loads(native.read_bytes()) == old_session
    deploy.rollback()
    assert updater._installed_revision() == "b" * 40
    restored = json.loads(native.read_bytes())
    for group, key in delta.items():
        assert restored[group][key] == old_session.get(group, {}).get(key, upgraded[group][key])
    assert restored["keybinds"]["regionRecord"] == "" and restored["wallpaper"]["monitors"] == {}
    assert not fields.exists()
    # Real staging and activation with a failing post-commit state write. The
    # installed revision and recovery pair, not the auxiliary JSON, determine
    # success. Exercise rollback through the resulting real recovery slot.
    before_update = json.loads(native.read_bytes())
    with patch.object(updater, "_latest_revision", return_value="c" * 40), \
            patch.object(updater, "_emit") as output, \
            patch.object(updater, "_download_archive"), \
            patch.object(updater, "_safe_extract", return_value=ROOT), \
            patch.object(updater, "_missing_dependencies", return_value=[]), \
            patch.object(updater, "_run"), \
            patch.object(updater, "_write_state", side_effect=OSError("state is read-only")):
        assert updater.apply("c" * 40) == 0
        result = output.call_args.args[0]
        assert result["ok"] and result["revision"] == "c" * 40 and result["metadata_warnings"]
    assert updater._installed_revision() == "c" * 40 and (home / "running").exists()
    assert (deploy.recovery_path() / "runtime/REVISION").read_text().strip() == "b" * 40
    assert json.loads(native.read_bytes()) == before_update
    assert all((profile / path).read_text() == value for path, value in personal.items())
    deploy.rollback()
    assert updater._installed_revision() == "b" * 40 and (home / "running").exists()
    assert json.loads(native.read_bytes()) == before_update
    data = native.read_bytes()
    # The journal must never erase a later external edit or follow a launcher
    # symlink. Neither case requires starting a real user service.
    with deploy.transaction() as work:
        journal = deploy._DesktopIntegration(work)
        write(managed_lua, "edited while stopping the service")
        with fail_on(RuntimeError):
            journal.configure(lambda: write(managed_lua, "setup"))
        journal.restore()
        assert managed_lua.read_text() == "edited while stopping the service"
    with deploy.transaction() as work:
        journal = deploy._DesktopIntegration(work)
        journal.configure(lambda: write(managed_lua, "setup"))
        write(managed_lua, "user edit after setup")
        journal.restore()
        assert managed_lua.read_text() == "user edit after setup"
    launcher.unlink()
    launcher.symlink_to(native)
    with deploy.transaction() as work, fail_on(RuntimeError):
        deploy._DesktopIntegration(work)
    assert native.read_bytes() == data

    # The update worker must exit cleanly after restarting its own reader.
    reader, writer = os.pipe()
    os.close(reader)
    with os.fdopen(writer, "wb") as pipe:
        probe = subprocess.run([sys.executable, "-c",
            "import runpy; runpy.run_path('update-valora.py')['_emit']({'ok': True})"],
            cwd=ROOT / "scripts", stdout=pipe, stderr=subprocess.PIPE)
    assert probe.returncode == 0 and not probe.stderr, probe.stderr

    # A user-created checkout must not be deleted on reinstall.
    (runtime / ".git").mkdir()
    with fail_on(RuntimeError):
        with deploy.transaction():
            pass


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as temp, patch.dict(os.environ):
        exercise_updater_serialization(Path(temp))
    with tempfile.TemporaryDirectory() as temp, patch.dict(os.environ):
        exercise_updater_metadata_failures(Path(temp))
    with tempfile.TemporaryDirectory() as temp, patch.dict(os.environ):
        exercise(Path(temp))
    print("Updater serialization, metadata failures, fresh install, migrations, dependency repair, failed start, rollback and user files passed.")
