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


# Keep one command → package map for the CLI and the QML availability snapshot.
REQUIRED = {
    "qs": "quickshell", "hyprctl": "hyprland", "python3": "python",
    "nmcli": "networkmanager", "wpctl": "wireplumber", "pw-mon": "pipewire",
    "matugen": "matugen", "systemd-run": "systemd", "pkexec": "polkit",
    "notify-send": "libnotify", "xdg-open": "xdg-utils", "git": "git",
    "rg": "ripgrep", "jq": "jq", "ps": "procps-ng", "fc-list": "fontconfig",
}

FEATURES = {
    "qalc": "libqalculate", "cliphist": "cliphist", "hyprsunset": "hyprsunset",
    "ddcutil": "ddcutil", "brightnessctl": "brightnessctl",
    "bluetoothctl": "bluez-utils", "blueman-manager": "blueman",
    "nm-connection-editor": "nm-connection-editor", "cava": "cava",
    "tesseract": "tesseract", "trans": "translate-shell",
    "ydotool": "ydotool", "ydotoold": "ydotool", "easyeffects": "easyeffects",
    "fprintd-list": "fprintd", "lspci": "pciutils", "checkupdates": "pacman-contrib",
}

INTEGRATIONS = {
    "appearance": {"qt6ct": "qt6ct", "adw-gtk3": "adw-gtk-theme", "adw-gtk3-dark": "adw-gtk-theme", "kvantumpreview": "kvantum", "Papirus": "papirus-icon-theme"},
    "effects": {"Qt/labs/lottieqt": "qt6-lottie", "QtCanvas2D": "qt6-canvaspainter", "QtQuick/Timeline": "qt6-quicktimeline"},
    "development": {"qsb": "qt6-shadertools", "qqem": "qt6-quickeffectmaker"},
}


def qml_module(name):
    paths = ["/usr/lib/qt6/qml", "/usr/lib64/qt6/qml", "/usr/lib/qt/qml"]
    for key in ("QML_IMPORT_PATH", "QML2_IMPORT_PATH"):
        paths.extend(p for p in os.getenv(key, "").split(":") if p.startswith("/"))
    return any((Path(base) / name / "qmldir").is_file() for base in paths)


def optional_missing():
    from toolkit_theme import gtk_available, qt_available, kvantum_available, papirus_samples

    missing = {}
    checks = {"qt6ct": qt_available, "kvantumpreview": kvantum_available, "Papirus": papirus_samples}
    for tool, package in INTEGRATIONS["appearance"].items():
        if not (checks[tool]() if tool in checks else gtk_available(tool)):
            missing[tool] = package
    for module, package in INTEGRATIONS["effects"].items():
        if not qml_module(module):
            missing[module] = package
    return missing


def desktop():
    commands = REQUIRED | FEATURES
    missing = {tool: package for tool, package in commands.items() if not shutil.which(tool)}
    # Particles ships with the required declarative runtime, rather than a
    # separate optional package. Check it nonetheless for non-Arch systems.
    if not qml_module("QtQuick/Particles"):
        missing["QtQuick/Particles"] = "qt6-declarative"
    return missing | optional_missing()


def integrations():
    missing = optional_missing()
    print("Optional appearance and development tools")
    for profile, items in INTEGRATIONS.items():
        for tool, package in items.items():
            if profile == "development":
                found = (shutil.which(tool) or shutil.which(tool + "6")
                         or shutil.which(f"/usr/lib/qt6/bin/{tool}"))
            else:
                found = tool not in missing
            print(f"  [{'ok' if found else '--'}] {tool:20} {package:24} valora deps --{profile}")


def doctor():
    failures = False
    for title, commands, required in (
        ("Runtime commands", REQUIRED, True),
        ("Native feature backends", FEATURES | {"fish": "fish"}, False),
    ):
        print(title)
        for command, package in commands.items():
            path = shutil.which(command)
            if path:
                print(f"  [ok] {command:20} {path}")
            elif required:
                print(f"  [!!] {command:20} missing ({package})")
                failures = True
            else:
                print(f"  [--] {command:20} optional ({package})")
    integrations()
    return failures


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--doctor", choices=["minimal", "full"])
    group.add_argument("--runtime", action="store_true", help="one read-only shell capability snapshot")
    group.add_argument("--integrations", action="store_true")
    group.add_argument("--json", action="store_true")
    group.add_argument("--packages", action="store_true")
    group.add_argument("--core", action="store_true")
    args = parser.parse_args()
    if args.integrations:
        integrations()
        return 0
    if args.packages:
        print(*dict.fromkeys(package for _, package, _ in TOOLS), sep="\n")
        return 0
    failed = doctor() if args.doctor else False
    core = args.core or args.doctor == "minimal"
    tools = [item for item in TOOLS if not core or item[0] != "slurp"]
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
    return int(failed or bool(missing))


if __name__ == "__main__":
    raise SystemExit(main())
