"""Report capture capabilities without taking a screenshot or starting audio."""
import argparse
import json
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


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--json", action="store_true")
    group.add_argument("--packages", action="store_true")
    group.add_argument("--core", action="store_true")
    args = parser.parse_args()
    if args.packages:
        print(*dict.fromkeys(package for _, package, _ in TOOLS), sep="\n")
        return 0
    tools = [item for item in TOOLS if not args.core or item[0] != "slurp"]
    missing = {tool: package for tool, package, _ in tools if not shutil.which(tool)}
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
