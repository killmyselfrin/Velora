"""User-level optional Papirus folder overlays; no theme selection or recoloring."""

import ctypes
import errno
import fcntl
import json
import os
from contextlib import contextmanager
from pathlib import Path
import secrets
import shutil
import stat

COLORS = ("violet", "blue", "grey")
SIZES = (16, 22, 24, 32, 48, 64)
FOLDERS = ("folder", "folder-desktop", "folder-documents", "folder-download",
           "folder-music", "folder-pictures", "folder-videos")
MARKER = ".valora-papirus.json"
DIR_FLAGS = os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW | os.O_CLOEXEC


def name_for(color):
    if color not in COLORS:
        raise ValueError("Unknown Papirus overlay color")
    return "Valora-Papirus-" + color.capitalize()


def data_home():
    return Path(os.getenv("XDG_DATA_HOME") or Path.home() / ".local/share")


def directory(size):
    return f"{size}x{size}"


def icon_target(source, color, size, icon):
    filename = icon if size == 16 else "folder-" + color + icon[len("folder"):]
    return source / directory(size) / "places" / (filename + ".svg")


def source_for(color):
    # Resolve only known local theme icon names, not an arbitrary supplied
    # path. Never write to the source even when it is a user-installed theme.
    candidates = [data_home()]
    candidates += [Path(p) for p in (os.getenv("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":") if p]
    for base in candidates:
        if not base.is_absolute() or ".." in base.parts:
            continue
        source = base / "icons/Papirus"
        try:
            canonical = source.resolve(strict=True)
            if not (source / "index.theme").is_file():
                continue
        except (OSError, RuntimeError):
            continue
        sizes = []
        for size in SIZES:
            try:
                paths = [icon_target(source, color, size, icon).resolve(strict=True) for icon in FOLDERS]
                if all(path.is_relative_to(canonical) and path.is_file() for path in paths):
                    sizes.append(size)
            except (OSError, RuntimeError):
                pass
        if 48 in sizes:
            return source, sizes
    return None


@contextmanager
def open_dir(path, parent, *, create=False, own=True):
    try:
        fd = os.open(path, DIR_FLAGS, dir_fd=parent)
    except FileNotFoundError:
        if not create:
            raise
        if os.fstat(parent).st_uid != os.geteuid():
            raise ValueError("Refusing to create an icon directory outside a user-owned location")
        try:
            os.mkdir(path, 0o700, dir_fd=parent)
        except FileExistsError:
            pass
        fd = os.open(path, DIR_FLAGS, dir_fd=parent)
    try:
        if own and os.fstat(fd).st_uid != os.geteuid():
            raise ValueError("Icon directory is not owned by the current user")
        yield fd
    finally:
        os.close(fd)


@contextmanager
def user_icons(create=False):
    # Open every path component without following symlinks. Parent descriptors
    # keep subsequent operations in the opened tree even during a rename.
    data = data_home()
    if not data.is_absolute() or ".." in data.parts or len(data.parts) < 2:
        raise ValueError("XDG_DATA_HOME must be an absolute user directory")
    fd = os.open("/", DIR_FLAGS)
    try:
        for component in data.parts[1:]:
            with open_dir(component, fd, create=create, own=False) as child:
                os.close(fd)
                fd = os.dup(child)
        if os.fstat(fd).st_uid != os.geteuid():
            raise ValueError("XDG_DATA_HOME is not owned by the current user")
        with open_dir("icons", fd, create=create) as icons:
            yield icons
    finally:
        os.close(fd)


def index_bytes(color, sizes):
    dirs = ",".join(directory(size) + "/places" for size in sizes)
    text = ("[Icon Theme]\n"
            f"Name=Valora Papirus ({color.capitalize()})\n"
            "Comment=Optional Valora folder color overlay\n"
            "Inherits=Papirus\n"
            f"Directories={dirs}\n"
            "Example=folder\n")
    for size in sizes:
        text += f"\n[{directory(size)}/places]\nSize={size}\nType=Fixed\nContext=Places\n"
    return text.encode("ascii")


def manifest_bytes(color, source, sizes):
    return (json.dumps({"format": "ValoraPapirusOverlay", "version": 1,
                        "color": color, "source": str(source), "sizes": sizes},
                       sort_keys=True, ensure_ascii=True) + "\n").encode("ascii")


def read_file(fd, filename):
    # Never open a symlink, pipe, device or arbitrary oversized marker.
    with os.fdopen(os.open(filename, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK, dir_fd=fd), "rb") as handle:
        info = os.fstat(handle.fileno())
        if not stat.S_ISREG(info.st_mode) or info.st_uid != os.geteuid() or info.st_size > 8192:
            raise ValueError("Unrecognized overlay file")
        return handle.read(8193)


def owned_tree(fd, color):
    raw = read_file(fd, MARKER)
    marker = json.loads(raw)
    if not isinstance(marker, dict) or set(marker) != {"format", "version", "color", "source", "sizes"}:
        raise ValueError("Unrecognized overlay marker")
    source = Path(marker["source"])
    sizes = marker["sizes"]
    if (not source.is_absolute() or ".." in source.parts or source.parts[-2:] != ("icons", "Papirus")
            or not isinstance(sizes, list) or not all(type(size) is int for size in sizes)
            or sizes != sorted(set(sizes)) or not set(sizes) <= set(SIZES) or 48 not in sizes
            or raw != manifest_bytes(color, source, sizes)):
        raise ValueError("Unrecognized overlay marker")
    if set(os.listdir(fd)) != {MARKER, "index.theme", *(directory(size) for size in sizes)}:
        raise ValueError("Overlay contents changed")
    if read_file(fd, "index.theme") != index_bytes(color, sizes):
        raise ValueError("Overlay index changed")
    for size in sizes:
        with open_dir(directory(size), fd) as size_fd:
            if os.listdir(size_fd) != ["places"]:
                raise ValueError("Overlay directory changed")
            with open_dir("places", size_fd) as places:
                if set(os.listdir(places)) != {icon + ".svg" for icon in FOLDERS}:
                    raise ValueError("Overlay icons changed")
                for icon in FOLDERS:
                    # readlink checks the link itself, even if Papirus has been
                    # uninstalled. It cannot reach the linked source file.
                    if os.readlink(icon + ".svg", dir_fd=places) != str(icon_target(source, color, size, icon)):
                        raise ValueError("Overlay link changed")
    return source, sizes


def status_at(parent, color):
    try:
        os.stat(name_for(color), dir_fd=parent, follow_symlinks=False)
    except FileNotFoundError:
        return "absent"
    try:
        with open_dir(name_for(color), parent) as fd:
            owned_tree(fd, color)
        return "managed"
    except (OSError, ValueError, TypeError, UnicodeError, RecursionError):
        return "modified"


def snapshot():
    statuses = {color: "absent" for color in COLORS}
    try:
        with user_icons() as parent:
            statuses = {color: status_at(parent, color) for color in COLORS}
    except FileNotFoundError:
        pass
    except (OSError, ValueError):
        statuses = dict.fromkeys(COLORS, "unavailable")
    return {"themes": [{"color": color, "name": name_for(color), "state": statuses[color],
                        "available": source_for(color) is not None} for color in COLORS]}


def rename_new(parent, old, new):
    # Linux renameat2 with RENAME_NOREPLACE: never replace so much as an
    # empty existing directory. Valora targets Linux; fail closed elsewhere.
    libc = ctypes.CDLL(None, use_errno=True)
    try:
        rename = libc.renameat2
    except AttributeError as error:
        raise ValueError("Atomic exclusive rename is unavailable") from error
    rename.argtypes = [ctypes.c_int, ctypes.c_char_p, ctypes.c_int, ctypes.c_char_p, ctypes.c_uint]
    rename.restype = ctypes.c_int
    if rename(parent, os.fsencode(old), parent, os.fsencode(new), 1) != 0:
        code = ctypes.get_errno()
        raise OSError(code, os.strerror(code), new)


def write_file(fd, filename, data):
    with os.fdopen(os.open(filename, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o600, dir_fd=fd), "wb") as handle:
        handle.write(data)
        handle.flush()
        os.fsync(handle.fileno())


def export_at(parent, color):
    name = name_for(color)
    if status_at(parent, color) != "absent":
        raise ValueError(f"{name} already exists; kept unchanged")
    spec = source_for(color)
    if spec is None:
        raise ValueError("Matching Papirus folder icons are not installed")
    source, sizes = spec
    stage = ".valora-papirus-stage-" + secrets.token_hex(12)
    os.mkdir(stage, 0o700, dir_fd=parent)
    published = False
    try:
        with open_dir(stage, parent) as fd:
            write_file(fd, MARKER, manifest_bytes(color, source, sizes))
            write_file(fd, "index.theme", index_bytes(color, sizes))
            for size in sizes:
                with open_dir(directory(size), fd, create=True) as size_fd:
                    with open_dir("places", size_fd, create=True) as places:
                        for icon in FOLDERS:
                            os.symlink(str(icon_target(source, color, size, icon)), icon + ".svg", dir_fd=places)
            owned_tree(fd, color)
        rename_new(parent, stage, name)
        published = True
    finally:
        # Only a private, newly created staging directory (never an existing
        # user's theme). Python's fd-based rmtree avoids symlink attacks.
        if not published and shutil.rmtree.avoids_symlink_attacks:
            shutil.rmtree(stage, dir_fd=parent, ignore_errors=True)


def remove_at(parent, color):
    name = name_for(color)
    if status_at(parent, color) != "managed":
        raise ValueError(f"{name} is absent or modified; kept unchanged")
    stage = ".valora-papirus-remove-" + secrets.token_hex(12)
    rename_new(parent, name, stage)
    try:
        with open_dir(stage, parent) as fd:
            source, sizes = owned_tree(fd, color)
            # Unlink only known links, never follow them and never recursively
            # remove unexpected user data. The quarantined name is random.
            for size in sizes:
                with open_dir(directory(size), fd) as size_fd:
                    with open_dir("places", size_fd) as places:
                        for icon in FOLDERS:
                            link = icon + ".svg"
                            if os.readlink(link, dir_fd=places) != str(icon_target(source, color, size, icon)):
                                raise ValueError("Overlay link changed during removal")
                            os.unlink(link, dir_fd=places)
                    os.rmdir("places", dir_fd=size_fd)
                os.rmdir(directory(size), dir_fd=fd)
            for file in ("index.theme", MARKER):
                expected = index_bytes(color, sizes) if file == "index.theme" else manifest_bytes(color, source, sizes)
                if read_file(fd, file) != expected:
                    raise ValueError("Overlay file changed during removal")
                os.unlink(file, dir_fd=fd)
        os.rmdir(stage, dir_fd=parent)
    except (OSError, ValueError, TypeError, UnicodeError, RecursionError):
        # Preserve unexpected content, and don't overwrite a concurrently
        # created destination if the previous name was already reused.
        try:
            rename_new(parent, stage, name)
        except OSError as error:
            if error.errno == errno.EEXIST:
                raise ValueError(f"Overlay changed; remaining files kept in {stage}") from error
            raise
        raise


def operate(action, color=None):
    if action == "status" and color is None:
        return snapshot()
    if action not in ("export", "remove") or color not in COLORS:
        raise ValueError("Use status, export COLOR or remove COLOR (violet, blue, grey)")
    if os.geteuid() == 0:
        raise ValueError("Run as a regular user, without sudo")
    # Avoid creating any directory on a missing-source export attempt.
    if action == "export" and source_for(color) is None:
        raise ValueError("Matching Papirus folder icons are not installed")
    with user_icons(create=action == "export") as parent:
        fcntl.flock(parent, fcntl.LOCK_EX)
        if action == "export":
            export_at(parent, color)
        else:
            remove_at(parent, color)
    return snapshot()
