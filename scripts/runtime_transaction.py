"""One staging, verification and recovery path for setup and online updates."""
from contextlib import contextmanager
import fcntl
import json
import os
from pathlib import Path
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import time

# Keep in sync with nix/package.nix. Never install an entire source checkout.
PAYLOAD = (
    "shell.qml", "qmldir", "VERSION", "assets", "translations",
    "modules/valora", "panelFamilies/ValoraFamily.qml",
    "defaults/native.json", "defaults/themes", "install/arch", "scripts",
)
MARKER = "Valora runtime recovery v1\n"


def config_home():
    return Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")


def runtime_path():
    return config_home() / "quickshell/valora"


def cli_path():
    return Path.home() / ".local/bin/valora"


def recovery_path():
    return runtime_path().with_name(".valora-previous")


def is_runtime(path):
    return (path.is_dir() and not path.is_symlink()
            and all((path / item).is_file() for item in
                    ("shell.qml", "modules/valora/qmldir", "panelFamilies/ValoraFamily.qml"))
            and not any((path / item).exists() for item in (".git", "install.sh", "install-valora.sh")))


def is_recovery(path):
    marker = path / "owner"
    return (not path.is_symlink() and marker.is_file() and not marker.is_symlink()
            and marker.read_text() == MARKER and is_runtime(path / "runtime")
            and (path / "valora").is_file() and not (path / "valora").is_symlink())


def _check_targets():
    active = runtime_path()
    previous = recovery_path()
    cli = cli_path()
    if active.resolve() != config_home().resolve() / "quickshell/valora" or active.is_symlink():
        raise RuntimeError(f"Refusing a redirected runtime: {active}")
    if active.exists() and not is_runtime(active):
        raise RuntimeError(f"Unrecognized installation, left untouched: {active}")
    if previous.is_symlink() or (previous.exists() and not is_recovery(previous)):
        raise RuntimeError(f"Unrecognized recovery directory, left untouched: {previous}")
    if cli.is_symlink() or (cli.exists() and (not cli.is_file() or b"VALORA_QS_CONFIG" not in cli.read_bytes())):
        raise RuntimeError(f"Unrecognized command, left untouched: {cli}")


@contextmanager
def transaction():
    parent = runtime_path().parent
    _check_targets()
    parent.mkdir(parents=True, exist_ok=True)
    # Lock the shared parent inode. No stale PID files after a crash.
    fd = os.open(parent, os.O_DIRECTORY | os.O_RDONLY)
    try:
        try:
            fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError as exc:
            raise RuntimeError("Another Valora setup or update is in progress.") from exc
        _check_targets()
        work = Path(tempfile.mkdtemp(prefix=".valora-stage-", dir=parent))
        try:
            yield work
        finally:
            # A second failure during recovery must not delete the user's
            # only working copy. Leave it on disk with an actionable path.
            if (work / "outgoing/runtime").exists():
                print(f"[Valora] Previous installation retained at {work / 'outgoing'}", file=sys.stderr)
            elif (work / "keep-integration").exists():
                print(f"[Valora] Desktop backups retained at {work}", file=sys.stderr)
            else:
                shutil.rmtree(work, ignore_errors=True)
    finally:
        os.close(fd)


def version_key(version):
    """Order development, numbered candidates and final releases numerically."""
    match = re.fullmatch(r"([0-9]+)\.([0-9]+)\.([0-9]+)(?:-(dev|rc\.([1-9][0-9]*)))?", version.strip())
    if not match:
        raise RuntimeError("Unsupported Valora VERSION")
    major, minor, patch, label, build = match.groups()
    phase = 2 if label is None else 0 if label == "dev" else 1
    return int(major), int(minor), int(patch), phase, int(build or 0)


def build(source, work, revision="", profile="full"):
    """Build on the destination filesystem. Do not migrate a running profile."""
    version_key((source / "VERSION").read_text(encoding="ascii"))
    if revision and not re.fullmatch(r"[a-f0-9]{40}", revision):
        raise ValueError("Invalid source revision")
    if profile not in ("full", "minimal"):
        raise ValueError("Invalid installation profile")
    stage = work / "incoming"
    stage.mkdir(mode=0o700)
    for entry in PAYLOAD:
        origin, target = source / entry, stage / entry
        target.parent.mkdir(parents=True, exist_ok=True)
        if origin.is_dir():
            excluded = ("screenshots", "showcase") if entry == "assets" else ()
            shutil.copytree(origin, target, symlinks=True,
                            ignore=shutil.ignore_patterns("__pycache__", "*.pyc", *excluded))
        else:
            shutil.copy2(origin, target)
    if revision:
        (stage / "REVISION").write_text(revision + "\n")
    (stage / "DEPENDENCY_PROFILE").write_text(profile + "\n")
    for script in ("prune-runtime.sh", "validate-runtime-payload.sh"):
        subprocess.run(["bash", source / "scripts" / script, stage], check=True,
                       env={**os.environ, "XDG_CONFIG_HOME": str(work / "empty")},
                       stdout=sys.stderr)
    return stage


def _replace(source, target, mode):
    target.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=target.parent, delete=False) as handle:
        temp = Path(handle.name)
    try:
        shutil.copyfile(source, temp)
        temp.chmod(mode)
        temp.replace(target)
    finally:
        temp.unlink(missing_ok=True)


def _systemctl(*args, check=True):
    return subprocess.run(["systemctl", "--user", *args, "valora.service"],
                          check=check, timeout=30, stdout=subprocess.DEVNULL).returncode == 0


def instance_pids(config="valora"):
    """Read Quickshell's per-config instance list, excluding IPC clients."""
    if not shutil.which("qs"):
        return []
    result = subprocess.run(["qs", "-c", config, "list", "--json"], capture_output=True, timeout=4)
    if result.returncode:
        raise RuntimeError("Cannot check running shells. Verify qs -c valora list --json before retrying.")
    if not result.stdout.strip() or result.stdout.startswith(b"No running instances for "):
        # Even with --json, Quickshell 0.3.2 prints a plain message here.
        return []
    try:
        entries = json.loads(result.stdout)
        if not isinstance(entries, list):
            raise ValueError
        pids = {item["pid"] for item in entries}
        if any(type(pid) is not int or pid < 2 for pid in pids):
            raise ValueError
    except (ValueError, KeyError, TypeError) as error:
        raise RuntimeError("Cannot verify running Quickshell instances. Check qs list --json.") from error
    return sorted(pids)


def check_session(managed=None, config="valora"):
    if managed is None:
        managed = _systemctl("--quiet", "is-active", check=False)
    pids = instance_pids(config)
    if len(pids) > 1:
        raise RuntimeError("Multiple Valora instances are running. Close the extra sessions first.")
    if pids and not managed:
        raise RuntimeError("Valora is running outside the user service. Exit the foreground shell before continuing.")
    if managed:
        _check_restart(config)


def _runtime_snapshot(config="valora"):
    """Probe the running configuration without opening or closing any surface."""
    try:
        probe = subprocess.run(["qs", "-c", config, "ipc", "call", "runtime", "phase4"],
                               capture_output=True, timeout=2)
        data = json.loads(probe.stdout) if probe.returncode == 0 else None
        if isinstance(data, str):
            data = json.loads(data)
        if (isinstance(data, dict) and data.get("ready") is True
                and isinstance(data.get("monitors"), list) and data["monitors"]
                and isinstance(data.get("settings"), dict)):
            return data
    except (OSError, ValueError, subprocess.TimeoutExpired):
        pass
    return None


def _check_restart(config="valora"):
    # A download, package repair or Polkit prompt may have taken minutes.
    # Check the live session, even if Settings allowed the original request.
    state = _runtime_snapshot(config)
    if not state:
        raise RuntimeError("Cannot verify the active Valora session. Retry when the desktop is ready.")
    reason = state.get("restartBlocker")
    if reason:
        raise RuntimeError(str(reason))
    # Older builds predate restartBlocker but report lock and recorder state.
    if state.get("lock", {}).get("locked"):
        raise RuntimeError("Unlock the session before restarting Valora.")
    capture = state.get("capture", {})
    if capture.get("regionSelectorOpen") or capture.get("recorder", {}).get("owned"):
        raise RuntimeError("Finish the screen capture before restarting Valora.")


def _start():
    _systemctl("reset-failed", check=False)
    _systemctl("start")
    # A Type=simple unit may return success before QML has loaded. Also require
    # a response from this configuration's IPC server, without toggling any UI.
    for _ in range(24):
        if not _systemctl("--quiet", "is-active", check=False):
            break
        state = _runtime_snapshot()
        # Pre-RC builds can still be rolled back. New builds publish the
        # readiness of the actual horizontal or vertical panel delegates.
        if state and state.get("bar", {}).get("ready", True) is True:
            return
        time.sleep(0.5)
    raise RuntimeError("Valora did not become ready. See journalctl --user -u valora.service")


def _manual_updates():
    state = Path(os.environ.get("XDG_STATE_HOME", Path.home() / ".local/state"))
    mode = state / "quickshell/valora/updater-mode.state"
    if mode.is_file() and not mode.is_symlink() and mode.read_text().strip() == "automatic":
        mode.write_text("manual\n")


class _DesktopIntegration:
    """Short-lived journal for the files changed by the setup script."""

    def __init__(self, work):
        root = config_home()
        data = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share")
        service = root / "systemd/user/valora.service"
        self.link = service.parent / "default.target.wants" / service.name
        self.enabled = self.link.is_symlink() or self.link.exists()
        self.service = service
        self.files = {}
        self.before = {}
        self.written = {}
        self.marker = work / "keep-integration"
        generated = {
            service: b"Description=Valora shell for Hyprland",
            data / "applications/valora-settings.desktop": b"Icon=valora-settings",
            data / "icons/hicolor/scalable/apps/valora-settings.svg": None,
        }
        paths = list(generated)
        for suffix in ("lua", "conf"):
            paths.extend(root / f"hypr/{name}.{suffix}" for name in ("hyprland", "valora"))
        for path in paths:
            marker = generated.get(path)
            if path in generated and path.is_symlink():
                raise RuntimeError(f"Refusing a linked desktop integration: {path}")
            if marker and path.is_file() and marker not in path.read_bytes():
                raise RuntimeError(f"Unrecognized desktop integration, left untouched: {path}")
            backup = work / f"desktop-{path.name}" if path.exists() else None
            if path.is_symlink():
                # Users often link their main entry point to a dotfiles repo.
                if path.stem != "hyprland":
                    continue
                path = path.resolve(strict=True)
            if path.exists() and not path.is_file():
                raise RuntimeError(f"Expected a regular file: {path}")
            self.before[path] = self.signature(path)
            if backup:
                shutil.copy2(path, backup)
            self.files[path] = backup

    @staticmethod
    def signature(path):
        try:
            item = path.lstat()
            return item.st_ino, item.st_mtime_ns, item.st_ctime_ns, item.st_size
        except FileNotFoundError:
            return None

    def configure(self, callback):
        for path, prior in self.before.items():
            if self.signature(path) != prior:
                raise RuntimeError(f"Desktop file changed during setup, retry: {path}")
        self.marker.touch()
        try:
            callback()
        finally:
            for path, prior in self.before.items():
                current = self.signature(path)
                if current != prior:
                    self.written[path] = current

    def restore(self):
        if self.service in self.written and not self.enabled and self.link.is_symlink() and self.link.resolve() == self.service.resolve():
            self.link.unlink()
        for path, written in self.written.items():
            # Do not overwrite an edit made while the new service was starting.
            if path.is_symlink() or self.signature(path) != written:
                print(f"[Valora] Concurrent change retained: {path}", file=sys.stderr)
                continue
            backup = self.files[path]
            if backup:
                _replace(backup, path, stat.S_IMODE(backup.stat().st_mode))
            else:
                path.unlink(missing_ok=True)
        if self.service in self.written:
            subprocess.run(["systemctl", "--user", "daemon-reload"], timeout=30, check=False)
        self.marker.unlink(missing_ok=True)


def _bridge_profile(work, active, stage, previous, outgoing, native):
    """Preserve settings an older shell drops when rewriting its native.json.

    The recovery slot owns just the fields the destination cannot represent.
    A later upgrade only fills missing keys. Never restore an entire snapshot
    over edits made while running the older version.
    """
    if not active.exists() or not (active / "defaults/native.json").is_file():
        return
    old = json.loads((active / "defaults/native.json").read_bytes())
    new = json.loads((stage / "defaults/native.json").read_bytes())
    profile = json.loads((work / "native.json").read_bytes())
    if not all(isinstance(value, dict) for value in (old, new, profile)):
        raise RuntimeError("Expected objects for the native settings and defaults")
    saved = previous / "profile-fields.json"
    returning = {}
    if is_recovery(previous) and saved.is_file() and not saved.is_symlink():
        returning = json.loads(saved.read_bytes())
        if not isinstance(returning, dict):
            raise RuntimeError("Invalid recovery preferences")
    removed = {}
    changed = False
    # Compare schema fields only. Never reconcile dynamic maps, autostart
    # commands, arbitrary plugin data or user-created key bindings.
    for group in ("settings", "display", "features", "bar", "style"):
        current = profile.get(group, {})
        before, after = old.get(group, {}), new.get(group, {})
        prior = returning.get(group, {})
        if not all(isinstance(value, dict) for value in (current, before, after, prior)):
            continue
        for key in before.keys() - after.keys():
            if key in current:
                removed.setdefault(group, {})[key] = current[key]
        for key in after.keys() - before.keys():
            if key not in current and key in prior:
                profile.setdefault(group, {})[key] = prior[key]
                changed = True
    if removed:
        with (outgoing / "profile-fields.json").open("x", encoding="utf-8") as file:
            os.fchmod(file.fileno(), 0o600)
            json.dump(removed, file, ensure_ascii=False)
    if changed:
        merged = work / "merged.json"
        merged.write_text(json.dumps(profile, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        _replace(merged, native.resolve(), stat.S_IMODE((work / "native.json").stat().st_mode))


def activate(work, stage, command, *, configure=None, start=True, pause_updates=False):
    """Retain one *working* version. A failed launch restores the old pair."""
    active, previous, cli = runtime_path(), recovery_path(), cli_path()
    outgoing, older = work / "outgoing", work / "older"
    native = config_home() / "valora/native.json"
    if native.exists():
        try:
            if not isinstance(json.loads(native.read_text()), dict):
                raise ValueError("expected an object")
        except (ValueError, OSError) as exc:
            raise RuntimeError(f"Cannot read {native}. Repair or back it up before updating: {exc}") from exc
    integration = _DesktopIntegration(work) if configure else None
    was_running = _systemctl("--quiet", "is-active", check=False)
    if was_running or active.exists():
        check_session(was_running)
    outgoing.mkdir(mode=0o700)
    (outgoing / "owner").write_text(MARKER)
    had_cli = cli.is_file()
    if had_cli:
        shutil.copy2(cli, outgoing / "valora")
    elif active.exists():
        # A missing launcher can be repaired on an existing installation.
        shutil.copy2(command, outgoing / "valora")
    if pause_updates:
        _manual_updates()
    if was_running:
        _systemctl("stop")
    installed = False
    saved_native = False
    try:
        # Do not replace a runtime re-opened manually during systemd stop.
        if active.exists() and instance_pids():
            raise RuntimeError("Valora is still running. Wait for it to exit before replacing its files.")
        if native.is_file():
            shutil.copy2(native, work / "native.json")
            saved_native = True
            _bridge_profile(work, active, stage, previous, outgoing, native)
        if active.exists():
            active.rename(outgoing / "runtime")
        stage.rename(active)
        installed = True
        _replace(command, cli, 0o755)
        # Migrate only once the old process has stopped saving its settings.
        subprocess.run(["bash", active / "scripts/prune-runtime.sh", active, "--profile-only"],
                       stdout=subprocess.DEVNULL, check=True)
        if integration:
            integration.configure(configure)
        if start or (start is None and was_running):
            _start()
        if (outgoing / "runtime").exists():
            if previous.exists():
                previous.rename(older)
            outgoing.rename(previous)
    except BaseException:
        # A rollback stages from inside 'previous'. If promoting the outgoing
        # directory failed, put that parent back before returning the stage.
        if older.exists():
            older.rename(previous)
        if installed:
            try:
                _systemctl("stop", check=False)
            except (OSError, subprocess.SubprocessError) as error:
                print(f"[Valora] Could not stop failed unit: {error}", file=sys.stderr)
            active.rename(stage)
            if had_cli:
                _replace(outgoing / "valora", cli, 0o755)
            else:
                cli.unlink(missing_ok=True)
        if (outgoing / "runtime").exists():
            (outgoing / "runtime").rename(active)
        if saved_native:
            _replace(work / "native.json", native.resolve(), stat.S_IMODE((work / "native.json").stat().st_mode))
        if integration:
            try:
                integration.restore()
            except (OSError, subprocess.SubprocessError) as error:
                # A read-only filesystem must not prevent recovery of the unit.
                print(f"[Valora] Could not restore all desktop files: {error}", file=sys.stderr)
        if was_running:
            _manual_updates()
            _systemctl("reset-failed", check=False)
            _systemctl("start", check=False)
        raise
    if integration:
        integration.marker.unlink(missing_ok=True)


def rollback():
    with transaction() as work:
        previous = recovery_path()
        if not is_recovery(previous):
            raise RuntimeError("No previous Valora installation available.")
        restored = previous / "runtime"
        subprocess.run(["bash", restored / "scripts/validate-runtime-payload.sh", restored],
                       stdout=sys.stderr, check=True)
        activate(work, restored, previous / "valora", start=None, pause_updates=True)
    print("Restored the previous Valora runtime and CLI. Automatic updates are paused.")
    if (recovery_path() / "profile-fields.json").is_file():
        print("Newer settings are kept in the recovery slot. Older shells may lack privacy controls such as offline lyrics.")


def source_revision(source):
    """Use the same identity in a checkout, a release archive and the installer."""
    if (source / ".git").exists():
        return subprocess.check_output(["git", "-C", source, "rev-parse", "HEAD"], text=True).strip()
    marker = source / "REVISION"
    return marker.read_text(encoding="ascii").strip() if marker.is_file() else ""


def install(source, profile, options):
    revision = source_revision(source)
    with transaction() as work:
        stage = build(source, work, revision, profile)
        def configure():
            subprocess.run(["bash", source / "install/install-valora.sh", *options],
                           env={**os.environ, "VALORA_SETUP_PHASE": "configure"}, check=True)
        # No compositor variable in a terminal does not imply a stopped unit.
        start = True if os.environ.get("HYPRLAND_INSTANCE_SIGNATURE") else None
        if "--no-start" in options:
            start = False
        activate(work, stage, source / "scripts/valora", configure=configure, start=start)
    version = (source / "VERSION").read_text().strip()
    display = f"{version} ({revision[:7]})" if revision else version
    print(f"[Valora] Installed {display}.")
    if recovery_path().exists():
        print("[Valora] Restore the previous version with: valora rollback")


if __name__ == "__main__":
    try:
        if sys.argv[1:2] == ["instances"] and len(sys.argv) == 3:
            for pid in instance_pids(sys.argv[2]):
                print(pid)
        elif sys.argv[1:2] == ["check-restart"] and len(sys.argv) == 3:
            check_session(True, sys.argv[2])
        elif sys.argv[1:] == ["rollback"]:
            rollback()
        elif sys.argv[1:2] == ["install"]:
            install(Path(__file__).resolve().parents[1], sys.argv[2], sys.argv[3:])
        else:
            raise SystemExit("Expected install PROFILE or rollback")
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as error:
        raise SystemExit(f"[Valora] {error}") from error
