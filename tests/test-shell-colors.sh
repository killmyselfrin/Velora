#!/usr/bin/env bash
# Run with QML=/path/to/qt6/bin/qml bash tests/test-shell-colors.sh.
# Load the real shared component and theme without a desktop or live services.
set -euo pipefail
src="$(cd "$(dirname "$0")/../modules/valora" && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
mkdir -p qs/modules/valora/{config,services}
cp "$src"/Valora{ShellColors,MaterialYouEditor,WallpaperStudio,WallpaperTransitions,WallpaperHero,Slider,Theme,Surface,Icon,IconButton,BarFlow,BarChromaticWash}.qml "$src/ValoraColor.js" .
cp "$src"/Valora{SettingsPageRegistry,SettingsControlRow,SettingsChoice,SettingsFilter,ActionButton,SettingsTabs,SelectionHighlight,SettingsSearch,SettingsRouter,Dialogs,DesktopWidgetRegistry,Switch,Divider,Hint}.qml .
cat > ValoraState.qml <<'QML'
pragma Singleton
import QtQuick
QtObject { function setPrimaryOpen(key, value) {} }
QML
cat > ValoraActionRegistry.qml <<'QML'
pragma Singleton
import QtQuick
QtObject { function hotCornerOptions() { return [] } }
QML
cat > ValoraThemeLibrary.qml <<'QML'
pragma Singleton
import QtQuick
QtObject {property var presets: []}
QML
cat > ValoraMotion.qml <<'QML'
pragma Singleton
import QtQuick
QtObject {
    property bool enabled: true
    property var disabledOpacity: 0
    property var easeEmphasized: 0
    property var easeStandard: 0
    property var micro: 0
    property var panelMotionEnabled: 0
    property bool panelTransformEnabled: false
    property int panelEnterDuration: 0
    property real strength: 1
    property real response: 0.24
    property real resistance: 0.78
    property bool conserving: false
    readonly property bool transformMotionEnabled: enabled && !conserving
}
QML
cat > qs/modules/valora/config/ValoraConfig.qml <<'QML'
pragma Singleton
import QtQuick
QtObject {
    property string wallpaperPaletteProvider: "matugen"
    property bool wallpaperAdaptiveTheme: false

    property var wallpaperAdaptivePalette: ({})

    property bool barChromaticFlow: false
    property bool barShowBackground: true
    property real barChromaticIntensity: 0.3
    property int barChromaticSeconds: 8
    property color wallpaperFlowColorA: "#ff0000"
    property color wallpaperFlowColorB: "#00ff00"
    property string wallpaperPath: ""
    function wallpaperPathForScreen(name) {return wallpaperPath}
    property var wallpaperCollections: []
    property string wallpaperTransitionMode: "random"
    property string wallpaperTransitionEffect: "fade"
    property real wallpaperTransitionStrength: 0.65
    property string wallpaperPickerStyle: "classic"
    property bool wallpaperPreview: true
    property bool wallpaperHideWhenFullscreen: false
    property int wallpaperColumns: 4
    property var lastControlEdit: null
    property bool ready: true
    property int wallpaperTransitionDuration: 0
    property string themePreset: ""
    property var style: ({materialOverrides: {}})
    function sanitizeStyle(s) {return s}
}
QML
cat > qs/modules/valora/config/ValoraPaths.qml <<'QML'
pragma Singleton
import QtQuick
QtObject {
    property string defaultWallpaperPath: ""
    property string defaultWallpaperUrl: ""
    property string bundledWallpaperDirectory: ""
    function fileUrl(p) {return ""}
    function join(a,b) {return ""}
}
QML
cat > qs/modules/valora/services/ValoraWallpapers.qml <<'QML'
pragma Singleton
import QtQuick
import qs.modules.valora.config
QtObject {
    property string defaultFolderPath: ""
    property string effectiveDirectory: ""
    function isVideo(p) {return false}
    function cleanPath(p) {return ""}
    property bool palettePending: false
    property bool paletteFailed: false
    function queueWallpaperPalette() {}
}
QML
cat > ValoraWallpaperTransitionEffect.qml <<'QML'
import QtQuick
Item { property string source; property string effectType; property real progress; property real strength }
QML
cat > qs/modules/valora/services/ValoraPerformance.qml <<'QML'
pragma Singleton
import QtQuick
QtObject { property bool gameModeActive: false }
QML

for directory in . qs/modules/valora/{config,services}; do
    (
        cd "$directory"
        for file in Valora*.qml; do
            if grep -q '^pragma Singleton' "$file"; then printf 'singleton '; fi
            echo "${file%.qml} 1.0 $file"
        done > qmldir
    )
done
cat > Check.qml <<'QML'
import QtQuick
import qs.modules.valora.config
import qs.modules.valora.services
import "ValoraColor.js" as ColorUtils
Item {
    id: screen
    property bool dismissed: false
    ValoraSettingsSearch {
        id: search
        width: 440
        onDismissed: {
            screen.dismissed = true
            screen.forceActiveFocus()
        }
    }
    ValoraBarFlow { id: clock; onScreen: true }
    Rectangle {
        width: 360; height: 48
        ValoraBarChromaticWash { id: horizontal; flow: clock }
    }
    Rectangle {
        width: 48; height: 360
        ValoraBarChromaticWash { id: vertical; flow: clock; vertical: true }
    }
    ValoraMaterialYouEditor { id: editor; width: 750; height: 700 }
    ValoraWallpaperStudio { id: wallpapers; width: 680; height: 700 }
    ValoraShellColors { id: narrow; width: 320; height: implicitHeight }
    function check(ok, label) {
        if (ok) return
        console.error(label)
        Qt.exit(1)
        throw Error(label)
    }
    function checkForegrounds() {
        const theme = ValoraTheme
        for (const role of ["Accent", "AccentSecondary", "AccentBlue", "Background",
                "PrimaryContainer", "SecondaryContainer", "TertiaryContainer", "Error", "ErrorContainer",
                "PrimaryFixed", "SecondaryFixed", "TertiaryFixed",
                "PrimaryFixedVariant", "SecondaryFixedVariant", "TertiaryFixedVariant"]) {
            const fill = theme[role[0].toLowerCase() + role.slice(1).replace("Variant", "")]
            const base = fill.a < 1 ? Qt.tint(theme.background, fill) : fill
            const ratio = ColorUtils.contrastRatio(theme["on" + role], base)
            check(ratio >= 4.5, theme.presetName + " on" + role + " contrast " + ratio)
        }
    }
    Component.onCompleted: {
        search.focusSearch()
        search.query = "matugen"
        check(search.filteredEntries.length === 1, "unique color search result")
        search.activate(0)
        check(screen.dismissed && !search.query && screen.focus, "focus not restored after search")
        check(ValoraSettingsRouter.requestedPageKey === "themes"
            && ValoraSettingsRouter.requestedControlKey === "wallpaperAdaptiveTheme", "color shortcut")
        check(!clock.animating, "disabled clock")
        ValoraConfig.barChromaticFlow = true
        check(clock.animating && clock.primary == ValoraConfig.wallpaperFlowColorA, "raw color pair")
        clock.onScreen = false
        check(!clock.animating, "hidden")
        clock.onScreen = true
        ValoraPerformance.gameModeActive = true
        check(!clock.animating, "game mode")
        ValoraPerformance.gameModeActive = false
        ValoraMotion.conserving = true
        check(!clock.animating, "battery saver")
        ValoraMotion.conserving = false
        check(clock.animating, "resume after battery saver")
        ValoraMotion.enabled = false
        check(!clock.animating, "motion disabled")
        check(horizontal.gradient.orientation === Gradient.Horizontal && vertical.gradient.orientation === Gradient.Vertical, "axis")
        check(horizontal.firstTone == vertical.firstTone && horizontal.secondTone == vertical.secondTone, "same tones")
        check(horizontal.firstTone != horizontal.secondTone, "distinct tones")
        check(ValoraTheme.contextColor("recording", "", "") == ValoraTheme.critical, "recording")
        check(ValoraTheme.contextColor("privacy", "", "") == ValoraTheme.warning, "privacy")
        check(ValoraTheme.contextColor("event", "success", "") == ValoraTheme.success, "event")
        const original = String(ValoraTheme.accent)
        check(!narrow.adaptive && editor.colorFor("primary") == ValoraTheme.accent, "base")
        ValoraConfig.wallpaperAdaptiveTheme = true
        check(narrow.fallback, "missing")
        ValoraConfig.wallpaperAdaptivePalette = {dark: {primary:"#a1b2c3",secondary:"#ccddbb",surface:"#151515"},light:{primary:"#254360",surface:"#eeeeee"}}
        check(!narrow.fallback && String(ValoraTheme.accent) === "#a1b2c3","dark palette")
        ValoraConfig.themePreset = ValoraTheme.presets.find(t => !t.dark).id
        check(String(ValoraTheme.accent) === "#254360" && editor.colorFor("primary") == ValoraTheme.accent,"light palette")
        checkForegrounds()
        check(clock.primary == ValoraTheme.accent && vertical.firstTone.hslLightness > 0.6, "light bar")
        check(editor.hasBothSchemes, "dual palette preview unavailable")
        editor.preview = "dark"
        check(editor.colorFor("primary") == "#a1b2c3" && String(ValoraTheme.accent) === "#254360", "preview changed shell")
        editor.preview = ""
        check(editor.groups.reduce((n, group) => n + group.roles.length, 0) === 49, "missing semantic roles")
        check(editor.activeRoles.length === 8, "expanded every role without a search")
        editor.roleFilter = "#254360"
        check(editor.activeRoles.includes("primary"), "search by hex")
        editor.roleFilter = editor.names.on_surface_variant.toUpperCase()
        check(editor.activeRoles.includes("on_surface_variant"), "localized search outside current group")
        editor.roleFilter = "on primary"
        check(editor.filteredRoles(["primary","on_primary"]).length === 1, "role search")
        editor.setRoleColor("primary","#aa1122")
        editor.roleFilter = ""
        check(editor.overrideCount === 1, "override count stale")
        check(String(ValoraTheme.accent) === "#aa1122", "manual")
        ValoraConfig.wallpaperAdaptiveTheme = false
        check(String(ValoraTheme.accent) === "#aa1122", "keep manual")
        check(String(clock.primary) === "#aa1122", "manual bar")
        editor.clearRoleColor("primary")
        check(editor.overrideCount === 0, "clear left a custom color")
        ValoraConfig.themePreset = ""
        check(String(ValoraTheme.accent) === original && editor.colorFor("primary") == ValoraTheme.accent,"restore")
        for (const preset of ValoraTheme.builtInPresets) {
            ValoraConfig.themePreset = preset.id
            checkForegrounds()
        }
        editor.setRoleColor("primary", "#171717")
        editor.setRoleColor("on_primary", "#202020")
        checkForegrounds()
        editor.setRoleColor("on_primary", "#dceefd")
        check(String(ValoraTheme.onAccent) === "#dceefd", "readable manual foreground was discarded")
        wallpapers.goTo("wallpaperTransitionDuration")
        check(wallpapers.transitions && wallpapers.transitionEffects.length === 22, "transition library")
        wallpapers.selectEffect("wave")
        check(ValoraConfig.wallpaperTransitionEffect === "wave" && ValoraConfig.wallpaperTransitionMode === "custom", "choice")
        console.log("PASS shell colors")
        Qt.quit()
    }
}
QML
export QML_IMPORT_PATH="$tmp" QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
timeout 12 "${QML:-qml}" Check.qml 2>&1 | tee result.log
grep -q 'PASS shell colors' result.log
if grep -Eq 'ReferenceError|TypeError|Binding loop|Cannot assign|Unable to assign|recursive rearrange' result.log; then exit 1; fi
