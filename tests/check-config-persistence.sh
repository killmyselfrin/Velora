#!/usr/bin/env bash
# Integration check for Quickshell's real file watcher. Never launch Hyprland sync.
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
export XDG_CONFIG_HOME="$work/config" XDG_STATE_HOME="$work/state" XDG_CACHE_HOME="$work/cache"
export XDG_RUNTIME_DIR="$work/run" QT_QPA_PLATFORM=offscreen
mkdir -p "$work/modules/valora" "$work/scripts" "$XDG_CONFIG_HOME/valora"
mkdir -m 700 "$XDG_RUNTIME_DIR"
cp -r modules/valora/config "$work/modules/valora/"
mkdir -p "$work/modules/valora/services" "$work/bin"
cp modules/valora/services/{ValoraDropShelf,ValoraTools,ValoraWallpapers}.qml "$work/modules/valora/services/"
grep -E '^singleton (ValoraDropShelf|ValoraTools|ValoraWallpapers) ' modules/valora/services/qmldir >"$work/modules/valora/services/qmldir"
touch "$XDG_RUNTIME_DIR/Лето %20 #1?.jpg"
cp scripts/{runtime-tools,toolkit_theme}.py "$work/scripts/"
export PATH="$work/bin:$PATH"
cat >"$work/bin/wl-copy" <<'COPY'
#!/usr/bin/env bash
[[ "$#" == 2 && $1 == --type && $2 == text/uri-list ]] || exit 1
cat >"$XDG_RUNTIME_DIR/copied"
COPY
chmod +x "$work/bin/wl-copy"
cp defaults/native.json "$XDG_CONFIG_HOME/valora/native.json"
touch "$work/scripts/hyprland-sync.py"
cat > "$work/shell.qml" <<'QML'
import QtQuick
import Quickshell
import qs.modules.valora.config
import qs.modules.valora.services

ShellRoot {
    id: check
    readonly property string lastPath: "/tmp/Лето %20 #1?.jpg"
    readonly property string file: Quickshell.env("XDG_RUNTIME_DIR") + "/Лето %20 #1?.jpg"
    property int step: 0
    property int staleResponses: 0
    property int rejected: 0
    property string picked: ""

    Connections {
        target: ValoraWallpapers
        function onUnavailable(): void { ++check.rejected }
    }

    Timer {
        interval: 170
        running: ValoraConfig.ready && ValoraTools.ready
        repeat: true
        onTriggered: {
            ++check.step
            if (check.step === 1)
                ValoraConfig.wallpaperPath = "/tmp/first.jpg"
            if (check.step === 2)
                ValoraConfig.wallpaperPath = check.lastPath
            if (check.step === 3) {
                ValoraDropShelf.addItems([check.lastPath, ValoraPaths.fileUrl(check.lastPath), "/tmp/it's here.md"])
                ValoraDropShelf.copyPaths(ValoraDropShelf.items)
                // Force the first check to finish after two more selections.
                ValoraWallpapers.select(check.file + ".absent", () => ++check.staleResponses)
                ValoraWallpapers.select(check.file, () => ++check.staleResponses)
                ValoraWallpapers.select(ValoraPaths.fileUrl(check.file), path => check.picked = path)
            }
            if (check.step === 6)
                ValoraWallpapers.select(check.file + ".absent", () => ++check.staleResponses)
            if (check.step === 9) {
                const url = ValoraPaths.fileUrl(check.lastPath)
                if (ValoraDropShelf.items.length === 2 && ValoraConfig.wallpaperPath === check.lastPath
                        && check.picked === check.file && check.staleResponses === 0 && check.rejected === 1
                        && ValoraWallpapers.getRandomWallpaperPath("a", ["a", "b"]) === "b"
                        && ValoraWallpapers.getRandomWallpaperPath("a", ["a"]) === ""
                        && ValoraPaths.cleanPath(url) === check.lastPath
                        && url.endsWith("%20%2520%20%231%3F.jpg"))
                    console.log("PERSISTENCE_OK")
                Qt.quit()
            }
        }
    }
}
QML
timeout 15 quickshell -p "$work/shell.qml" >"$work/log" 2>&1 || { cat "$work/log"; exit 1; }
grep -q PERSISTENCE_OK "$work/log" || { cat "$work/log"; exit 1; }
python3 - "$XDG_CONFIG_HOME/valora/native.json" "$XDG_RUNTIME_DIR/copied" <<'PY'
import json
import sys
from pathlib import Path
from urllib.parse import unquote
urls = Path(sys.argv[2]).read_bytes().decode().split("\r\n")
assert [unquote(url) for url in urls] == ["file:///tmp/Лето %20 #1?.jpg", "file:///tmp/it's here.md", ""]
assert json.loads(Path(sys.argv[1]).read_text())["wallpaper"]["path"] == "/tmp/Лето %20 #1?.jpg"
print("Config watcher, file URI transfer, rapid wallpaper selection and failed checks passed")
PY
