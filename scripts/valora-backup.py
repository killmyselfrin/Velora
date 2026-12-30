#!/usr/bin/env python3
"""Portable backup/restore for Valora-owned settings.

The archive intentionally contains Valora configuration/state only. Generated
Hyprland files and caches are excluded because they can be recreated from the
native configuration after restore.
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import os
import pathlib
import shutil
import socket
import tempfile
import urllib.parse
import uuid
import zipfile

FORMAT_NAME = "valora-backup"
FORMAT_VERSION = 1


class ChangedBackup(ValueError):
    """The user confirmed a different file than the one about to be opened."""


def home_dir() -> pathlib.Path:
    return pathlib.Path.home()


def xdg_path(variable: str, fallback: pathlib.Path) -> pathlib.Path:
    value = os.environ.get(variable, "").strip()
    return pathlib.Path(value).expanduser() if value else fallback


def config_dir() -> pathlib.Path:
    return xdg_path("XDG_CONFIG_HOME", home_dir() / ".config") / "valora"


def state_dir() -> pathlib.Path:
    return xdg_path("XDG_STATE_HOME", home_dir() / ".local" / "state") / "valora"


def data_dir() -> pathlib.Path:
    return xdg_path("XDG_DATA_HOME", home_dir() / ".local" / "share") / "valora"


def normalize_local_path(value: object) -> pathlib.Path | None:
    if not isinstance(value, str):
        return None
    raw = str(value).strip()
    if not raw:
        return None
    if raw.startswith("file://"):
        parsed = urllib.parse.urlparse(raw)
        raw = urllib.parse.unquote(parsed.path)
    path = pathlib.Path(raw).expanduser()
    if not path.is_absolute():
        return None
    try:
        return path.resolve(strict=False)
    except OSError:
        return path


def read_json(path: pathlib.Path) -> dict:
    try:
        value = json.loads(path.read_text(encoding="utf-8"))
        return value if isinstance(value, dict) else {}
    except (OSError, json.JSONDecodeError):
        return {}


def write_json(path: pathlib.Path, value: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def nested_get(document: dict, keys: tuple[str, ...]) -> object:
    current: object = document
    for key in keys:
        if not isinstance(current, dict):
            return None
        current = current.get(key)
    return current


def nested_set(document: dict, keys: tuple[str, ...], value: object) -> None:
    current = document
    for key in keys[:-1]:
        child = current.get(key)
        if not isinstance(child, dict):
            child = {}
            current[key] = child
        current = child
    current[keys[-1]] = value


def safe_archive_name(path: pathlib.Path) -> str:
    suffix = path.suffix.lower()
    if len(suffix) > 12 or not suffix.replace(".", "").isalnum():
        suffix = ""
    return suffix


def iter_owned_files(root: pathlib.Path):
    if not root.is_dir():
        return
    for path in sorted(root.rglob("*")):
        if path.is_file() and not path.is_symlink():
            yield path


def asset_specs(native: dict):
    yield "wallpaper", ("wallpaper", "path")
    yield "lock-wallpaper", ("wallpaper", "lockPath")  # Earlier profiles
    yield "profile-avatar", ("profile", "avatarPath")
    monitors = nested_get(native, ("wallpaper", "monitors"))
    if isinstance(monitors, dict):
        for name in monitors:
            yield "monitor-wallpaper", ("wallpaper", "monitors", name)


def ensure_output_suffix(path: pathlib.Path) -> pathlib.Path:
    if path.name.endswith(".valora-backup"):
        return path
    return path.with_name(path.name + ".valora-backup")


def validate_native_document(document: dict, *, context: str) -> None:
    if not isinstance(document, dict) or not document:
        raise ValueError(f"{context} does not contain a valid native.json")
    schema = document.get("schemaVersion")
    if type(schema) is not int or schema <= 0:
        raise ValueError(f"{context} native.json does not contain a valid schemaVersion")


def create_archive(output: pathlib.Path) -> pathlib.Path:
    output = ensure_output_suffix(output.expanduser())
    output.parent.mkdir(parents=True, exist_ok=True)

    cfg = config_dir()
    state = state_dir()
    native_path = cfg / "native.json"
    native = read_json(native_path)
    validate_native_document(native, context="Current Valora configuration")

    timestamp = dt.datetime.now(dt.timezone.utc).replace(microsecond=0).isoformat()
    backup_id = dt.datetime.now().strftime("%Y%m%d-%H%M%S") + "-" + uuid.uuid4().hex[:8]
    manifest: dict = {
        "format": FORMAT_NAME,
        "version": FORMAT_VERSION,
        "backupId": backup_id,
        "createdAt": timestamp,
        "host": socket.gethostname(),
        "schemaVersion": native.get("schemaVersion"),
        "assets": [],
    }

    seen_assets: dict[pathlib.Path, str] = {}
    roots = {"config": cfg, "state": state}
    # Backups may contain notification history and private keybinds. Use an
    # exclusive, private file in the destination directory for atomic rename.
    fd, filename = tempfile.mkstemp(dir=output.parent, suffix=".valora-backup")
    temporary = pathlib.Path(filename)
    try:
        with os.fdopen(fd, "wb") as stream, zipfile.ZipFile(
            stream, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6
        ) as archive:
            archive.writestr("config/native.json", json.dumps(native, ensure_ascii=False))
            for prefix, root in roots.items():
                for path in iter_owned_files(root):
                    relative = path.relative_to(root)
                    if path.suffix == ".valora-backup" or (prefix == "state" and relative.parts[0] == "restore-points"):
                        continue
                    if path != native_path:
                        archive.write(path, prefix + "/" + relative.as_posix())

            for kind, keys in asset_specs(native):
                original = normalize_local_path(nested_get(native, keys))
                if original is None or not original.is_file() or original.suffix == ".valora-backup":
                    continue
                archive_path = seen_assets.get(original)
                if archive_path is None:
                    archive_path = f"assets/{len(seen_assets) + 1:02d}-{kind}{safe_archive_name(original)}"
                    archive.write(original, archive_path)
                    seen_assets[original] = archive_path

                manifest["assets"].append({
                    "kind": kind,
                    "configPath": list(keys),
                    "originalPath": str(original),
                    "archivePath": archive_path,
                })

            archive.writestr(
                "manifest.json",
                json.dumps(manifest, indent=2, ensure_ascii=False) + "\n",
            )

        os.replace(temporary, output)
    finally:
        temporary.unlink(missing_ok=True)

    return output


def archive_json(archive: zipfile.ZipFile, name: str) -> dict:
    try:
        if archive.getinfo(name).file_size > 16 * 1024 * 1024:
            raise ValueError(f"{name} exceeds the profile size limit")
        return json.loads(archive.read(name).decode("utf-8"))
    except (KeyError, UnicodeDecodeError, json.JSONDecodeError) as error:
        raise ValueError(f"Backup does not contain a valid {name}") from error


def validate_archive(archive: zipfile.ZipFile) -> tuple[dict, dict]:
    names = set()
    for member in archive.infolist():
        name = member.filename
        path = pathlib.PurePosixPath(name)
        if (path.is_absolute() or ".." in path.parts or not path.parts
                or path.as_posix() != name.removesuffix("/") or path in names
                or path.parts[:2] == ("state", "restore-points")):
            raise ValueError(f"Invalid or duplicate backup entry: {name}")
        names.add(path)

    manifest = archive_json(archive, "manifest.json")
    if not isinstance(manifest, dict) or manifest.get("format") != FORMAT_NAME:
        raise ValueError("This file is not a Valora backup")

    version = int(manifest.get("version", 0))
    if version <= 0:
        raise ValueError("Backup format version is invalid")
    if version > FORMAT_VERSION:
        raise ValueError("Backup was created by a newer Valora backup format")

    native = archive_json(archive, "config/native.json")
    validate_native_document(native, context="Backup")

    assets = manifest.get("assets", [])
    if not isinstance(assets, list):
        raise ValueError("Backup manifest assets field is invalid")
    allowed = {keys: kind for kind, keys in asset_specs(native)}
    for asset in assets:
        if not isinstance(asset, dict):
            raise ValueError("Backup manifest contains an invalid asset entry")
        keys = asset.get("configPath")
        if (not isinstance(keys, list) or not all(isinstance(key, str) for key in keys)
                or not asset.get("kind") or allowed.pop(tuple(keys), None) != asset["kind"]):
            raise ValueError("Unexpected or duplicate asset binding")
        archive_path = str(asset.get("archivePath") or "")
        path = pathlib.PurePosixPath(archive_path)
        if (path not in names or path.parent != pathlib.PurePosixPath("assets")
                or path.as_posix() != archive_path or archive.getinfo(archive_path).is_dir()):
            raise ValueError("Backup asset is missing or invalid")

    return manifest, native


def file_revision(archive: zipfile.ZipFile) -> str:
    """Identify the opened local file, not a path that may since have changed."""
    info = os.fstat(archive.fp.fileno())
    return f"{info.st_dev}-{info.st_ino}-{info.st_size}-{info.st_mtime_ns}"


def extract(archive: zipfile.ZipFile, member, destination: pathlib.Path) -> None:
    destination.parent.mkdir(parents=True, exist_ok=True)
    with archive.open(member, "r") as src, destination.open("xb") as dst:
        os.fchmod(dst.fileno(), 0o600)
        shutil.copyfileobj(src, dst)


def restore_assets(archive, manifest: dict, native: dict, target: pathlib.Path) -> None:
    for asset in manifest.get("assets", []):
        path = asset["archivePath"]
        destination = target / pathlib.PurePosixPath(path).name
        if not destination.exists():
            extract(archive, path, destination)
        nested_set(native, tuple(asset["configPath"]), str(destination))
        if asset["kind"] == "wallpaper":
            nested_set(native, ("wallpaper", "directory"), str(target))


def commit_restore(cfg: pathlib.Path, restored: pathlib.Path, state: pathlib.Path, staged: pathlib.Path) -> None:
    # Each staging area is on the filesystem of its destination. Replace
    # native.json last (as part of the config directory), after all state
    # files succeeded. On failure roll back only the state files we changed.
    old_cfg = restored.parent / "original"
    changed = []
    try:
        for path in iter_owned_files(staged):
            relative = path.relative_to(staged)
            destination = state / relative
            if destination.resolve() != destination:
                raise ValueError(f"Cannot restore state through a symbolic link: {relative}")
            destination.parent.mkdir(parents=True, exist_ok=True)
            saved = None
            if destination.exists():
                if not destination.is_file():
                    raise ValueError(f"Existing state entry is not a file: {relative}")
                saved = staged.parent / "previous" / relative
                saved.parent.mkdir(parents=True, exist_ok=True)
                os.replace(destination, saved)
            changed.append((destination, saved))
            os.replace(path, destination)
        if cfg.exists():
            os.replace(cfg, old_cfg)
        os.replace(restored, cfg)
    except Exception:
        if old_cfg.exists() and not cfg.exists():
            os.replace(old_cfg, cfg)
        for destination, saved in reversed(changed):
            if saved is not None:
                os.replace(saved, destination)
            else:
                destination.unlink(missing_ok=True)
        raise


def restore_archive(source: pathlib.Path, revision: str = "") -> tuple[pathlib.Path, pathlib.Path | None]:
    cfg = config_dir()
    state = state_dir().resolve()
    restore_point = None
    with zipfile.ZipFile(source.expanduser(), "r") as archive:
        if revision and file_revision(archive) != revision:
            raise ChangedBackup("The selected backup changed. Please select it again.")
        manifest, native = validate_archive(archive)
        if cfg.is_symlink() or (cfg.exists() and not cfg.is_dir()):
            raise ValueError("Restore requires a regular Valora profile directory")
        cfg.parent.mkdir(parents=True, exist_ok=True)
        state.mkdir(mode=0o700, parents=True, exist_ok=True)
        with (tempfile.TemporaryDirectory(prefix=".valora-restore-", dir=cfg.parent) as temp_cfg,
              tempfile.TemporaryDirectory(prefix=".valora-state-", dir=state.parent) as temp_state):
            restored = pathlib.Path(temp_cfg) / "config"
            staged = pathlib.Path(temp_state) / "state"
            restored.mkdir(mode=0o700)
            for member in archive.infolist():
                name = pathlib.PurePosixPath(member.filename)
                prefix = name.parts[0]
                if (member.is_dir() or member.filename == "config/native.json"
                        or prefix not in ("config", "state") or name.suffix == ".valora-backup"):
                    continue
                target = restored if prefix == "config" else staged
                extract(archive, member, target.joinpath(*name.parts[1:]))

            # A user can keep archives in the profile itself. Keep those local
            # copies without nesting them inside every subsequent export.
            for local in iter_owned_files(cfg):
                if local.suffix == ".valora-backup":
                    other = restored / local.relative_to(cfg)
                    other.parent.mkdir(parents=True, exist_ok=True)
                    os.link(local, other)

            if cfg.exists() and any(cfg.iterdir()):
                points = state / "restore-points"
                if points.is_symlink():
                    raise ValueError("The restore points directory cannot be a symbolic link")
                points.mkdir(mode=0o700, parents=True, exist_ok=True)
                stamp = dt.datetime.now().strftime("%Y%m%d-%H%M%S")
                restore_point = create_archive(points / f"before-restore-{stamp}-{uuid.uuid4().hex[:8]}")

            asset_target = None
            try:
                if manifest.get("assets"):
                    base = data_dir() / "restored-assets"
                    base.mkdir(mode=0o700, parents=True, exist_ok=True)
                    # No path in the archive selects the output directory.
                    asset_target = pathlib.Path(tempfile.mkdtemp(prefix="profile-", dir=base))
                    restore_assets(archive, manifest, native, asset_target)
                write_json(restored / "native.json", native)
                commit_restore(cfg, restored, state, staged)
            except Exception:
                if asset_target is not None:
                    shutil.rmtree(asset_target, ignore_errors=True)
                raise
    return cfg, restore_point


def inspect_archive(source: pathlib.Path, summary: bool = False) -> dict:
    with zipfile.ZipFile(source.expanduser(), "r") as archive:
        manifest, native = validate_archive(archive)
        if summary:
            return {
                "ok": True, "revision": file_revision(archive), "schemaVersion": native["schemaVersion"],
                "createdAt": str(manifest.get("createdAt", ""))[:50],
                "files": len({asset["archivePath"] for asset in manifest.get("assets", [])}),
            }
        return manifest


def main() -> int:
    parser = argparse.ArgumentParser(description="Export and restore Valora settings")
    subparsers = parser.add_subparsers(dest="command", required=True)

    export_parser = subparsers.add_parser("export", help="Create a portable backup")
    export_parser.add_argument("--output", required=True, type=pathlib.Path)

    restore_parser = subparsers.add_parser("restore", help="Restore a portable backup")
    restore_parser.add_argument("--input", required=True, type=pathlib.Path)

    restore_parser.add_argument("--revision", default="", help="Only restore the previously inspected local file")

    inspect_parser = subparsers.add_parser("inspect", help="Print backup metadata")
    inspect_parser.add_argument("--input", required=True, type=pathlib.Path)

    inspect_parser.add_argument("--summary", action="store_true")
    args = parser.parse_args()

    if args.command == "export":
        output = create_archive(args.output)
        print(json.dumps({"ok": True, "operation": "export", "path": str(output)}, ensure_ascii=False))
        return 0

    if args.command == "restore":
        cfg, restore_point = restore_archive(args.input, args.revision)
        print(json.dumps({
            "ok": True,
            "operation": "restore",
            "config": str(cfg),
            "restorePoint": str(restore_point) if restore_point else "",
        }, ensure_ascii=False))
        return 0

    manifest = inspect_archive(args.input, args.summary)
    print(json.dumps(manifest, indent=2, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as error:  # Keep CLI/QML integration predictable.
        code = "changed" if isinstance(error, ChangedBackup) else "failed"
        print(json.dumps({"ok": False, "code": code, "error": str(error)}, ensure_ascii=False))
        raise SystemExit(1)
