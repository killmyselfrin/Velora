"""Resolve Valora tools without capturing the screen, probing hardware or starting applications."""
import argparse
import json
import os
from pathlib import Path
import shutil

# command, Arch provider, where the command is used
TOOLS = (
    ("grim", "grim", "PNG capture"),
    ("wl-copy", "wl-clipboard", "copy PNG to the clipboard"),
    ("wl-paste", "wl-clipboard", "read the clipboard"),
    ("wf-recorder", "wf-recorder", "record an MP4"),
    ("pactl", "libpulse", "find the system audio monitor"),
    ("ffprobe", "ffmpeg", "verify the video and audio tracks"),
    ("ffmpeg", "ffmpeg", "video previews and conversion"),
    ("slurp", "slurp", "CLI selection, translation and OCR"),
    ("xdg-user-dir", "xdg-user-dirs", "resolve Pictures and Videos"),
    ("setpriv", "util-linux", "stop recording if the shell exits"),
)


DESKTOP = {
    "nmcli": "networkmanager", "hyprsunset": "hyprsunset",
    "ddcutil": "ddcutil", "brightnessctl": "brightnessctl",
    "nm-connection-editor": "nm-connection-editor", "blueman-manager": "blueman",
    "qt6ct": "qt6ct", "matugen": "matugen",
}


def share_paths():
    yield Path(os.getenv("XDG_DATA_HOME") or Path.home() / ".local/share")
    yield from (Path(p) for p in (os.getenv("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":")
                if p.startswith("/"))


def gtk_available(theme):
    return any((base / "themes" / theme / "gtk-3.0/gtk.css").is_file() for base in share_paths())


def qml_module(name):
    paths = ["/usr/lib/qt6/qml", "/usr/lib64/qt6/qml", "/usr/lib/qt/qml"]
    for key in ("QML_IMPORT_PATH", "QML2_IMPORT_PATH"):
        paths.extend(p for p in os.getenv(key, "").split(":") if p.startswith("/"))
    return any((Path(base) / name / "qmldir").is_file() for base in paths)


def desktop():
    missing = {tool: package for tool, package in DESKTOP.items() if not shutil.which(tool)}
    for theme in ("adw-gtk3", "adw-gtk3-dark"):
        if not gtk_available(theme):
            missing[theme] = "adw-gtk-theme"
    for module, package in (("Qt/labs/lottieqt", "qt6-lottie"), ("QtCanvas2D", "qt6-canvaspainter")):
        if not qml_module(module):
            missing[module] = package
    return missing


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--runtime", action="store_true", help="one read-only shell capability snapshot")
    group.add_argument("--json", action="store_true")
    group.add_argument("--packages", action="store_true")
    group.add_argument("--core", action="store_true")
    args = parser.parse_args()
    if args.packages:
        print(*dict.fromkeys(package for _, package, _ in TOOLS), sep="\n")
        return 0
    tools = [item for item in TOOLS if not args.core or item[0] != "slurp"]
    missing = {tool: package for tool, package, _ in tools if not shutil.which(tool)}
    if args.runtime:
        print(json.dumps({"capture": missing, "desktop": desktop()}))
        return 0
    if args.json:
        print(json.dumps(missing))
        return 0
    print("Capture commands")
    for tool, package, purpose in tools:
        print(f"  [{'!!' if tool in missing else 'ok'}] {tool:14} {package:16} {purpose}")
    if missing:
        print("Missing packages:", " ".join(dict.fromkeys(missing.values())))
        print("Arch / CachyOS: valora deps --capture")
        print("The graphical selector does not require slurp. System audio requires a sink monitor.")
    return int(bool(missing))


if __name__ == "__main__":
    raise SystemExit(main())
