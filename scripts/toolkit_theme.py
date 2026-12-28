"""Opt-in Qt 6 / GTK 3 styling with no desktop-wide settings changes."""

import argparse
import hashlib
import os
from pathlib import Path
import re
import shutil
import sys
import tempfile

MARKER = b"# Valora Qt6 palette "
COLOR = re.compile(r"#[a-fA-F0-9]{6}")


def gtk_available(theme):
    default = Path.home() / ".local/share"
    paths = [Path(os.getenv("XDG_DATA_HOME") or default)]
    paths.extend(Path(p) for p in (os.getenv("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":")
                 if p.startswith("/"))
    return any((base / "themes" / theme / "gtk-3.0/gtk.css").is_file() for base in paths)


def qt_available():
    tool = shutil.which("qt6ct")
    if tool is None:
        return False
    lib = Path(tool).resolve().parent.parent / "lib"
    paths = [lib / "qt6/plugins", lib / "qt-6/plugins", Path("/usr/lib64/qt6/plugins")]
    paths.extend(Path(p) for p in os.getenv("QT_PLUGIN_PATH", "").split(":") if p.startswith("/"))
    return any((base / "platformthemes/libqt6ct.so").is_file() for base in paths)


def run_application(command, dark):
    env = os.environ.copy()
    gtk = "adw-gtk3-dark" if dark else "adw-gtk3"
    available = False
    if qt_available():
        env["QT_QPA_PLATFORMTHEME"] = "qt6ct"
        available = True
    if gtk_available(gtk):
        env["GTK_THEME"] = gtk
        available = True
    if not available:
        print("Valora: qt6ct / adw-gtk-theme unavailable. Run valora deps --appearance. "
              "Starting with existing settings.", file=sys.stderr)
    os.execvpe(command[0], command, env)


def scheme(colors):
    """Use QPalette's ordered Qt 6 roles. Opaque RGB keeps text legible."""
    if len(colors) != 9 or not all(COLOR.fullmatch(value) for value in colors):
        raise ValueError("Expected nine RGB palette colors")
    window, base, raised, text, muted, accent, ink, link, visited = (
        "#ff" + value[1:].lower() for value in colors)

    def group(disabled=False):
        fg = muted if disabled else text
        roles = [fg, raised, raised, raised, base, raised, fg, text, fg, base, window, base,
                 muted if disabled else accent, window if disabled else ink, link, visited,
                 raised, base, raised, fg, muted]
        return ", ".join(roles)

    colors = ("[ColorScheme]\nactive_colors=" + group() + "\ndisabled_colors=" + group(True)
              + "\ninactive_colors=" + group() + "\n").encode("ascii")
    return MARKER + hashlib.sha256(colors).hexdigest().encode("ascii") + b"\n" + colors


def status(path):
    if path.is_symlink():
        return "modified"
    if not path.exists():
        return "absent"
    if not path.is_file() or path.stat().st_size > 8192:
        return "modified"
    header, _, data = path.read_bytes().partition(b"\n")
    expected = MARKER + hashlib.sha256(data).hexdigest().encode("ascii")
    return "managed" if header == expected else "modified"


def palette(action, colors):
    config = Path(os.getenv("XDG_CONFIG_HOME") or Path.home() / ".config")
    path = config / "qt6ct/colors/Valora.conf"
    state = status(path)
    if action == "status":
        return state
    if state == "modified":
        raise ValueError(f"{path} was edited or is not owned by Valora. Kept unchanged.")
    if action == "remove":
        if state == "managed":
            path.unlink()
        return "absent"
    payload = scheme(colors)
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as handle:
        temp = Path(handle.name)
        try:
            handle.write(payload)
            handle.flush()
            if state == "absent":
                os.link(temp, path)
            elif status(path) == "managed":
                temp.replace(path)
            else:
                raise ValueError("Palette changed while saving. Try again.")
        finally:
            temp.unlink(missing_ok=True)
    return "managed"


def main():
    parser = argparse.ArgumentParser(prog="valora themed", description=__doc__)
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument("--light", action="store_true", help="use adw-gtk3")
    modes.add_argument("--dark", action="store_true", help="use adw-gtk3-dark (default)")
    modes.add_argument("--palette", choices=("status", "write", "remove"), help="manage only the Valora qt6ct palette")
    parser.add_argument("command", nargs=argparse.REMAINDER, metavar="PROGRAM [ARGS...]")
    args = parser.parse_args()
    command = args.command[1:] if args.command[:1] == ["--"] else args.command
    try:
        if args.palette:
            print(palette(args.palette, command))
            return 0
        if not command:
            parser.error("Pass a program, for example valora themed --dark qt6ct")
        run_application(command, not args.light)
    except (OSError, ValueError) as error:
        print(f"Valora: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
