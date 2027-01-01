"""Exercise the actual lock chrome, privacy switch and synchronous input slot in Qt Quick."""

import os
from pathlib import Path
import runpy
import shutil
import subprocess
import tempfile

fixture = runpy.run_path(str(Path(__file__).with_name("test-control-radios.py")))
source = fixture["SOURCE"]
singleton = fixture["singleton"]

CHECK = """
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.modules.valora.config
import qs.modules.valora.services

Window {
    id: win
    visible: true
    width: 1280
    height: 720

    ValoraLockStage {
        id: stage
        anchors.centerIn: parent
        now: new Date(2027, 0, 1, 15, 5)
        controls: [
            TextInput {
                id: field
                Layout.fillWidth: true
                Layout.preferredHeight: 52
                focus: true
                text: "initial"
            },
            Item { Layout.preferredHeight: 32 }
        ]
    }
    Loader {
        id: studioLoader
        active: false
        width: 680
        height: item?.implicitHeight ?? 0
        sourceComponent: ValoraLockStudio {
            outputName: "DP-2"
        }
    }

    function check(ok, label) {
        if (!ok) {
            console.error(label)
            Qt.exit(1)
            throw Error(label)
        }
    }
    function tree(item) {
        const values = [item]
        for (const child of item.children) values.push(...win.tree(child))
        return values
    }
    function texts() {
        return tree(stage).filter(item => item.visible && item instanceof Text).map(item => item.text)
    }
    function verifyInput() {
        const pos = field.mapToItem(win.contentItem, 0, 0)
        check(field.visible && field.activeFocus && field.text === "initial", "lost input focus")
        check(pos.x >= 0 && pos.y >= 0 && pos.x + field.width <= width
              && pos.y + field.height <= height && field.width > 200, "input outside viewport")
        check(Math.abs(pos.x + field.width / 2 - width / 2) < 1, "input moved during entry")
    }
    onActiveChanged: if (active) field.forceActiveFocus()

    Timer {
        interval: 65
        running: true
        repeat: true
        property int step: 0
        property int checks: 0
        onTriggered: {
            if (++checks > 80) win.check(false, "stage timeout " + step)
            if (step <= 6) win.verifyInput()
            const avatar = win.tree(stage).find(item => item instanceof ValoraProfileAvatar)
            if (step <= 6) win.check(!!avatar, "avatar missing")
            const config = ValoraConfig
            const readers = ValoraSystemInfo.lockReaders
            switch (step) {
            case 0:
                if (!stage.sidesReady) return
                win.check(!stage.compact && readers === 1 && stage.displayName === config.profileDisplayName,
                          "dashboard missing")
                win.check(win.texts().includes("Player title") && win.texts().includes("Mail"), "live data missing")
                stage.preview = true
                break
            case 1:
                win.check(!win.texts().includes("Player title") && !win.texts().includes("Mail"),
                          "private metadata in preview")
                win.check(avatar.source.toString().length > 0, "configured photo missing")
                config.lockPrivate = true
                break
            case 2:
                win.check(stage.privateMode && stage.compact && !readers && !stage.displayName
                          && !avatar.source.toString() && !avatar.identity && !win.texts().includes(config.profileDisplayName),
                          "private profile still loaded")
                config.lockPrivate = false
                config.lockStyle = "minimal"
                break
            case 3:
                win.check(!readers && stage.minimal && !avatar.visible && !stage.displayName, "minimal mode")
                config.lockStyle = "cinematic"
                config.barClock24Hour = false
                win.width = 352
                win.height = 540
                break
            case 4:
                win.check(stage.cinema && stage.compact && !readers && stage.displayName.length > 0, "cinema")
                config.lockStyle = "dashboard"
                win.width = 800
                win.height = 540
                break
            case 5:
                win.check(stage.compact && !readers && !stage.sidesReady, "compact dashboard acquired sensors")
                ValoraMotion.transformMotionEnabled = true
                stage.preview = false
                win.width = 1280
                win.height = 720
                break
            case 6:
                if (!stage.sidesReady || stage.reveal < 1) return
                win.check(readers === 1 && !stage.compact, "dashboard did not resume")
                stage.visible = false
                studioLoader.active = true
                break
            case 7: {
                const studio = studioLoader.item
                const preview = win.tree(studio).find(item => item instanceof ValoraLockStage)
                win.check(studio.selectedScreen.name === "DP-2" && studio.screenWidth === 1080
                    && studio.screenHeight === 1920 && studio.previewWallpaper.endsWith("portrait.ppm"),
                    "preview ignored selected monitor")
                win.check(preview.preview && !preview.enabled && !studio.dirty, "preview activated interactive controls")
                win.check(studio.controlTarget("lockStyle") && studio.controlTarget("lockPrivate")
                    && studio.controlTarget("lockWallpaperDim"), "missing deep link targets")
                studio.stageValue("lockStyle", "cinematic")
                studio.stageValue("lockPrivate", true)
                studio.stageValue("lockWallpaperDim", 0.4)
                win.check(studio.dirty && preview.cinema && preview.privateMode && !config.lockPrivate
                    && config.lockStyle === "dashboard" && config.lockWallpaperDim === 0.28
                    && !stage.cinema && !stage.privateMode && config.edits === 0, "draft leaked into real lock")
                studio.discard()
                win.check(!studio.dirty && !preview.cinema && !preview.privateMode && config.edits === 0, "cancel")
                studio.stageValue("lockStyle", "minimal")
                studio.stageValue("lockWallpaperDim", 0.6)
                studio.applyDraft()
                win.check(config.edits === 1 && config.lockStyle === "minimal" && config.lockWallpaperDim === 0.6
                    && preview.minimal && !studio.dirty, "apply was not a single real configuration edit")
                studio.stageValue("lockPrivate", true)
                config.lockWallpaperDim = 0.2
                win.check(studio.stale, "external change did not invalidate draft")
                studio.applyDraft()
                win.check(!config.lockPrivate && config.edits === 1, "stale apply overwrote settings")
                studio.discard()
                studio.selectedOutput = "DP-1"
                win.check(studio.screenWidth === 1920 && studio.screenHeight === 1080
                    && studio.previewWallpaper.endsWith("landscape.ppm"), "output preview selection")
                studioLoader.width = 345
                Quickshell.screens = [{name: "DP-2", width: 1080, height: 1920}]
                win.check(studio.selectedOutput === "" && studio.selectedScreen.name === "DP-2", "hotplug selection fallback")
                break
            }
            case 8: {
                const studio = studioLoader.item
                const preview = win.tree(studio).find(item => item instanceof ValoraLockStage)
                win.check(preview.width * preview.scale <= studio.width && studio.height > 100, "compact preview clipped")
                studioLoader.active = false
                break
            }
            case 9:
                win.check(!ValoraSystemInfo.lockReaders, "destroyed preview kept sensors")
                console.log("lock presentation and staged editor passed")
                Qt.quit()
            }
            step++
        }
    }
}
"""


def extend(path, code):
    path.write_text(path.read_text().rstrip()[:-1] + code + "\n}\n")


with tempfile.TemporaryDirectory() as tmp:
    folder = Path(tmp)
    fixture["prepare"](folder)
    for name in ("LockStage", "LockStudio", "LockTint", "PreviewFrame", "SettingsChoice", "Slider", "Switch",
                 "TimeSource", "Label", "PlaybackControls", "ForecastStrip", "WeekStrip"):
        shutil.copy(source / f"Valora{name}.qml", folder)
    config = folder / "qs/modules/valora/config"
    services = config.parent / "services"
    extend(folder / "ValoraMotion.qml", "property int enter: 190; property int standard: 100; property bool conserving: false")
    extend(folder / "ValoraTheme.qml", 'property color photoShade: "black"; property color error: "red"')
    singleton(folder / "Quickshell", "Quickshell", """
        property var screens: [{ name: "DP-1", width: 1920, height: 1080 }, { name: "DP-2", width: 1080, height: 1920 }]
    """)
    extend(config / "ValoraConfig.qml", """
        property string lockStyle: "dashboard"
        property bool lockPrivate: false
        property real lockWallpaperDim: 0.28
        property int edits: 0
        function editGroup(values) {
            for (const key of Object.keys(values)) this[key] = values[key]
            edits++
        }
        function wallpaperPathForScreen(name) { return name === "DP-2" ? "portrait.ppm" : "landscape.ppm" }
        property string profileDisplayName: "<i>Тест</i>"
        property string profileAvatarPath: "portrait.ppm"
    """)
    for name in ("portrait", "landscape"):
        (folder / f"{name}.ppm").write_bytes(b"P6\n1 1\n255\nabc")
    singleton(config, "ValoraLocale", 'property string language: "ru_RU"')
    singleton(config, "ValoraPaths", """
        property string username: "test"
        property string defaultWallpaperPath: "landscape.ppm"
        function fileUrl(path) { return Qt.resolvedUrl("../../../../" + path) }
    """)
    singleton(services, "ValoraWallpapers", """
        function isVideo(path) { return false }
        function generatedVideoPosterUrl(path) { return "" }
    """)
    singleton(services, "ValoraWeather", """
        property string city: ""
        property string temperature: ""
        property string currentIcon: "cloud"
        property bool available: false
        property var result: ({})
        function cityTime(t) { return t }
        function hourIndex(t) { return -1 }
    """)
    singleton(services, "ValoraSystemInfo", """
        property int lockReaders: 0
        property var lockStats: ({cpu: 17, ram: 33, memory: 4, disk: 72})
    """)
    singleton(services, "ValoraNotifications", """
        property var history: [{}]
        property var appNameList: ["Mail"]
        property var groupsByAppName: ({Mail: {count: 1}})
    """)
    singleton(services, "ValoraMedia", """
        property string title: "Player title"
        property bool available: true
        property bool isPlaying: true
        property bool canGoNext: true
        property bool canGoPrevious: true
        property bool canTogglePlaying: true
    """)
    (folder / "Check.qml").write_text(CHECK)
    env = dict(os.environ, QML_IMPORT_PATH=tmp, QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
    run = subprocess.run([env.get("QML", "qml"), "Check.qml"], cwd=folder, env=env, timeout=10,
                         stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    print(run.stdout, end="")
    if run.returncode or "lock presentation and staged editor passed" not in run.stdout or "file:///" in run.stdout:
        raise SystemExit(1)
