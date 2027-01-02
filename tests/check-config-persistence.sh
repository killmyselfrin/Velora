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
cat >"$work/modules/valora/services/ValoraScenes.qml" <<'QML'
pragma Singleton
import QtQuick
QtObject {
    readonly property var activePolicy: ({})
    function validWallpaperPath(path) { return false }
}
QML
echo 'singleton ValoraScenes 1.0 ValoraScenes.qml' >>"$work/modules/valora/services/qmldir"
touch "$XDG_RUNTIME_DIR/Лето %20 #1?.jpg"
cp scripts/{runtime-tools,toolkit_theme}.py "$work/scripts/"
export PATH="$work/bin:$PATH"
cat >"$work/bin/wl-copy" <<'COPY'
#!/usr/bin/env bash
[[ "$#" == 2 && $1 == --type && $2 == text/uri-list ]] || exit 1
cat >"$XDG_RUNTIME_DIR/copied"
COPY
chmod +x "$work/bin/wl-copy"
python3 - "$XDG_CONFIG_HOME/valora/native.json" <<'PY'
import json, sys
from pathlib import Path
doc = json.loads(Path("defaults/native.json").read_bytes())
doc["schemaVersion"] += 1
doc["future"] = {"x": 7}
doc["features"]["futureSwitch"] = False
doc["wallpaper"]["monitors"] = {"missing": "/tmp/old.jpg"}
# Model an older v19 profile before per-output compositions.
doc["wallpaper"].pop("lockCompositions", None)
doc.pop("audio", None)  # v19 profile before custom EQ
doc["wallpaper"]["lockStyle"] = "cinematic"
Path(sys.argv[1]).write_text(json.dumps(doc))
PY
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
            if (check.step === 1) {
                if (ValoraConfig.lockStyle !== "cinematic"
                        || Object.keys(ValoraConfig.lockOutputCompositions).length !== 0
                        || ValoraConfig.audioCustomProfile !== null) {
                    Qt.exit(1)
                    return
                }
                ValoraConfig.wallpaperPath = "/tmp/first.jpg"
                ValoraConfig.editGroup({ lockOutputCompositions: {
                    "DP-1": { style: "dashboard", dim: 0.45, positions: { clock: { x: 0.2, y: 0.15 } } },
                    "DP-2": { positions: { activity: { x: 0.8, y: 0.6 } } }
                } })
            }
            if (check.step === 2) {
                ValoraConfig.audioCustomProfile = {
                    gains: [4, 2, 0, -1, 0], balance: -0.3, compressor: true,
                    targetSerial: "discard", enabled: true
                }
                ValoraConfig.wallpaperPath = check.lastPath
                ValoraConfig.wallpaperMonitors = ({})
                // Removing one override must not reintroduce it from the
                // previous native document, nor discard the other display.
                ValoraConfig.editGroup({ lockOutputCompositions: {
                    "DP-1": ValoraConfig.lockCompositionForScreen("DP-1")
                } })
            }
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
saved = json.loads(Path(sys.argv[1]).read_text())
assert saved["wallpaper"]["path"] == "/tmp/Лето %20 #1?.jpg"
assert saved["wallpaper"]["monitors"] == {}
assert saved["wallpaper"]["lockStyle"] == "cinematic"
assert saved["audio"]["customProfile"] == {"gains": [4, 2, 0, -1, 0], "balance": -0.3, "compressor": True}
assert saved["wallpaper"]["lockCompositions"] == {
    "DP-1": {"style": "dashboard", "dim": 0.45, "positions": {"clock": {"x": 0.2, "y": 0.15}}}
}
assert saved["schemaVersion"] == json.loads(Path("defaults/native.json").read_bytes())["schemaVersion"] + 1
assert saved["future"] == {"x": 7} and saved["features"]["futureSwitch"] is False
print("Config watcher, file URI transfer, rapid wallpaper selection and failed checks passed")
PY

# Four consumers on a clean profile must share two preparations. Exercise
# both failure directions without relying on the host's POSIX permissions.
cat >"$work/bin/mkdir" <<'MKDIR'
#!/usr/bin/env bash
dir="${!#}"
case "$dir" in
  "$XDG_CONFIG_HOME/valora") side=config ;;
  "$XDG_STATE_HOME/"*valora) side=state ;;
  *) exec /usr/bin/mkdir "$@" ;;
esac
printf '%s\n' "$side" >>"$XDG_RUNTIME_DIR/preparations"
if [[ "$side" == "$FAIL_SIDE" ]]; then exit 1; fi
exec /usr/bin/mkdir "$@"
MKDIR
chmod +x "$work/bin/mkdir"
cat > "$work/shell.qml" <<'QML'
import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.valora.config

ShellRoot {
    id: check
    property int responses: 0
    property bool failed: false
    readonly property string fail: Quickshell.env("FAIL_SIDE")

    component Probe: ValoraUserFile {
        required property string side
        required property string name
        location: ValoraPaths.join(side === "state" ? ValoraPaths.stateDirectory : ValoraPaths.configDirectory, name)
        onUnavailable: {
            if (check.fail !== side || path !== "") check.failed = true
            check.responses++
        }
        onLoadFailed: error => {
            if (check.fail === side || error !== FileViewError.FileNotFound) check.failed = true
            check.responses++
        }
        onLoaded: check.failed = true
    }
    Probe { side: "state"; name: "one" }
    Probe { side: "config"; name: "two" }
    Probe { side: "state"; name: "three" }
    // A component instantiated after the process has finished must also
    // receive exactly one terminal event, including for unavailable folders.
    Timer {
        interval: 80
        running: check.responses === 3
        onTriggered: late.createObject(check)
    }
    Component {
        id: late
        Probe { side: check.fail === "state" ? "state" : "config"; name: "four" }
    }
    Timer {
        interval: 200
        running: check.responses >= 4
        onTriggered: {
            if (!check.failed && check.responses === 4) console.log("DIRECTORIES_OK")
            Qt.quit()
        }
    }
}
QML
for FAIL_SIDE in none state config; do
  export FAIL_SIDE XDG_CONFIG_HOME="$work/config-$FAIL_SIDE" XDG_STATE_HOME="$work/state-$FAIL_SIDE"
  : >"$XDG_RUNTIME_DIR/preparations"
  timeout 10 quickshell -p "$work/shell.qml" >"$work/log" 2>&1 || { cat "$work/log"; exit 1; }
  grep -q DIRECTORIES_OK "$work/log" || { cat "$work/log"; exit 1; }
  [[ $(sort "$XDG_RUNTIME_DIR/preparations") == $'config\nstate' ]] || { cat "$XDG_RUNTIME_DIR/preparations"; exit 1; }
  if [[ "$FAIL_SIDE" != config ]]; then
    [[ $(stat -c %a "$XDG_CONFIG_HOME/valora") == 700 ]]
  fi
done
echo "Shared profile preparation, late subscribers and independent failure paths passed"
