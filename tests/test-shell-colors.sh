#!/usr/bin/env bash
# Run with QML=/path/to/qt6/bin/qml bash tests/test-shell-colors.sh.
# Load the real shared component and theme without a desktop or live services.
set -euo pipefail
src="$(cd "$(dirname "$0")/../modules/valora" && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
mkdir -p qs/modules/valora/{config,services} Quickshell/Services/UPower
cp "$src"/Valora{ShellColors,MaterialYouEditor,WallpaperStudio,WallpaperTransitions,WallpaperHero,WallpaperShellPreview,Slider,Theme,Surface,Icon,IconButton,BarFlow,BarChromaticWash}.qml "$src/ValoraColor.js" .
cp "$src"/Valora{SettingsPageRegistry,SettingsControlRow,SettingsChoice,InputPulse,SettingsFilter,ActionButton,SettingsTabs,SelectionHighlight,SettingsSearch,SettingsRouter,Dialogs,DesktopWidgetRegistry,Switch,Divider,Hint}.qml .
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
cat > Quickshell/Services/UPower/qmldir <<'QML'
module Quickshell.Services.UPower
singleton UPower 1.0 UPower.qml
QML
cat > Quickshell/Services/UPower/UPower.qml <<'QML'
pragma Singleton
import QtQuick
QtObject {
    property bool onBattery: false
    property QtObject displayDevice: QtObject { property bool ready: true; property real percentage: 1.0 }
}
QML
cat > sample.svg <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" width="640" height="360"><rect width="640" height="360" fill="#192d50"/></svg>
SVG
cat > qs/modules/valora/config/ValoraConfig.qml <<'QML'
pragma Singleton
import QtQuick
QtObject {
    property string wallpaperPaletteProvider: "matugen"
    property bool wallpaperAdaptiveTheme: false
    property real wallpaperDim: 0.06
    property bool barVertical: false
    property bool barRight: false
    property bool barBottom: false
    property bool dockEnabled: true
    property int dockHeight: 68
    property int barHeight: 44
    property int barRadius: 12
    property int barEdgeMargin: 8
    property string barGroupStyle: "segmented"
    property real barOpacity: 1
    property int barWorkspaceCount: 6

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
    property var style: ({materialOverrides: {}, motionScale:0})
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
    property string sceneWallpaperPath: ""
    property var scenePalette: ({})
    readonly property var effectivePalette: sceneWallpaperPath ? (scenePalette.palettes ?? ({})) : ValoraConfig.wallpaperAdaptivePalette
    readonly property color effectiveFlowA: sceneWallpaperPath ? (scenePalette.primary ?? "#9067b3") : ValoraConfig.wallpaperFlowColorA
    readonly property color effectiveFlowB: sceneWallpaperPath ? (scenePalette.secondary ?? "#ca7e67") : ValoraConfig.wallpaperFlowColorB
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

cat > qs/modules/valora/services/ValoraScenes.qml <<'QML'
pragma Singleton
import QtQuick
QtObject { property var activePolicy: ({}) }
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
import Quickshell.Services.UPower
import "ValoraColor.js" as ColorUtils
Window {
    width: 900
    height: 760
    visible: true
Item {
    id: screen
    anchors.fill: parent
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
    ValoraWallpaperShellPreview {
        id: audition
        width: 660
        height: 600
        previewSource: Qt.resolvedUrl("sample.svg")
        wallpaperName: "Local fixture"
        video: true
        globalSelection: true
        palettePending: false
        paletteFailed: false
        samplePalette: ({primary:"#ba93fe",secondary:"#dfae91",palettes:{
            dark:{primary:"#ba93fe",surface:"#15151d",surface_container:"#24242e"},
            light:{primary:"#954922",surface:"#fbf1e0",surface_container:"#f6eddb"}
        }})
        outputAspect: 16 / 9
        canApply: true
        property int applied: 0
        property int returned: 0
        onApply: applied++
        onBack: returned++
        onToggleVideo: videoPaused = !videoPaused
    }
    function named(item, name) {
        if (item.objectName === name) return item
        for (const child of item.children) {
            const found = named(child, name)
            if (found) return found
        }
        return null
    }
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
        ValoraWallpapers.sceneWallpaperPath = "/scene.jpg"
        ValoraWallpapers.scenePalette = {primary:"#aabbcc",secondary:"#ddeeff",
            palettes:{dark:{primary:"#aabbcc",surface:"#151515"}}}
        check(String(ValoraTheme.accent) === "#aabbcc" && editor.colorFor("primary") == ValoraTheme.accent
            && ValoraConfig.wallpaperAdaptivePalette.dark.primary === "#a1b2c3", "scene palette overwrote base")
        ValoraWallpapers.sceneWallpaperPath = ""
        check(String(ValoraTheme.accent) === "#a1b2c3", "base palette not restored")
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
        ValoraConfig.themePreset = "valora-dark"
        ValoraScenes.activePolicy = {themePreset:"paper"}
        check(!ValoraTheme.dark && ValoraTheme.activePreset.id === "paper" &&
            ValoraConfig.themePreset === "valora-dark", "scene preset changed base config")
        ValoraScenes.activePolicy = {themePreset:"deleted-theme"}
        check(ValoraTheme.dark, "missing scene preset did not inherit")
        ValoraScenes.activePolicy = {}
        check(ValoraTheme.activePreset.id === "valora-dark", "scene preset did not restore")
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
        // A selected wallpaper can be auditioned without touching any
        // persisted material role or the real shell palette.
        ValoraConfig.themePreset = ""
        ValoraConfig.style = ({materialOverrides:{}, motionScale:1})
        ValoraConfig.wallpaperAdaptiveTheme = true
        check(String(audition.accent) === "#ba93fe" && String(ValoraTheme.accent) === "#a1b2c3", "staged palette changed shell")
        audition.globalSelection = false
        check(audition.accent == ValoraTheme.accent, "per-output preview changed global palette")
        audition.globalSelection = true
        ValoraConfig.style = ({materialOverrides:{primary:"#112233"}, motionScale:1})
        check(String(audition.accent) === "#112233", "preview ignored manual material role")
        ValoraConfig.style = ({materialOverrides:{}, motionScale:1})
        const actualConfig = JSON.stringify(ValoraConfig.wallpaperAdaptivePalette)
        named(audition, "previewLauncher").trigger()
        check(audition.panel === "launcher", "launcher audition")
        named(audition, "previewControl").trigger()
        check(audition.panel === "control", "control center audition")
        named(audition, "auditionVideoControl").trigger()
        check(audition.videoPaused, "video audition pause")
        named(audition, "auditionBack").trigger()
        named(audition, "auditionApply").trigger()
        check(audition.returned === 1 && audition.applied === 1 && JSON.stringify(ValoraConfig.wallpaperAdaptivePalette) === actualConfig,
            "preview must delegate explicit actions without writes")
        audition.canApply = false
        named(audition, "auditionApply").trigger()
        check(audition.applied === 1, "preview apply must reject unavailable output")

        // Start a real bounded palette interpolation. Interruption retargets
        // the currently displayed frame, not the old destination.
        ValoraConfig.wallpaperAdaptivePalette = {dark:{primary:"#f0a050", surface:"#282522"},light:{primary:"#254360",surface:"#eeeeee"}}
        check(ValoraTheme.paletteClock.running && String(ValoraTheme.accent) === "#a1b2c3", "palette animation didn't start at displayed frame")
        // Exercise the same interpolation as the 33 ms timer at a known
        // point. On a busy renderer the first scheduled callback may run
        // after the entire transition. The final stage still waits for
        // the real clock to animate and stop without intervention.
        ValoraTheme.paletteStartedAt = Date.now() - ValoraTheme.paletteDuration / 2
        ValoraTheme.advancePalette()
        screen.check(String(ValoraTheme.accent) !== "#a1b2c3" && String(ValoraTheme.accent) !== "#f0a050", "no interpolated frame")
        screen.checkForegrounds()
        const current = String(ValoraTheme.accent)
        ValoraConfig.wallpaperAdaptivePalette = {dark:{primary:"#74b6d2",surface:"#202530"},light:{primary:"#254360",surface:"#eeeeee"}}
        screen.check(String(ValoraTheme.accent) === current, "rapid wallpaper changes flashed")
        stages.start()
    }
    Timer {
        id: stages
        interval: 120
        repeat: true
        property int step: 0
        onTriggered: {
            const canvas = screen.named(audition, "auditionDesktop")
            const wallpaper = screen.named(audition, "auditionWallpaper")
            screen.check(canvas.width > 0 && canvas.height > 0 && canvas.width <= audition.width && wallpaper.status === Image.Ready,
                "preview desktop size/source")
            if (step === 0) {
                audition.width = 274
                audition.outputAspect = 9 / 16
                ValoraConfig.barVertical = true
                ValoraConfig.barRight = true
            } else if (step === 1) {
                screen.check(canvas.width <= audition.width && canvas.height > canvas.width, "portrait preview proportions")
                const previewBar = screen.named(audition, "auditionBar")
                screen.check(previewBar.height > previewBar.width && previewBar.x > canvas.width / 2, "portrait right-edge bar")
                ValoraPerformance.gameModeActive = true
                screen.check(!ValoraTheme.paletteClock.running && String(ValoraTheme.accent) === "#74b6d2", "game mode didn't finish transition")
                ValoraPerformance.gameModeActive = false
                UPower.onBattery = true
                UPower.displayDevice.percentage = 0.12
                ValoraConfig.wallpaperAdaptivePalette = {dark:{primary:"#b8d080",surface:"#242c20"},light:{primary:"#254360",surface:"#eeeeee"}}
                screen.check(!ValoraTheme.paletteClock.running && String(ValoraTheme.accent) === "#b8d080", "low battery animation")
                UPower.onBattery = false
                ValoraConfig.style = ({motionScale:0,materialOverrides:{}})
                ValoraConfig.wallpaperAdaptivePalette = {dark:{primary:"#a0bece",surface:"#252529"},light:{primary:"#254360",surface:"#eeeeee"}}
                screen.check(!ValoraTheme.paletteClock.running && String(ValoraTheme.accent) === "#a0bece", "reduced motion animation")
                ValoraConfig.style = ({motionScale:1,materialOverrides:{}})
                ValoraConfig.wallpaperAdaptivePalette = {dark:{primary:"#bc9de0",surface:"#291b30"},light:{primary:"#254360",surface:"#eeeeee"}}
                screen.check(ValoraTheme.paletteClock.running, "animation did not resume")
                interval = 520
            } else {
                screen.check(!ValoraTheme.paletteClock.running && String(ValoraTheme.accent) === "#bc9de0", "palette clock did not stop")
                screen.checkForegrounds()
                stop()
                console.log("PASS shell colors")
                Qt.quit()
            }
            step++
        }
    }
}
}
QML
export QML_IMPORT_PATH="$tmp" QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
timeout 12 "${QML:-qml}" Check.qml 2>&1 | tee result.log
grep -q 'PASS shell colors' result.log
if grep -Eq 'ReferenceError|TypeError|Binding loop|Cannot assign|Unable to assign|recursive rearrange' result.log; then exit 1; fi
