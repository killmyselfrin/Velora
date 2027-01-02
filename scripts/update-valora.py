#!/usr/bin/env python3

from __future__ import annotations

import argparse
import json
import os
import pathlib
import re
import shutil
import socket
import subprocess
import sys
import tarfile
import tempfile
import time
import urllib.error
import urllib.request

import runtime_transaction as deploy

REPOSITORY = "killmyselfrin/Velora"
BRANCH = "main"
GIT_REMOTE_URL = f"https://github.com/{REPOSITORY}.git"
ARCHIVE_URL = f"https://codeload.github.com/{REPOSITORY}/tar.gz"
MAX_ARCHIVE_BYTES = 128 * 1024 * 1024
DOWNLOAD_ATTEMPTS = 3
DOWNLOAD_TIMEOUT = 35
REVISION_ATTEMPTS = 2
SHA_RE = re.compile(r"^[0-9a-f]{40}$")


def _state_home() -> pathlib.Path:
    return pathlib.Path(os.environ.get("XDG_STATE_HOME") or pathlib.Path.home() / ".local/state")


def _state_file() -> pathlib.Path:
    return _state_home() / "valora/updater.json"


def _log_file() -> pathlib.Path:
    return _state_home() / "valora/update.log"


def _read_state() -> dict:
    try:
        value = json.loads(_state_file().read_text(encoding="utf-8"))
        return value if isinstance(value, dict) else {}
    except (OSError, UnicodeError, json.JSONDecodeError):
        return {}


def _write_state(state: dict) -> None:
    path = _state_file()
    path.parent.mkdir(parents=True, exist_ok=True)
    temp = path.with_suffix(".tmp")
    temp.write_text(json.dumps(state, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    temp.replace(path)


def _reset_log(revision: str) -> None:
    path = _log_file()
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(f"Valora update transaction -> {revision}\n", encoding="utf-8")


def _log(message: str) -> None:
    path = _log_file()
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("a", encoding="utf-8") as handle:
        handle.write(message.rstrip() + "\n")


def _emit(payload: dict) -> None:
    try:
        print(json.dumps(payload, ensure_ascii=False, separators=(",", ":")), flush=True)
    except BrokenPipeError:
        # The transient update unit outlives the old Settings window. Its
        # reader disappears on a successful restart, after state is durable.
        with open(os.devnull, "wb") as sink:
            os.dup2(sink.fileno(), sys.stdout.fileno())


def _request(url: str):
    return urllib.request.Request(url, headers={"User-Agent": "Valora-Updater/2"})


def _retryable_network_error(exc: BaseException) -> bool:
    if isinstance(exc, urllib.error.HTTPError):
        return exc.code in {408, 429, 500, 502, 503, 504}
    if isinstance(exc, urllib.error.URLError):
        return True
    if isinstance(exc, (TimeoutError, socket.timeout, ConnectionError)):
        return True
    message = str(exc).lower()
    return "timed out" in message or "temporary failure" in message or "connection reset" in message


def _latest_revision() -> str:
    git = shutil.which("git")
    if not git:
        raise RuntimeError("git is required to check for Valora updates")

    ref = f"refs/heads/{BRANCH}"
    last_error = "GitHub revision check failed"
    for attempt in range(1, REVISION_ATTEMPTS + 1):
        try:
            result = subprocess.run(
                [git, "ls-remote", "--heads", GIT_REMOTE_URL, ref],
                check=True,
                text=True,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                timeout=15 if attempt == 1 else 25,
            )
        except subprocess.TimeoutExpired:
            last_error = "GitHub revision check timed out"
            if attempt < REVISION_ATTEMPTS:
                time.sleep(attempt)
                continue
            raise RuntimeError(last_error)
        except subprocess.CalledProcessError as exc:
            detail = (exc.stderr or "").strip().splitlines()
            last_error = detail[-1] if detail else "git ls-remote failed"
            if attempt < REVISION_ATTEMPTS:
                time.sleep(attempt)
                continue
            raise RuntimeError(last_error) from exc

        for line in result.stdout.splitlines():
            fields = line.split()
            if len(fields) >= 2 and fields[1] == ref:
                revision = fields[0].lower()
                if SHA_RE.fullmatch(revision):
                    return revision
        last_error = "GitHub returned an invalid channel revision"
        if attempt < REVISION_ATTEMPTS:
            time.sleep(attempt)

    raise RuntimeError(last_error)


def _installed_revision() -> str:
    try:
        value = (deploy.runtime_path() / "REVISION").read_text(encoding="utf-8").strip().lower()
        if SHA_RE.fullmatch(value):
            return value
    except (OSError, UnicodeError):
        pass

    # Only legacy installations used updater.json as their source of truth.
    # After rollback it can describe a different build than the restored one.
    if (deploy.runtime_path() / "DEPENDENCY_PROFILE").is_file():
        return ""
    value = str(_read_state().get("current_revision", "")).lower()
    return value if SHA_RE.fullmatch(value) else ""


def _can_upgrade(version: str) -> bool:
    candidate = deploy.version_key(version)
    current = deploy.runtime_path() / "VERSION"
    return not current.is_file() or candidate >= deploy.version_key(current.read_text())


def _channel_version(revision: str) -> str:
    url = f"https://raw.githubusercontent.com/{REPOSITORY}/{revision}/VERSION"
    with urllib.request.urlopen(_request(url), timeout=12) as result:
        return result.read(128).decode("ascii").strip()


def check() -> int:
    current = _installed_revision()
    try:
        latest = _latest_revision()
        version = _channel_version(latest) if current != latest else ""
        available = current != latest and _can_upgrade(version)
    except Exception as exc:
        _emit({"ok": False, "error": str(exc)})
        return 1

    state = _read_state()
    # The installed REVISION is authoritative. A previous build's cached
    # failure is stale after a rollback or a successful activation whose
    # auxiliary state could not be written. Keep legacy unscoped errors.
    recorded = str(state.get("current_revision", "")).lower()
    last_error = str(state.get("last_error", ""))
    if current and SHA_RE.fullmatch(recorded) and current != recorded:
        last_error = ""
    _emit(
        {
            "ok": True,
            "repository": REPOSITORY,
            "channel": BRANCH,
            "current": current,
            "latest": latest,
            "latest_version": version,
            "available": available,
            "older": current != latest and not available,
            "last_error": last_error,
        }
    )
    return 0


def _download_archive(revision: str, destination: pathlib.Path) -> None:
    url = f"{ARCHIVE_URL}/{revision}"
    last_error: BaseException | None = None

    for attempt in range(1, DOWNLOAD_ATTEMPTS + 1):
        destination.unlink(missing_ok=True)
        total = 0
        try:
            with urllib.request.urlopen(_request(url), timeout=DOWNLOAD_TIMEOUT) as response, destination.open("wb") as output:
                while True:
                    chunk = response.read(1024 * 1024)
                    if not chunk:
                        break
                    total += len(chunk)
                    if total > MAX_ARCHIVE_BYTES:
                        raise RuntimeError("update archive exceeds the safety limit")
                    output.write(chunk)
            if total <= 0:
                raise RuntimeError("update archive is empty")
            return
        except Exception as exc:
            destination.unlink(missing_ok=True)
            last_error = exc
            if not _retryable_network_error(exc) or attempt >= DOWNLOAD_ATTEMPTS:
                break
            _log(f"Archive download attempt {attempt}/{DOWNLOAD_ATTEMPTS} failed: {exc}; retrying.")
            time.sleep(attempt * 2)

    if last_error is not None and (isinstance(last_error, (TimeoutError, socket.timeout)) or "timed out" in str(last_error).lower()):
        raise RuntimeError(f"GitHub archive download timed out after {DOWNLOAD_ATTEMPTS} attempts") from last_error
    raise RuntimeError(f"GitHub archive download failed after {DOWNLOAD_ATTEMPTS} attempts: {last_error}") from last_error


def _safe_extract(archive: pathlib.Path, destination: pathlib.Path) -> pathlib.Path:
    destination = destination.resolve()
    with tarfile.open(archive, "r:gz") as tar:
        members = tar.getmembers()
        if not members:
            raise RuntimeError("update archive is empty")
        if len(members) > 20000 or sum(item.size for item in members) > 384 * 1024 * 1024:
            raise RuntimeError("update contents exceed the safety limit")
        for member in members:
            name = pathlib.PurePosixPath(member.name)
            if name.is_absolute() or ".." in name.parts:
                raise RuntimeError("unsafe path in update archive")
            if member.isdev() or member.isfifo():
                raise RuntimeError("unsupported special file in update archive")
        tar.extractall(destination, members=members, filter="data")

    for candidate in destination.iterdir():
        if candidate.is_dir() and (candidate / "install-valora.sh").is_file():
            return candidate
    raise RuntimeError("Valora source root was not found in the archive")


def _validate_source(root: pathlib.Path) -> None:
    required = [
        "shell.qml",
        "qmldir",
        "VERSION",
        "assets",
        "translations",
        "modules/valora",
        "modules/valora/qmldir",
        "modules/valora/services/qmldir",
        "panelFamilies/ValoraFamily.qml",
        "defaults/native.json",
        "defaults/themes",
        "install/arch",
        "scripts/install-deps.sh",
        "scripts/runtime_transaction.py",
        "scripts/prune-runtime.sh",
        "scripts/validate-runtime-payload.sh",
        "scripts/valora",
    ]
    missing = [entry for entry in required if not (root / entry).exists()]
    if missing:
        raise RuntimeError("update payload is incomplete: " + ", ".join(missing))


def _run(command: list[str], *, cwd: pathlib.Path | None = None) -> subprocess.CompletedProcess[str]:
    result = subprocess.run(
        command,
        cwd=cwd,
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
    )
    if result.stdout:
        _log(result.stdout)
    if result.returncode != 0:
        tail = [line for line in (result.stdout or "").splitlines() if line.strip()]
        detail = tail[-1] if tail else f"exit status {result.returncode}"
        raise RuntimeError(detail)
    return result


def _profile() -> str:
    # Use the same resolver as setup and doctor. A corrupt marker must not
    # expand a minimal installation to the full desktop profile.
    script = pathlib.Path(__file__).with_name("install-deps.sh")
    return subprocess.check_output(["bash", script, "--profile"], text=True,
                                   env={**os.environ, "VALORA_RUNTIME": str(deploy.runtime_path())}).strip()


def _missing_dependencies(root: pathlib.Path, profile: str, *, preflight=False) -> list[str]:
    action = "--preflight" if preflight else "--missing"
    result = _run(["bash", str(root / "scripts/install-deps.sh"), "--" + profile, action])
    packages = [line.strip() for line in result.stdout.splitlines() if line.strip()]
    if any(not re.fullmatch(r"[a-z0-9][a-z0-9@._+-]*", name) for name in packages):
        raise RuntimeError("Unexpected package name in dependency manifest")
    return packages


def _install_dependencies(packages: list[str]) -> None:
    if not packages:
        return
    pkexec = shutil.which("pkexec")
    pacman = shutil.which("pacman")
    if not pkexec or not pacman:
        raise RuntimeError("dependency repair requires pacman and Polkit authorization")
    _log("Installing missing desktop dependencies: " + ", ".join(packages))
    _run([pkexec, pacman, "-S", "--needed", "--noconfirm", "--", *packages])


def _record_result(revision: str, error: str, warnings: list[str]) -> None:
    """Best-effort metadata; never change the outcome of runtime activation."""
    try:
        state = _read_state()
        state.update({"current_revision": revision, "last_error": error})
        _write_state(state)
    except (OSError, UnicodeError) as exc:
        warnings.append(f"Could not save updater status: {exc}")
    try:
        _log("ERROR: " + error if error else "Update installed successfully.")
    except (OSError, UnicodeError) as exc:
        warnings.append(f"Could not write update log: {exc}")


def _with_warnings(payload: dict, warnings: list[str]) -> dict:
    if warnings:
        payload["metadata_warnings"] = warnings
    return payload


def _apply_locked(revision: str, work: pathlib.Path) -> tuple[int, dict]:
    """Keep the shared log and state inside the deployment lock as well."""
    activated = False
    warnings = []
    try:
        latest = _latest_revision()
        if revision != latest:
            raise RuntimeError("The channel changed. Check for updates again before installing.")
        _reset_log(revision)
        _log("Resolving official Valora archive.")

        with tempfile.TemporaryDirectory(prefix="valora-update-source-") as temp_raw:
            # Catch a foreground process before downloading or prompting
            # for packages. Activation checks again after staging.
            deploy.check_session()
            temp = pathlib.Path(temp_raw)
            archive = temp / "valora.tar.gz"
            extracted = temp / "source"
            extracted.mkdir()

            _download_archive(revision, archive)
            source_root = _safe_extract(archive, extracted)
            _validate_source(source_root)
            if not _can_upgrade((source_root / "VERSION").read_text()):
                raise RuntimeError("The channel is older than this installation. Use valora rollback for recovery.")

            profile = _profile()
            missing = _missing_dependencies(source_root, profile, preflight=True)
            if missing:
                _install_dependencies(missing)
                unresolved = _missing_dependencies(source_root, profile)
                if unresolved:
                    raise RuntimeError("Packages are still missing: " + ", ".join(unresolved))
            capture_args = ["--core"] if profile == "minimal" else []
            _run(["python3", str(source_root / "scripts/runtime-tools.py"), *capture_args])
            _log("Building and verifying the new runtime.")
            stage = deploy.build(source_root, work, revision, profile)
            _log("Activating the new runtime and waiting for Quickshell IPC.")
            deploy.activate(work, stage, source_root / "scripts/valora")
            activated = True
    except Exception as exc:
        if not activated:
            message = str(exc) or type(exc).__name__
            _record_result(_installed_revision(), message, warnings)
            return 1, _with_warnings({"ok": False, "error": message, "log": str(_log_file())}, warnings)
        # Activation already verified runtime IPC and promoted recovery. A
        # subsequent temporary-source cleanup error cannot undo that commit.
        warnings.append(f"Could not clean up update source: {exc}")

    _record_result(revision, "", warnings)
    return 0, _with_warnings({"ok": True, "revision": revision, "restart": True}, warnings)


def apply(revision: str) -> int:
    revision = revision.strip().lower()
    if not SHA_RE.fullmatch(revision):
        _emit({"ok": False, "error": "invalid requested revision"})
        return 2

    try:
        # Acquire before resolving the channel or touching updater metadata.
        # A concurrent setup, update or rollback owns the shared runtime;
        # a rejected entrant must not truncate its log or change its status.
        with deploy.transaction() as work:
            status, payload = _apply_locked(revision, work)
    except Exception as exc:
        # We may not own the transaction, so do not write shared metadata here.
        status, payload = 1, {"ok": False, "error": str(exc)}
    _emit(payload)
    return status


def main() -> int:
    parser = argparse.ArgumentParser(description="Valora standalone updater")
    parser.add_argument("--channel", choices=("main", "experimental"), default="main")
    sub = parser.add_subparsers(dest="command", required=True)
    sub.add_parser("check")
    apply_parser = sub.add_parser("apply")
    apply_parser.add_argument("--revision", required=True)
    args = parser.parse_args()
    global BRANCH
    BRANCH = args.channel

    if args.command == "check":
        return check()
    return apply(args.revision)


if __name__ == "__main__":
    raise SystemExit(main())
