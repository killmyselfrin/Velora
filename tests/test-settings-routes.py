"""Run the actual Settings registries, localized search and IPC routing in Qt."""

import json
import os
from pathlib import Path
import runpy
import shutil
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]
MODULE = ROOT / "modules/valora"
SINGLETON = runpy.run_path(str(ROOT / "tests/test-control-radios.py"))["singleton"]
LOCALIZE = runpy.run_path(str(ROOT / "scripts/localize-runtime.py"))["localize"]
CHECK = """
import QtQuick
import "ValoraShortcuts.js" as Shortcuts

Window {
    id: win
    visible: true
    FontMetrics {
        id: symbols
        font.family: "Material Symbols Rounded"
        font.pixelSize: 20
    }
    QtObject {
        id: picker
        property bool visible: false
        property int opened: 0
        function open() { visible = true; ++opened }
        function close() { visible = false }
    }
    function check(ok, label) {
        if (!ok) {
            console.error(label)
            Qt.exit(1)
            throw Error(label)
        }
    }

    Timer {
        interval: 20
        running: true
        onTriggered: {
            const registry = ValoraSettingsPageRegistry
            const router = ValoraSettingsRouter
            const extensions = ValoraSettingsSectionRegistry
            ValoraDialogs.show(picker, "settings")
            ValoraDialogs.show(picker, "settings")
            win.check(ValoraDialogs.active && picker.opened === 1, "duplicate native dialog")
            picker.close()
            win.check(!ValoraDialogs.active, "cancel left overlay blocked")
            ValoraDialogs.show(picker, "settings")
            ValoraDialogs.close("wallpaper")
            win.check(picker.visible && ValoraDialogs.active, "previous surface dismissed the dialog")
            ValoraDialogs.close("settings")
            win.check(!picker.visible && !ValoraDialogs.active && picker.opened === 2, "dialog leaked after dismissal")
            const index = registry.searchEntries()
            const seen = new Set()
            const labels = new Set()
            for (const entry of index) {
                const route = registry.resolveRoute(entry.section, entry.key)
                const id = entry.section + ":" + entry.key
                win.check(route?.page === entry.section && route.control === entry.key, "dead route " + id)
                win.check(!seen.has(id), "duplicate search target " + id)
                win.check(!labels.has(entry.label), "ambiguous result " + entry.label)
                seen.add(id)
                labels.add(entry.label)
            }
            for (const page of registry.pages) {
                win.check(seen.has(page.key + ":"), "page missing from search " + page.key)
                const first = registry.rankedSearch(index, page.key)[0]
                win.check(first?.section === page.key && !first.key, "page id eclipsed by a field " + page.key)
            }
            win.check(index.every(entry => entry.icon), "missing icons in search")
            // Arch ships the variable font. A partially matched ligature can
            // render literal text after the glyph and push its label aside.
            if (Qt.fontFamilies().includes(symbols.font.family)) {
                for (const entry of index)
                    win.check(symbols.advanceWidth(entry.icon) <= 30, "unknown symbol " + entry.icon)
                console.log("Search icons rendered", index.length)
            }

            const keys = new Set()
            for (const section of registry.sectionOrder) {
                for (const entry of registry.sectionEntries(section)) {
                    win.check(!keys.has(entry.key), "two owners for " + entry.key)
                    const result = index.find(item => item.section === section && item.key === entry.key)
                    win.check(entry.icon && entry.icon === result?.icon, "inconsistent control icon " + entry.key)
                    keys.add(entry.key)
                    win.check(seen.has(section + ":" + entry.key), "missing control " + entry.key)
                }
            }

            const pins = registry.pinnableSettings()
            win.check(new Set(pins.map(item => item.key)).size === pins.length, "duplicate pin")
            win.check(pins.every(pin => pin.icon && pin.icon === pin.entry.icon), "inconsistent pin icons")
            win.check(pins.some(item => item.key === "contextIslandEnabled"), "island pin")
            win.check(pins.some(item => item.key === "dockAutoHide"), "dock pin")
            win.check(!pins.some(item => item.entry.type === "text" || item.key === "networkCommand"), "pinned command")
            for (const widget of ValoraDesktopWidgetRegistry.definitions())
                win.check(seen.has("widgets:" + widget.key), "widget missing " + widget.key)
            for (const entry of index.filter(e => ["bar", "quick", "general"].includes(e.section))) {
                if (entry.key && !keys.has(entry.key))
                    win.check(extensions.ownsControl(entry.section, entry.key), "unreachable extension " + entry.key)
            }
            for (const key of ["quick", "general"])
                win.check(!extensions.extension(key).tabs?.length, "duplicate tab " + key)

            for (const group of registry.panelGroups) {
                for (const item of group.entries) {
                    win.check(seen.has("bar:" + item.key), "unindexed panel control " + item.key)
                    win.check(extensions.controlGroup("bar", item.key) === group.id, "misrouted " + item.key)
                    if (item.requiresKey) win.check(group.entries.some(row => row.key === item.requiresKey),
                        "inaccessible dependency " + item.key)
                }
            }
            const bar = extensions.extension("bar")
            win.check(bar.tabs.length === 5 && bar.baseTab === 3, "missing Dock tab")
            for (const [key, tab] of [["barStylePreset", 0], ["barKeepLayout", 0], ["barHeight", 1],
                    ["barModuleLayout", 2], ["barWinter", 4], ["barSnow", 4], ["barLights", 4],
                    ["barNewYearIntro", 4]]) {
                const group = extensions.controlGroup("bar", key)
                win.check(!!group && (bar.groupTabs[group] ?? 1) === tab, "wrong panel " + key)
                win.check(seen.has("bar:" + key), "missing panel route " + key)
            }

            const legacyRoutes = [
                ["matugen", "themes", "wallpaperAdaptiveTheme"],
                ["interface:wallpaperAdaptiveTheme", "themes", "wallpaperAdaptiveTheme"],
                ["wallpapers:wallpaperAdaptiveTheme", "themes", "wallpaperAdaptiveTheme"],
                ["recording", "screenshot", "recording"], ["audio", "general", "systemAudio"],
                ["network", "services", "connections"], ["bluetooth", "services", "bluetooth"],
                ["screenshots", "screenshot", ""], ["media & osd", "general", ""],
                ["sound", "notifications", "uiSounds"], ["idle", "lockscreen", "awakeDuringMedia"],
                ["interface:hotCornersEnabled", "hyprland", "hotCornersEnabled"],
                ["appearance:notificationBodyLines", "notifications", "notificationBodyLines"],
                ["interface:motionScale", "preferences", "motion"],
                ["desktop:wallpaperColumns", "wallpapers", "wallpaperColumns"],
                ["monitors", "displays", ""], ["displays:refreshRate", "displays", "refreshRate"],
                ["display:resolution", "displays", "resolution"],
                ["general:colorTemperature", "displays", "colorTemperature"],
                ["audio:nightLightAutomatic", "displays", "nightLightAutomatic"],
                ["appearance:cursor", "interface", "cursor"],
                ["desktop widgets", "widgets", ""], ["shortcuts", "preferences", "keybinds"]
            ]
            for (const [request, page, control] of legacyRoutes) {
                win.check(router.request(request, ""), "refused old route " + request)
                win.check(router.requestedPageKey === page && router.requestedControlKey === control,
                          "misrouted " + request)
            }
            const first = router.routeRevision
            router.request("widgets:desktopWidgetVela", "")
            router.acknowledgeRoute(first)
            win.check(router.requestedControlKey === "desktopWidgetVela", "stale acknowledgment lost target")
            win.check(!router.request("no-such-page", ""), "invalid page opened")
            win.check(registry.rankedSearch(index, "vela")[0].key === "desktopWidgetVela", "Vela not found")
            win.check(registry.rankedSearch(index, "matugen")[0].key === "wallpaperAdaptiveTheme", "Matugen missing")
            win.check(registry.rankedSearch(index, "barStylePreset")[0].section === "bar", "Bar presets missing")
            win.check(registry.rankedSearch(index, "settingsTransition")[0].key === "settingsTransition", "Settings opening missing")
            for (const key of ["motionScale", "motionSpring", "motionInertia", "timing-curve"]) {
                const route = registry.resolveRoute("preferences", key)
                win.check(route?.control === key && seen.has("preferences:" + key), "missing Motion Studio control " + key)
                win.check(registry.rankedSearch(index, key)[0].key === key, "Motion Studio search " + key)
            }
            win.check(registry.rankedSearch(index, "shortcuts")[0].key === "keybinds", "Keyboard alias lost")
            win.check(registry.rankedSearch(index, "LOCAL_QUERY")[0].key === "hotCornersEnabled", "corner search")
            win.check(registry.rankedSearch(index, "j,jb")[0]?.section === "wallpapers", "layout fallback RU")
            win.check(registry.rankedSearch(index, "ьфегпут")[0]?.key === "wallpaperAdaptiveTheme", "layout fallback EN")
            for (const [query, key] of [["Wi‑Fi", "connections"], ["запись экрана", "recording"],
                    ["микрофон", "microphone"], ["ffmpeg", "captureTools"]]) {
                const entry = registry.rankedSearch(index, query)[0]
                win.check(entry?.key === key && extensions.previewOwns(entry.section, key), "missing preview " + query)
            }
            for (const key of ["lockStyle", "lockPrivate", "lockWallpaperDim"]) {
                const entry = index.find(row => row.section === "lockscreen" && row.key === key)
                win.check(entry && extensions.previewOwns("lockscreen", key)
                    && extensions.previewReplaces("lockscreen", key)
                    && extensions.preview("lockscreen") === "ValoraLockStudio.qml",
                    "staged lock editor lost search target " + key)
                win.check(router.request("lockscreen", key) && router.requestedControlKey === key,
                    "lock editor route lost " + key)
            }
            const actions = registry.shellBindings.map(row => row.key)
            win.check(new Set(actions).size === actions.length && actions.length === 20, "shortcut registry mismatch")
            for (const action of actions) {
                win.check(index.filter(row => row.section === "preferences" && row.key === "bind-" + action).length === 1,
                    "missing or repeated shortcut " + action)
            }
            const shortcuts = {launcher: "Win + r", screenshot: "SHIFT+META+s", app1Name: "Ctrl+J",
                app1Command: "Ctrl+J", app1Keys: "CONTROL + K"}
            win.check(Shortcuts.owner(shortcuts, "launcher", "super+SHIFT+S") === "screenshot", "alias")
            win.check(Shortcuts.owner(shortcuts, "launcher", "SUPER+R") === "", "self")
            win.check(Shortcuts.owner(shortcuts, "", "CTRL + J") === "", "command is not a binding")
            win.check(Shortcuts.owner(shortcuts, "", "ctrl + k") === "app1Keys", "app")
            win.check(Shortcuts.keyName(Qt.Key_Q, "q") === "Q"
                && Shortcuts.keyName("Й".charCodeAt(0), "й") === "Q"
                && Shortcuts.keyName(Qt.Key_Comma, ",") === "comma", "physical key")
            win.check(Shortcuts.fromEvent({key: Qt.Key_Backspace, text: "", modifiers: Qt.ControlModifier})
                === "CTRL + Backspace", "modified Backspace")
            console.log("Settings routes passed", index.length)
            Qt.quit()
        }
    }
}
"""


def check(locale):
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp)
        shutil.copy(MODULE / "ValoraShortcuts.js", folder)
        if locale == "ru":
            translations = json.loads((ROOT / "translations/ru_RU.json").read_text())
            for fragment in sorted((ROOT / "translations/valora").glob("ru_RU*.json")):
                translations.update(json.loads(fragment.read_text()))
            SINGLETON(folder / "qs/modules/valora/config", "ValoraLocale",
                      "property var strings: (" + json.dumps(translations) + ")\n"
                      "function tr(text) { return strings[text] ?? text }")
        SINGLETON(folder, "ValoraActionRegistry", "function hotCornerOptions() { return [] }")
        SINGLETON(folder, "ValoraState", "function setPrimaryOpen(key, value) {}")
        for name in ["ValoraSettingsPageRegistry", "ValoraSettingsSectionRegistry",
                     "ValoraDialogs", "ValoraSettingsRouter", "ValoraDesktopWidgetRegistry"]:
            path = folder / (name + ".qml")
            shutil.copy(MODULE / path.name, path)
            if locale == "ru":
                LOCALIZE(path)
            with (folder / "qmldir").open("a") as manifest:
                manifest.write(f"singleton {name} 1.0 {path.name}\n")

        query = translations["Hot corners"] if locale == "ru" else "hot corners"
        (folder / "Check.qml").write_text(CHECK.replace("LOCAL_QUERY", query))
        env = dict(os.environ, QML_IMPORT_PATH=tmp, QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
        result = subprocess.run([env.get("QML", "qml"), "Check.qml"], cwd=folder, env=env, timeout=12,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        print(locale, result.stdout.strip())
        if result.returncode or "Settings routes passed" not in result.stdout or "file:///" in result.stdout:
            raise SystemExit(1)


if __name__ == "__main__":
    for locale in ("en", "ru"):
        check(locale)
