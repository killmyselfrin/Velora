pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "AppTransparency.js" as AppTransparency
import "LockComposition.js" as LockComposition
import "AudioProfile.js" as AudioProfile

Singleton {
    id: root

    readonly property int schemaVersion: 19
    readonly property string configDirectory: ValoraPaths.configDirectory
    readonly property string filePath: ValoraPaths.nativeConfigFile

    // Keep only one edit in memory. Never undo over a later external change.
    property var lastControlEdit: null
    property var settingsPins: ["contextIslandEnabled", "dockAutoHide"]
    // A style or edge can change several keys in one click. Track that click
    // as one edit and check every value again before restoring any of them.
    function editGroup(values): void {
        const changes = []
        for (const key of Object.keys(values)) {
            const before = root[key]
            if (JSON.stringify(before) === JSON.stringify(values[key])) continue
            root[key] = values[key]
            changes.push({ key, before, after: JSON.stringify(root[key]) })
        }
        if (changes.length) lastControlEdit = { changes }
    }

    function undoControlEdit(): void {
        const edit = lastControlEdit
        lastControlEdit = null
        if (!edit) return
        if (edit.changes) {
            if (edit.changes.some(change => JSON.stringify(root[change.key]) !== change.after))
                return
            for (const change of edit.changes) root[change.key] = change.before
            return
        }
        if (edit.preset !== undefined && root.barStylePreset !== "custom") return
        const current = edit.style ? root.style[edit.key] : root[edit.key]
        if (current !== edit.after) return
        if (edit.style) {
            const next = Object.assign({}, root.style)
            next[edit.key] = edit.before
            root.style = root.sanitizeStyle(next)
        } else {
            root[edit.key] = edit.before
            if (edit.preset !== undefined) root.barStylePreset = edit.preset
        }
    }

    property bool ready: false
    property bool loading: false
    property bool writing: false
    readonly property bool localChangesPending: writing || saveTimer.running
    property bool pendingInitialWrite: false
    property bool hyprlandApplyPending: false
    property string lastHyprlandSignature: ""
    readonly property bool applyingHyprland: hyprlandApplyPending || hyprlandSync.running
    property int hyprlandApplyStatus: 0

    property string wallpaperPath: ""
    property string wallpaperDirectory: ""
    property bool wallpaperPreview: true
    property int wallpaperColumns: 4
    property int wallpaperChangeInterval: 0
    // Wallpaper Studio 2.0 metadata lives in native.json, not a second
    // background daemon or an independently managed favorites database.
    property var wallpaperFavorites: []
    property var wallpaperCollections: []
    property var wallpaperMonitors: ({})
    property string wallpaperAutoSource: "folder"
    property string wallpaperPaletteProvider: "matugen"
    property bool wallpaperAdaptiveTheme: true
    property var wallpaperAdaptivePalette: ({})
    // Cached output of the one-shot wallpaper palette probe.
    property string wallpaperFlowColorA: "#9067b3"
    property string wallpaperFlowColorB: "#ca7e67"
    property bool wallpaperHideWhenFullscreen: true
    property int wallpaperTransitionDuration: 650
    property string wallpaperTransitionMode: "random"
    property string wallpaperPickerStyle: "classic"
    property real wallpaperTransitionStrength: 0.65
    readonly property var wallpaperEffects: ["fade", "wipe", "circle", "dissolve", "wave", "lens", "blinds", "zoom", "swipe", "paint", "clock", "hex", "ink", "spiral", "curtain", "diamond", "tide", "petals", "prism", "ripple", "shutter", "rain"]
    property string wallpaperTransitionEffect: "fade"
    property real wallpaperDim: 0.06
    property string lockStyle: "dashboard"
    property bool lockPrivate: false
    property real lockWallpaperDim: 0.28
    property var lockOutputCompositions: ({})

    function lockCompositionForScreen(screenName): var {
        return LockComposition.forScreen(root.lockOutputCompositions, screenName)
    }

    property int overviewWorkspaceCount: 6
    property int overviewColumns: 3

    property bool dockEnabled: true
    property bool dockAutoHide: true
    property bool dockPinned: false
    property bool dockExclusiveZone: false
    property int dockHeight: 68
    property int dockIconSize: 42
    property int dockBottomMargin: 9
    property var dockPinnedApps: []
    // Keep the requested value intact when the height is temporarily reduced.
    readonly property int dockEffectiveIconSize: Math.min(dockIconSize, Math.max(26, dockHeight - 22))

    function toggleDockApp(appId: string): void {
        if (!appId) return
        const current = Array.from(root.dockPinnedApps ?? [])
        const index = current.findIndex(id => String(id).toLowerCase() === appId.toLowerCase())
        if (index >= 0)
            current.splice(index, 1)
        else
            current.push(appId)
        root.editGroup({ dockPinnedApps: current })
    }

    property bool barBottom: false
    property bool barVertical: false
    property bool barRight: false
    property bool barAutoHide: false
    property bool barAutoHidePushWindows: true
    property bool barShowOnSuper: false
    property int barShowOnSuperDelay: 140
    property var barScreenList: []
    property bool barShowDate: true
    property var barOutputLayouts: ({})
    property var barModuleLayout: root.defaultBarModuleLayout()
    property var barVerticalModuleLayout: root.defaultVerticalBarModuleLayout()
    property string barStylePreset: "mosaic"
    property string barSurfaceStyle: "hug"
    property string barGroupStyle: "segmented"
    property bool barShowBackground: true
    property bool barKeepLayout: false
    property bool barWinter: false
    property bool barCanvasPainter: false
    property bool barSnow: true
    property bool barLights: true
    property bool barNewYearIntro: true
    property bool barShadow: false
    // Chromatic Flow is independent from the optional adaptive accent theme.
    property bool barChromaticFlow: false
    property real barChromaticIntensity: 0.20
    property int barChromaticSeconds: 28
    property string barDividerStyle: "line"
    property int barDividerSpacing: 20
    property int barHeight: 44
    property int barRadius: 7
    property real barOpacity: 1
    property int barEdgeMargin: 0
    property int barModuleSpacing: 5
    property int barHorizontalPadding: 6
    property int barWorkspaceCount: 6
    property string barWorkspaceStyle: "dots"
    property bool barClock24Hour: true
    property bool barClockShowSeconds: true
    property string barClockDateFormat: "compact"

    property bool frameEnabled: false
    property int frameThickness: 4
    property string frameColor: "#000000"
    property bool frameBarSideVisible: true

    property int screenRoundingMode: 0
    property int screenCornerRadius: 22
    property bool deadPixelWorkaround: false
    property bool hotCornersEnabled: true
    property bool hotCornerValueScroll: true
    property bool hotCornerClickless: false
    property int hotCornerRegionWidth: 250
    property int hotCornerRegionHeight: 5
    property string hotCornerBottomLeftAction: "none"
    property string hotCornerBottomRightAction: "sidebarRightOpen"
    property bool hotCornerVisualize: false
    property bool hotCornerClicklessEnd: true
    property int hotCornerVerticalOffset: 1

    property bool oskPinned: false
    property string oskLayout: "English (US)"

    property int launcherWidth: 680
    property int launcherResults: 8
    property bool launcherPinned: true
    property bool captureNotification: true
    property bool captureSave: false
    property bool awakeDuringMedia: false
    property bool awakeDuringRecording: false
    property bool weatherEnabled: false
    property string weatherLocation: ""
    property string weatherUnit: "celsius"
    property int weatherMinutes: 30
    property bool trackFocusTime: false
    property bool uiSounds: true
    property real uiSoundVolume: 0.42
    property int osdTimeout: 1000

    property int colorTemperature: 5000
    property bool nightLightEnabled: false
    property bool nightLightAutomatic: true

    property string networkCommand: "nm-connection-editor"
    property string networkEthernetCommand: "nm-connection-editor"
    property string bluetoothCommand: "blueman-manager"
    property string taskManagerCommand: ""
    property string changePasswordCommand: "passwd"
    property var appTransparency: []
    property var audioCustomProfile: null

    property string profileDisplayName: ""
    property string profileAvatarPath: ""

    property bool quickSliderBrightness: true
    property bool quickSliderVolume: true
    property bool quickSliderMic: false
    property var quickControlTiles: root.defaultQuickControlTiles()

    property bool desktopWidgetsEnabled: true
    property bool desktopWidgetClock: true
    property bool desktopWidgetContext: true
    property bool desktopWidgetSystem: true
    property bool desktopWidgetVela: false
    property bool desktopWidgetCalendar: false
    property bool desktopWidgetWeather: false
    property bool desktopWidgetTimer: false
    property var desktopWidgetComposition: root.defaultDesktopWidgetComposition()
    // Per-monitor positions are used only by the opt-in free layout.
    property var desktopWidgetFreeLayouts: ({})
    property var desktopWidgetStyles: root.defaultDesktopWidgetStyles()
    property bool desktopWidgetsCompact: false
    property string desktopWidgetsLayout: "balanced"
    property real desktopWidgetsScale: 1.0
    property real desktopWidgetsOpacity: 0.94

    property bool contextIslandEnabled: true
    property bool mediaOverlayEnabled: true
    property bool onlineLyrics: false
    property string mediaOverlayPosition: "bottom-right"
    property string mediaOverlayGamingPosition: "bottom-right"
    property int mediaOverlayGamingAutoHideSeconds: 8
    property string widgetLyricMode: "flow"
    property string lyricEffectMode: "gentle"
    property bool integrationMode: true
    property string cursorTheme: "system"
    property int cursorSize: 24
    property string themePreset: "valora-dark"

    property var keybinds: root.defaultKeybinds()
    property var animations: root.defaultAnimations()

    // Style Studio is persisted as one object so new visual controls can be
    // added without scattering a separate save signal across the config API.
    property var style: ({
        interfaceFont: "",
        frostedWallpaper: false,
        liquidGlass: false,
        glassBlur: 0.56,
        glassTint: 0.44,
        glassDepth: 0.64,
        glassGloss: 0.7,
        glassGrain: 0.28,
        glassFinish: "clear",
        glassOpacity: 1.0,
        borderStrength: 1.0,
        radiusScale: 1.0,
        densityScale: 1.0,
        motionScale: 0.92,
        motionAmount: 1.0,
        motionSpring: 1.0,
        motionInertia: 0.5,
        settingsTransition: "desktop",
        accentStrength: 1.0,
        sheenEnabled: true,
        dockHoverScale: 1.04,
        contextIslandScale: 1.0,
        contextIslandDetail: true,
        contextIslandIndicators: true,
        notificationScale: 1.0,
        notificationCompact: false,
        notificationBodyLines: 4
    })

    signal reloaded()
    signal saved()

    function defaultKeybinds(): var {
        return {
            closeWindow: "ALT + Q",
            launcher: "SUPER + R",
            settings: "SUPER + Escape",
            controlCenter: "SUPER + C",
            overview: "SUPER + Tab",
            calendar: "SUPER + S",
            clipboardSearch: "SUPER + V",
            wallpaper: "SUPER + W",
            randomWallpaper: "",
            mediaOverlay: "SUPER + SHIFT + M",
            session: "SUPER + X",
            lock: "SUPER + SHIFT + L",
            taskManager: "SUPER + SHIFT + Escape",
            osk: "",
            screenTranslate: "SUPER + T",
            screenshot: "SUPER + SHIFT + S",
            regionSearch: "",
            regionOcr: "",
            regionRecord: "SUPER + SHIFT + R",
            regionRecordWithSound: "",
            app1Name: "Application 1",
            app1Keys: "",
            app1Command: "",
            app2Name: "Application 2",
            app2Keys: "",
            app2Command: "",
            app3Name: "Application 3",
            app3Keys: "",
            app3Command: "",
            app4Name: "Application 4",
            app4Keys: "",
            app4Command: ""
        }
    }

    function defaultAnimations(): var {
        return {
            enabled: true,
            windowMs: 240,
            workspaceMs: 300,
            layerMs: 220,
            fadeMs: 170,
            workspaceDistance: 14,
            curve: "balanced"
        }
    }

    function sanitizeKeybinds(value): var {
        const input = value && typeof value === "object" ? value : {}
        const defaults = root.defaultKeybinds()
        const result = ({})
        for (const key of Object.keys(defaults)) {
            const fallback = defaults[key]
            const raw = Object.prototype.hasOwnProperty.call(input, key) ? input[key] : fallback
            result[key] = String(raw ?? fallback).trim()
        }
        return result
    }

    function sanitizeAnimations(value): var {
        const input = value && typeof value === "object" ? value : {}
        return {
            enabled: input.enabled === undefined ? true : Boolean(input.enabled),
            windowMs: Math.round(root.clampNumber(input.windowMs, 80, 1200, 240)),
            workspaceMs: Math.round(root.clampNumber(input.workspaceMs, 80, 1600, 300)),
            layerMs: Math.round(root.clampNumber(input.layerMs, 80, 1200, 220)),
            fadeMs: Math.round(root.clampNumber(input.fadeMs, 60, 1000, 170)),
            workspaceDistance: Math.round(root.clampNumber(input.workspaceDistance, 4, 40, 14)),
            curve: ["snappy", "soft"].includes(input.curve) ? input.curve : "balanced"
        }
    }

    function defaultBarModuleLayout(): var {
        return {
            left: ["settings", "launcher", "workspaces"],
            center: ["context", "clock"],
            right: ["tray", "network", "bluetooth", "audio", "notifications", "control", "session"]
        }
    }

    function defaultVerticalBarModuleLayout(): var {
        return {
            left: ["launcher", "separator", "workspaces"],
            center: ["context"],
            right: ["network", "bluetooth", "notifications", "separator", "clock", "separator", "audio", "control", "session"]
        }
    }

    function sanitizeBarModuleZone(value, fallback): var {
        if (!Array.isArray(value))
            return fallback.slice()
        const result = []
        for (let i = 0; i < value.length && result.length < 16; ++i) {
            const id = String(value[i] ?? "").trim()
            if (id.length > 0)
                result.push(id)
        }
        return result
    }

    function sanitizeBarModuleLayout(value): var {
        const input = value && typeof value === "object" ? value : {}
        const defaults = root.defaultBarModuleLayout()
        return {
            left: root.sanitizeBarModuleZone(input.left, defaults.left),
            center: root.sanitizeBarModuleZone(input.center, defaults.center),
            right: root.sanitizeBarModuleZone(input.right, defaults.right)
        }
    }

    function sanitizeVerticalBarModuleLayout(value): var {
        const input = value && typeof value === "object" ? value : {}
        const defaults = root.defaultVerticalBarModuleLayout()
        return {
            left: root.sanitizeBarModuleZone(input.left, defaults.left),
            center: root.sanitizeBarModuleZone(input.center, defaults.center),
            right: root.sanitizeBarModuleZone(input.right, defaults.right)
        }
    }

    // Per-output entries are sparse. Missing orientations always inherit
    // the live global layout, including future changes of the bar preset.
    function sanitizeBarOutputLayouts(value): var {
        const result = {}
        if (!value || typeof value !== "object" || Array.isArray(value)) return result
        for (const name of Object.keys(value)) {
            if (Object.keys(result).length >= 16) break
            if (!/^[a-zA-Z0-9_.:-]{1,80}$/.test(name) || ["__proto__", "prototype", "constructor"].includes(name))
                continue
            const entry = {}
            for (const axis of ["horizontal", "vertical"]) {
                const modules = value[name]?.[axis]
                if (modules && ["left", "center", "right"].every(zone => Array.isArray(modules[zone])))
                    entry[axis] = axis === "vertical" ? root.sanitizeVerticalBarModuleLayout(modules)
                        : root.sanitizeBarModuleLayout(modules)
            }
            if (entry.horizontal || entry.vertical) result[name] = entry
        }
        return result
    }

    function setOutputModules(name: string, axis: string, layout: var): void {
        if (!name || !["horizontal", "vertical"].includes(axis)) return
        const entry = Object.assign({}, root.barOutputLayouts[name])
        if (layout) entry[axis] = layout
        else delete entry[axis]
        const next = Object.assign({}, root.barOutputLayouts)
        if (entry.horizontal || entry.vertical) next[name] = entry
        else delete next[name]
        root.editGroup({ barOutputLayouts: root.sanitizeBarOutputLayouts(next) })
    }

    function defaultQuickControlTiles(): var {
        return ["network", "bluetooth", "nightLight", "gameMode", "keepAwake", "easyEffects"]
    }

    function sanitizeQuickControlTiles(value): var {
        const defaults = root.defaultQuickControlTiles()
        const input = Array.isArray(value) ? value : defaults
        const result = []
        for (let i = 0; i < input.length && result.length < defaults.length; ++i) {
            const id = String(input[i] ?? "").trim()
            if (defaults.includes(id) && !result.includes(id))
                result.push(id)
        }
        return result.length > 0 ? result : defaults.slice()
    }

    function defaultDesktopWidgetComposition(): var {
        return {
            primary: ["clock", "context", "vela", "timer"],
            secondary: ["system", "calendar", "weather"]
        }
    }

    function defaultDesktopWidgetStyles(): var {
        return { clock: "classic", context: "classic", system: "classic" }
    }

    function sanitizeDesktopWidgetStyles(value): var {
        const defaults = root.defaultDesktopWidgetStyles()
        const result = Object.assign({}, defaults)
        if (!value || typeof value !== "object" || Array.isArray(value))
            return result
        for (const id of Object.keys(defaults)) {
            const choice = String(value[id] ?? defaults[id])
            result[id] = ["classic", "minimal", "aurora"].includes(choice) ? choice : defaults[id]
        }
        return result
    }

    function desktopWidgetStyle(id): string {
        const key = String(id ?? "")
        return root.sanitizeDesktopWidgetStyles(root.desktopWidgetStyles)[key] ?? "classic"
    }

    function setDesktopWidgetStyle(id, style): void {
        const key = String(id ?? "")
        if (!Object.prototype.hasOwnProperty.call(root.defaultDesktopWidgetStyles(), key))
            return
        const requested = String(style ?? "classic")
        if (!["classic", "minimal", "aurora"].includes(requested))
            return
        const next = root.sanitizeDesktopWidgetStyles(root.desktopWidgetStyles)
        if (next[key] === requested)
            return
        next[key] = requested
        root.editGroup({ desktopWidgetStyles: next })
    }

    function defaultDesktopWidgetFreePlacements(): var {
        return {
            clock: { x: 0.03, y: 0.08, size: 1.0 },
            context: { x: 0.03, y: 0.46, size: 1.0 },
            system: { x: 0.97, y: 0.62, size: 1.0 },
            vela: { x: 0.51, y: 0.19, size: 1.0 },
            calendar: { x: 0.96, y: 0.12, size: 1.0 },
            weather: { x: 0.96, y: 0.38, size: 1.0 },
            timer: { x: 0.5, y: 0.63, size: 1.0 }
        }
    }

    function sanitizeDesktopWidgetFreePlacements(value): var {
        const defaults = root.defaultDesktopWidgetFreePlacements()
        const input = value && typeof value === "object" && !Array.isArray(value) ? value : {}
        const result = {}
        for (const id of Object.keys(defaults)) {
            const item = input[id] && typeof input[id] === "object" ? input[id] : {}
            result[id] = {
                x: root.clampNumber(item.x, 0, 1, defaults[id].x),
                y: root.clampNumber(item.y, 0, 1, defaults[id].y),
                size: root.clampNumber(item.size, 0.65, 1.4, defaults[id].size)
            }
        }
        return result
    }

    function sanitizeDesktopWidgetFreeLayouts(value): var {
        const input = value && typeof value === "object" && !Array.isArray(value) ? value : {}
        const result = {}
        let count = 0
        for (const monitor of Object.keys(input)) {
            if (!/^[a-zA-Z0-9_.:-]{1,80}$/.test(monitor) || ["__proto__", "prototype", "constructor"].includes(monitor) || count >= 8)
                continue
            result[monitor] = root.sanitizeDesktopWidgetFreePlacements(input[monitor])
            count++
        }
        return result
    }

    function desktopWidgetPlacement(monitor, widgetId, initial): var {
        const name = String(monitor ?? "default")
        const id = String(widgetId ?? "")
        const defaults = root.defaultDesktopWidgetFreePlacements()
        if (!Object.prototype.hasOwnProperty.call(defaults, id))
            return null
        const placements = root.desktopWidgetFreeLayouts[name]
        return placements?.[id] ?? initial?.[id] ?? defaults[id]
    }

    function setDesktopWidgetPlacement(monitor, widgetId, x, y, size, initial): void {
        const name = String(monitor ?? "default")
        const id = String(widgetId ?? "")
        if (!/^[a-zA-Z0-9_.:-]{1,80}$/.test(name) || ["__proto__", "prototype", "constructor"].includes(name) || !Object.prototype.hasOwnProperty.call(root.defaultDesktopWidgetFreePlacements(), id))
            return
        const next = Object.assign({}, root.desktopWidgetFreeLayouts)
        if (!Object.prototype.hasOwnProperty.call(next, name) && Object.keys(next).length >= 8)
            return
        const data = root.sanitizeDesktopWidgetFreePlacements(next[name] ?? initial)
        data[id] = {
            x: root.clampNumber(x, 0, 1, data[id].x),
            y: root.clampNumber(y, 0, 1, data[id].y),
            size: root.clampNumber(size, 0.65, 1.4, data[id].size)
        }
        next[name] = data
        root.editGroup({ desktopWidgetFreeLayouts: next })
    }

    function resetDesktopWidgetFreeLayout(monitor): void {
        const name = String(monitor ?? "default")
        const next = Object.assign({}, root.desktopWidgetFreeLayouts)
        if (!Object.prototype.hasOwnProperty.call(next, name))
            return
        delete next[name]
        root.editGroup({ desktopWidgetFreeLayouts: next })
    }

    function sanitizeDesktopWidgetZone(value, used): var {
        const validIds = ["clock", "context", "system", "vela", "calendar", "weather", "timer"]
        const input = Array.isArray(value) ? value : []
        const result = []
        for (let i = 0; i < input.length && result.length < validIds.length; ++i) {
            const id = String(input[i] ?? "").trim()
            if (validIds.includes(id) && !used.includes(id)) {
                result.push(id)
                used.push(id)
            }
        }
        return result
    }

    function sanitizeDesktopWidgetComposition(value): var {
        const defaults = root.defaultDesktopWidgetComposition()
        if (!value || typeof value !== "object")
            return { primary: defaults.primary.slice(), secondary: defaults.secondary.slice() }

        const used = []
        const primary = root.sanitizeDesktopWidgetZone(value.primary, used)
        const secondary = root.sanitizeDesktopWidgetZone(value.secondary, used)

        for (let i = 0; i < defaults.primary.length; ++i) {
            const id = defaults.primary[i]
            if (!used.includes(id)) {
                primary.push(id)
                used.push(id)
            }
        }
        for (let i = 0; i < defaults.secondary.length; ++i) {
            const id = defaults.secondary[i]
            if (!used.includes(id)) {
                secondary.push(id)
                used.push(id)
            }
        }

        return { primary: primary, secondary: secondary }
    }

    function defaultStyle(): var {
        return {
            interfaceFont: "",
            frostedWallpaper: false,
            liquidGlass: false,
            glassBlur: 0.56,
            glassTint: 0.44,
            glassDepth: 0.64,
            glassGloss: 0.7,
            glassGrain: 0.28,
            glassFinish: "clear",
            glassOpacity: 1.0,
            borderStrength: 1.0,
            radiusScale: 1.0,
            densityScale: 1.0,
            motionScale: 0.92,
            motionAmount: 1.0,
            motionSpring: 1.0,
            motionInertia: 0.5,
            settingsTransition: "desktop",
            accentStrength: 1.0,
            sheenEnabled: true,
            dockHoverScale: 1.04,
            contextIslandScale: 1.0,
            contextIslandDetail: true,
            contextIslandIndicators: true,
            notificationScale: 1.0,
            notificationCompact: false,
            notificationBodyLines: 4
        }
    }

    function clampNumber(value, minimum, maximum, fallback): real {
        const number = Number(value)
        if (isNaN(number))
            return fallback
        return Math.max(minimum, Math.min(maximum, number))
    }

    function sanitizeMediaOverlayPosition(value): string {
        const requested = String(value ?? "").trim().toLowerCase()
        const allowed = ["top-left", "top-right", "bottom-left", "bottom-right"]
        return allowed.includes(requested) ? requested : "bottom-right"
    }

    function sanitizeMediaOverlayGamingAutoHideSeconds(value): int {
        const requested = Math.round(Number(value))
        const allowed = [0, 4, 8, 15]
        return allowed.includes(requested) ? requested : 8
    }

    function sanitizeWidgetLyricMode(value): string {
        return ["flow", "focus", "karaoke"].includes(value) ? value : "flow"
    }

    function sanitizeLyricEffectMode(value): string {
        const requested = String(value ?? "").toLowerCase()
        return ["off", "gentle", "expressive"].includes(requested) ? requested : "gentle"
    }

    function sanitizeMaterialOverrides(value): var {
        const roles = ["primary", "on_primary", "primary_container", "on_primary_container", "secondary", "on_secondary", "secondary_container", "on_secondary_container", "tertiary", "on_tertiary", "tertiary_container", "on_tertiary_container", "error", "on_error", "error_container", "on_error_container", "background", "on_background", "surface", "on_surface", "surface_variant", "on_surface_variant", "surface_dim", "surface_bright", "surface_container_lowest", "surface_container_low", "surface_container", "surface_container_high", "surface_container_highest", "outline", "outline_variant", "inverse_surface", "inverse_on_surface", "inverse_primary", "scrim", "shadow", "surface_tint", "primary_fixed", "primary_fixed_dim", "on_primary_fixed", "on_primary_fixed_variant", "secondary_fixed", "secondary_fixed_dim", "on_secondary_fixed", "on_secondary_fixed_variant", "tertiary_fixed", "tertiary_fixed_dim", "on_tertiary_fixed", "on_tertiary_fixed_variant"]
        const result = {}
        if (!value || typeof value !== "object" || Array.isArray(value)) return result
        for (const role of roles) {
            const color = String(value[role] ?? "")
            if (/^#[0-9a-fA-F]{6}$/.test(color)) result[role] = color.toLowerCase()
        }
        return result
    }
    function sanitizeStyle(value): var {
        const input = value && typeof value === "object" ? value : {}
        return {
            interfaceFont: typeof input.interfaceFont === "string" ? input.interfaceFont.slice(0, 4096) : "",
            liquidGlass: input.liquidGlass === true,
            glassFinish: ["prism", "satin", "grain"].includes(input.glassFinish) ? input.glassFinish : "clear",
            glassBlur: root.clampNumber(input.glassBlur, 0, 1, 0.56),
            glassTint: root.clampNumber(input.glassTint, 0.2, 0.88, 0.44),
            glassDepth: root.clampNumber(input.glassDepth, 0, 1, 0.64),
            glassGloss: root.clampNumber(input.glassGloss, 0, 1, 0.7),
            glassGrain: root.clampNumber(input.glassGrain, 0, 1, 0.28),
            frostedWallpaper: input.frostedWallpaper === true,
            glassOpacity: root.clampNumber(input.glassOpacity, 0.55, 1.0, 1.0),
            borderStrength: root.clampNumber(input.borderStrength, 0.45, 1.5, 1.0),
            radiusScale: root.clampNumber(input.radiusScale, 0.7, 1.4, 1.0),
            densityScale: root.clampNumber(input.densityScale, 0.82, 1.18, 1.0),
            motionScale: root.clampNumber(input.motionScale, 0.0, 1.4, 0.92),
            motionAmount: root.clampNumber(input.motionAmount, 0.0, 1.0, 1.0),
            motionSpring: root.clampNumber(input.motionSpring, 0.65, 1.35, 1.0),
            motionInertia: root.clampNumber(input.motionInertia, 0.0, 1.0, 0.5),
            settingsTransition: ["wallpaper", "off"].includes(input.settingsTransition) ? input.settingsTransition : "desktop",
            accentStrength: root.clampNumber(input.accentStrength, 0.45, 1.5, 1.0),
            sheenEnabled: input.sheenEnabled === undefined ? true : Boolean(input.sheenEnabled),
            dockHoverScale: root.clampNumber(input.dockHoverScale, 1.0, 1.12, 1.04),
            contextIslandScale: root.clampNumber(input.contextIslandScale, 0.8, 1.25, 1.0),
            contextIslandDetail: input.contextIslandDetail === undefined ? true : Boolean(input.contextIslandDetail),
            contextIslandIndicators: input.contextIslandIndicators === undefined ? true : Boolean(input.contextIslandIndicators),
            notificationScale: root.clampNumber(input.notificationScale, 0.85, 1.15, 1.0),
            notificationCompact: input.notificationCompact === undefined ? false : Boolean(input.notificationCompact),
            notificationBodyLines: Math.round(root.clampNumber(input.notificationBodyLines, 1, 6, 4)),
            materialOverrides: root.sanitizeMaterialOverrides(input.materialOverrides)
        }
    }

    function sanitizeWallpaperPaths(value): var {
        if (!Array.isArray(value))
            return []
        const seen = new Set()
        const result = []
        for (const item of value) {
            const path = String(item ?? "").trim()
            if (!path.startsWith("/") || path.length > 4096 || seen.has(path))
                continue
            seen.add(path)
            result.push(path)
            if (result.length >= 256)
                break
        }
        return result
    }

    function sanitizeWallpaperCollections(value): var {
        if (!Array.isArray(value))
            return []
        const result = []
        const used = new Set()
        for (const item of value) {
            if (!item || typeof item !== "object")
                continue
            const path = String(item.path ?? "").trim()
            const name = String(item.name ?? "").trim().slice(0, 48)
            if (!path.startsWith("/") || path.length > 4096 || !name.length || used.has(path))
                continue
            result.push({ name: name, path: path })
            used.add(path)
            if (result.length >= 24)
                break
        }
        return result
    }

    // Only migrate retired files inside the bundled collection. Personal
    // SVGs and external directories must survive a shell update unchanged.
    function restoredWallpaper(value): string {
        const path = String(value ?? "")
        const prefix = ValoraPaths.bundledWallpaperDirectory + "/"
        if (!path.startsWith(prefix))
            return path
        const local = path.slice(prefix.length)
        if (/^(01-nocturne|02-cedar|03-solstice)\.svg$/.test(local)
                || /^(anime|abstract)\/[0-9]{2}-[a-z0-9-]+\.svg$/.test(local))
            return ValoraPaths.defaultWallpaperPath
        return path
    }

    function sanitizeWallpaperMonitors(value): var {
        const result = {}
        if (!value || typeof value !== "object" || Array.isArray(value))
            return result
        for (const name of Object.keys(value).slice(0, 16)) {
            const path = String(value[name] ?? "")
            if (name.length > 0 && name.length < 128 && !["__proto__", "constructor", "prototype"].includes(name)
                    && path.startsWith("/") && path.length <= 4096)
                result[name] = root.restoredWallpaper(path)
        }
        return result
    }

    function sanitizeWallpaperPalette(value): var {
        const result = { dark: {}, light: {} }
        const roles = [
            "primary", "on_primary", "primary_container", "on_primary_container",
"primary_fixed", "primary_fixed_dim", "on_primary_fixed", "on_primary_fixed_variant",
"secondary_fixed", "secondary_fixed_dim", "on_secondary_fixed", "on_secondary_fixed_variant",
"tertiary_fixed", "tertiary_fixed_dim", "on_tertiary_fixed", "on_tertiary_fixed_variant",
            "secondary", "on_secondary", "secondary_container", "on_secondary_container",
            "tertiary", "on_tertiary", "tertiary_container", "on_tertiary_container",
            "error", "on_error", "error_container", "on_error_container",
            "background", "on_background", "surface", "on_surface",
            "surface_variant", "on_surface_variant", "surface_dim", "surface_bright",
            "surface_container_lowest", "surface_container_low", "surface_container",
            "surface_container_high", "surface_container_highest",
            "outline", "outline_variant", "inverse_surface", "inverse_on_surface",
            "inverse_primary", "scrim", "shadow", "surface_tint"
        ]
        if (!value || typeof value !== "object" || Array.isArray(value))
            return result
        for (const mode of ["dark", "light"]) {
            const source = value[mode]
            if (!source || typeof source !== "object" || Array.isArray(source))
                continue
            for (const role of roles) {
                const color = String(source[role] ?? "")
                if (/^#[0-9a-fA-F]{6}$/.test(color))
                    result[mode][role] = color.toLowerCase()
            }
        }
        return result
    }

    function wallpaperPathForScreen(screenName): string {
        const key = String(screenName ?? "")
        const saved = root.wallpaperMonitors
        return saved && Object.prototype.hasOwnProperty.call(saved, key)
            ? String(saved[key]) : root.wallpaperPath
    }

    function setWallpaperForScreen(screenName, path): void {
        const key = String(screenName ?? "")
        const file = String(path ?? "")
        if (!key.length || key.length >= 128 || !file.startsWith("/")
                || ["__proto__", "constructor", "prototype"].includes(key))
            return
        const next = Object.assign({}, root.sanitizeWallpaperMonitors(root.wallpaperMonitors))
        next[key] = file
        root.wallpaperMonitors = next
    }

    function snapshot(): var {
        return {
            schemaVersion: root.schemaVersion,
            wallpaper: {
                path: root.wallpaperPath,
                directory: root.wallpaperDirectory,
                preview: root.wallpaperPreview,
                columns: root.wallpaperColumns,
                changeInterval: root.wallpaperChangeInterval,
                favorites: root.sanitizeWallpaperPaths(root.wallpaperFavorites),
                collections: root.sanitizeWallpaperCollections(root.wallpaperCollections),
                monitors: root.sanitizeWallpaperMonitors(root.wallpaperMonitors),
                autoSource: root.wallpaperAutoSource,
                paletteProvider: root.wallpaperPaletteProvider,
                adaptiveTheme: root.wallpaperAdaptiveTheme,
                adaptivePalette: root.sanitizeWallpaperPalette(root.wallpaperAdaptivePalette),
                flowColorA: root.wallpaperFlowColorA,
                flowColorB: root.wallpaperFlowColorB,
                hideWhenFullscreen: root.wallpaperHideWhenFullscreen,
                pickerStyle: root.wallpaperPickerStyle,
                transitionStrength: root.wallpaperTransitionStrength,
                transitionDuration: root.wallpaperTransitionDuration,
                transitionMode: root.wallpaperTransitionMode,
                transitionEffect: root.wallpaperTransitionEffect,
                dim: root.wallpaperDim,
                lockStyle: root.lockStyle,
                lockPrivate: root.lockPrivate,
                lockDim: root.lockWallpaperDim,
                lockCompositions: LockComposition.sanitize(root.lockOutputCompositions)
            },
            overview: {
                workspaceCount: root.overviewWorkspaceCount,
                columns: root.overviewColumns
            },
            dock: {
                enabled: root.dockEnabled,
                autoHide: root.dockAutoHide,
                pinned: root.dockPinned,
                exclusiveZone: root.dockExclusiveZone,
                height: root.dockHeight,
                iconSize: root.dockIconSize,
                bottomMargin: root.dockBottomMargin,
                pinnedApps: root.dockPinnedApps
            },
            bar: {
                bottom: root.barBottom,
                vertical: root.barVertical,
                right: root.barRight,
                autoHide: root.barAutoHide,
                autoHidePushWindows: root.barAutoHidePushWindows,
                showOnSuper: root.barShowOnSuper,
                showOnSuperDelay: root.barShowOnSuperDelay,
                screenList: root.barScreenList,
                showDate: root.barShowDate,
                outputModules: root.sanitizeBarOutputLayouts(root.barOutputLayouts),
                modules: root.sanitizeBarModuleLayout(root.barModuleLayout),
                verticalModules: root.sanitizeVerticalBarModuleLayout(root.barVerticalModuleLayout),
                stylePreset: root.barStylePreset,
                surfaceStyle: root.barSurfaceStyle,
                groupStyle: root.barGroupStyle,
                showBackground: root.barShowBackground,
                keepLayout: root.barKeepLayout,
                winter: root.barWinter,
                canvasPainter: root.barCanvasPainter,
                snow: root.barSnow,
                lights: root.barLights,
                newYearIntro: root.barNewYearIntro,
                shadow: root.barShadow,
                chromaticFlow: root.barChromaticFlow,
                chromaticIntensity: root.barChromaticIntensity,
                chromaticSeconds: root.barChromaticSeconds,
                dividerStyle: root.barDividerStyle,
                dividerSpacing: root.barDividerSpacing,
                height: root.barHeight,
                radius: root.barRadius,
                opacity: root.barOpacity,
                edgeMargin: root.barEdgeMargin,
                moduleSpacing: root.barModuleSpacing,
                horizontalPadding: root.barHorizontalPadding,
                workspaceCount: root.barWorkspaceCount,
                workspaceStyle: root.barWorkspaceStyle,
                clock24Hour: root.barClock24Hour,
                clockShowSeconds: root.barClockShowSeconds,
                clockDateFormat: root.barClockDateFormat
            },
            frame: {
                enabled: root.frameEnabled,
                thickness: root.frameThickness,
                color: root.frameColor,
                barSideVisible: root.frameBarSideVisible
            },
            corners: {
                roundingMode: root.screenRoundingMode,
                radius: root.screenCornerRadius,
                deadPixelWorkaround: root.deadPixelWorkaround,
                enabled: root.hotCornersEnabled,
                valueScroll: root.hotCornerValueScroll,
                clickless: root.hotCornerClickless,
                regionWidth: root.hotCornerRegionWidth,
                regionHeight: root.hotCornerRegionHeight,
                bottomLeftAction: root.hotCornerBottomLeftAction,
                bottomRightAction: root.hotCornerBottomRightAction,
                visualize: root.hotCornerVisualize,
                clicklessEnd: root.hotCornerClicklessEnd,
                verticalOffset: root.hotCornerVerticalOffset
            },
            osk: {
                pinned: root.oskPinned,
                layout: root.oskLayout
            },
            launcher: {
                width: root.launcherWidth,
                results: root.launcherResults,
                pinned: root.launcherPinned
            },
            settings: { pins: root.settingsPins },
            screenshot: {
                notify: root.captureNotification,
                save: root.captureSave
            },
            idle: {
                media: root.awakeDuringMedia,
                recording: root.awakeDuringRecording
            },
            weather: {
                enabled: root.weatherEnabled,
                location: root.weatherLocation,
                unit: root.weatherUnit,
                minutes: root.weatherMinutes
            },
            wellbeing: {
                trackFocusTime: root.trackFocusTime
            },
            feedback: {
                enabled: root.uiSounds,
                volume: root.uiSoundVolume
            },
            osd: {
                timeout: root.osdTimeout
            },
            display: {
                colorTemperature: root.colorTemperature,
                nightEnabled: root.nightLightEnabled,
                nightAutomatic: root.nightLightAutomatic
            },
            audio: { customProfile: AudioProfile.sanitize(root.audioCustomProfile) },
            apps: {
                transparency: AppTransparency.sanitize(root.appTransparency),
                network: root.networkCommand,
                networkEthernet: root.networkEthernetCommand,
                bluetooth: root.bluetoothCommand,
                taskManager: root.taskManagerCommand,
                changePassword: root.changePasswordCommand
            },
            profile: {
                displayName: root.profileDisplayName,
                avatarPath: root.profileAvatarPath
            },
            quickControls: {
                showBrightness: root.quickSliderBrightness,
                showVolume: root.quickSliderVolume,
                showMic: root.quickSliderMic,
                tiles: root.sanitizeQuickControlTiles(root.quickControlTiles)
            },
            desktopWidgets: {
                enabled: root.desktopWidgetsEnabled,
                showClock: root.desktopWidgetClock,
                showContext: root.desktopWidgetContext,
                showSystem: root.desktopWidgetSystem,
                showVela: root.desktopWidgetVela,
                showCalendar: root.desktopWidgetCalendar,
                showWeather: root.desktopWidgetWeather,
                showTimer: root.desktopWidgetTimer,
                composition: root.sanitizeDesktopWidgetComposition(root.desktopWidgetComposition),
                freeLayouts: root.sanitizeDesktopWidgetFreeLayouts(root.desktopWidgetFreeLayouts),
                styles: root.sanitizeDesktopWidgetStyles(root.desktopWidgetStyles),
                compact: root.desktopWidgetsCompact,
                layout: root.desktopWidgetsLayout,
                scale: root.desktopWidgetsScale,
                opacity: root.desktopWidgetsOpacity
            },
            features: {
                contextIsland: root.contextIslandEnabled,
                mediaOverlay: root.mediaOverlayEnabled,
                onlineLyrics: root.onlineLyrics,
                mediaOverlayPosition: root.sanitizeMediaOverlayPosition(root.mediaOverlayPosition),
                mediaOverlayGamingPosition: root.sanitizeMediaOverlayPosition(root.mediaOverlayGamingPosition),
                mediaOverlayGamingAutoHideSeconds: root.sanitizeMediaOverlayGamingAutoHideSeconds(root.mediaOverlayGamingAutoHideSeconds),
                widgetLyricMode: root.sanitizeWidgetLyricMode(root.widgetLyricMode),
                lyricEffectMode: root.sanitizeLyricEffectMode(root.lyricEffectMode),
                integrationMode: root.integrationMode,
                cursorTheme: root.cursorTheme,
                cursorSize: root.cursorSize,
                themePreset: root.themePreset
            },
            keybinds: root.sanitizeKeybinds(root.keybinds),
            animations: root.sanitizeAnimations(root.animations),
            style: root.sanitizeStyle(root.style)
        }
    }

    function assignIfPresent(object, key, setter): void {
        if (object && Object.prototype.hasOwnProperty.call(object, key))
            setter(object[key])
    }

    function hyprlandSignature(): string {
        return JSON.stringify({
            keybinds: root.sanitizeKeybinds(root.keybinds),
            animations: root.sanitizeAnimations(root.animations)
        })
    }

    function applyDocument(document): void {
        root.loading = true

        const wallpaper = document?.wallpaper ?? {}
        const overview = document?.overview ?? {}
        const dock = document?.dock ?? {}
        const bar = document?.bar ?? {}
        const frame = document?.frame ?? {}
        const corners = document?.corners ?? {}
        const osk = document?.osk ?? {}
        const osd = document?.osd ?? {}
        const display = document?.display ?? {}
        const apps = document?.apps ?? {}
        const profile = document?.profile ?? {}
        const quickControls = document?.quickControls ?? {}
        const desktopWidgets = document?.desktopWidgets ?? {}
        const features = document?.features ?? {}
        const keybinds = document?.keybinds ?? root.defaultKeybinds()
        const animations = document?.animations ?? root.defaultAnimations()
        const style = document?.style ?? root.defaultStyle()

        root.assignIfPresent(wallpaper, "path", value => root.wallpaperPath = root.restoredWallpaper(value))
        root.assignIfPresent(wallpaper, "directory", value => root.wallpaperDirectory = String(value ?? ""))
        root.assignIfPresent(wallpaper, "preview", value => root.wallpaperPreview = Boolean(value))
        root.assignIfPresent(wallpaper, "columns", value => root.wallpaperColumns = Math.max(2, Math.min(8, Number(value) || 4)))
        root.assignIfPresent(wallpaper, "changeInterval", value => root.wallpaperChangeInterval = Math.max(0, Math.min(86400000, Number(value) || 0)))
        root.assignIfPresent(wallpaper, "favorites", value => root.wallpaperFavorites = root.sanitizeWallpaperPaths(value))
        root.assignIfPresent(wallpaper, "collections", value => root.wallpaperCollections = root.sanitizeWallpaperCollections(value))
        root.assignIfPresent(wallpaper, "monitors", value => root.wallpaperMonitors = root.sanitizeWallpaperMonitors(value))
        root.assignIfPresent(wallpaper, "autoSource", value => root.wallpaperAutoSource = value === "favorites" ? "favorites" : "folder")
        root.assignIfPresent(wallpaper, "paletteProvider", value => root.wallpaperPaletteProvider = "matugen")
        root.assignIfPresent(wallpaper, "adaptiveTheme", value => root.wallpaperAdaptiveTheme = Boolean(value))
        root.assignIfPresent(wallpaper, "adaptivePalette", value => root.wallpaperAdaptivePalette = root.sanitizeWallpaperPalette(value))
        root.assignIfPresent(wallpaper, "adaptiveColor", value => {
            const hex = String(value ?? "")
            root.wallpaperAdaptiveColor = /^#[0-9a-fA-F]{6}$/.test(hex) ? hex : "#94b5e5"
        })
        root.assignIfPresent(wallpaper, "flowColorA", value => {
            const color = String(value ?? "")
            root.wallpaperFlowColorA = /^#[0-9a-fA-F]{6}$/.test(color) ? color : "#9067b3"
        })
        root.assignIfPresent(wallpaper, "flowColorB", value => {
            const color = String(value ?? "")
            root.wallpaperFlowColorB = /^#[0-9a-fA-F]{6}$/.test(color) ? color : "#ca7e67"
        })
        root.assignIfPresent(wallpaper, "hideWhenFullscreen", value => root.wallpaperHideWhenFullscreen = Boolean(value))
        root.assignIfPresent(wallpaper, "transitionDuration", value => root.wallpaperTransitionDuration = Math.max(0, Math.min(3000, Number.isFinite(Number(value)) ? Number(value) : 650)))
        root.assignIfPresent(wallpaper, "pickerStyle", value => root.wallpaperPickerStyle = ["classic", "grid", "gallery"].includes(value) ? value : "classic")
        root.assignIfPresent(wallpaper, "transitionStrength", value => root.wallpaperTransitionStrength = root.clampNumber(value, 0, 1, 0.65))
        root.assignIfPresent(wallpaper, "transitionMode", value => root.wallpaperTransitionMode = value === "custom" ? "custom" : "random")
        root.assignIfPresent(wallpaper, "transitionEffect", value => {
            const effect = String(value ?? "fade")
            root.wallpaperTransitionEffect = root.wallpaperEffects.includes(effect) ? effect : "fade"
        })
        root.assignIfPresent(wallpaper, "dim", value => root.wallpaperDim = Math.max(0, Math.min(0.8, Number(value) || 0)))
        root.assignIfPresent(wallpaper, "lockStyle", value => root.lockStyle =
            ["cinematic", "minimal"].includes(value) ? value : "dashboard")
        root.assignIfPresent(wallpaper, "lockPrivate", value => root.lockPrivate = Boolean(value))
        root.assignIfPresent(wallpaper, "lockDim", value => root.lockWallpaperDim = Math.max(0, Math.min(0.9, Number(value) || 0)))
        // Old profiles keep their global lock style and receive an empty override map.
        root.lockOutputCompositions = LockComposition.sanitize(wallpaper.lockCompositions)

        root.assignIfPresent(overview, "workspaceCount", value => root.overviewWorkspaceCount = Math.max(2, Math.min(12, Number(value) || 6)))
        root.assignIfPresent(overview, "columns", value => root.overviewColumns = Math.max(1, Math.min(4, Number(value) || 3)))

        root.assignIfPresent(dock, "enabled", value => root.dockEnabled = Boolean(value))
        root.assignIfPresent(dock, "autoHide", value => root.dockAutoHide = Boolean(value))
        root.assignIfPresent(dock, "pinned", value => root.dockPinned = Boolean(value))
        root.assignIfPresent(dock, "exclusiveZone", value => root.dockExclusiveZone = Boolean(value))
        root.assignIfPresent(dock, "height", value => root.dockHeight = Math.max(48, Math.min(120, Number(value) || 68)))
        root.assignIfPresent(dock, "iconSize", value => root.dockIconSize = Math.max(26, Math.min(72, Number(value) || 42)))
        root.assignIfPresent(dock, "bottomMargin", value => root.dockBottomMargin = Math.max(0, Math.min(40, Number(value) || 0)))
        root.assignIfPresent(dock, "pinnedApps", value => root.dockPinnedApps = Array.isArray(value) ? value.map(item => String(item)) : [])

        root.assignIfPresent(bar, "bottom", value => root.barBottom = Boolean(value))
        root.assignIfPresent(bar, "vertical", value => root.barVertical = Boolean(value))
        root.assignIfPresent(bar, "right", value => root.barRight = Boolean(value))
        root.assignIfPresent(bar, "autoHide", value => root.barAutoHide = Boolean(value))
        root.assignIfPresent(bar, "autoHidePushWindows", value => root.barAutoHidePushWindows = Boolean(value))
        root.assignIfPresent(bar, "showOnSuper", value => root.barShowOnSuper = Boolean(value))
        root.assignIfPresent(bar, "showOnSuperDelay", value => root.barShowOnSuperDelay = Math.round(root.clampNumber(value, 0, 2000, 140)))
        root.assignIfPresent(bar, "screenList", value => root.barScreenList = Array.isArray(value) ? value.map(item => String(item)) : [])
        root.assignIfPresent(bar, "showDate", value => root.barShowDate = Boolean(value))
        root.barOutputLayouts = root.sanitizeBarOutputLayouts(bar.outputModules)
        root.assignIfPresent(bar, "modules", value => root.barModuleLayout = root.sanitizeBarModuleLayout(value))
        root.assignIfPresent(bar, "verticalModules", value => root.barVerticalModuleLayout = root.sanitizeVerticalBarModuleLayout(value))
        root.assignIfPresent(bar, "stylePreset", value => {
            const requested = String(value ?? "floating")
            root.barStylePreset = ["nocturne", "ether", "nova", "minimal", "silk", "eclipse", "prism", "mosaic", "classic", "floating", "cinematic", "halo", "orbit", "ribbon", "ink", "islands", "compact", "panel", "pill", "flat", "custom"].includes(requested) ? requested : "floating"
        })
        root.assignIfPresent(bar, "surfaceStyle", value => {
            const requested = String(value ?? "float")
            root.barSurfaceStyle = ["hug", "float", "islands", "panel"].includes(requested) ? requested : "float"
        })
        root.assignIfPresent(bar, "groupStyle", value => {
            const requested = String(value ?? "pills")
            root.barGroupStyle = ["transparent", "pills", "separated", "segmented"].includes(requested) ? requested : "pills"
        })
        root.assignIfPresent(bar, "showBackground", value => root.barShowBackground = Boolean(value))
        root.assignIfPresent(bar, "keepLayout", value => root.barKeepLayout = value === true)
        root.assignIfPresent(bar, "winter", value => root.barWinter = value === true)
        root.assignIfPresent(bar, "canvasPainter", value => root.barCanvasPainter = value === true)
        root.assignIfPresent(bar, "snow", value => root.barSnow = value === true)
        root.assignIfPresent(bar, "lights", value => root.barLights = value === true)
        root.assignIfPresent(bar, "newYearIntro", value => root.barNewYearIntro = value === true)
        root.assignIfPresent(bar, "shadow", value => root.barShadow = Boolean(value))
        root.assignIfPresent(bar, "chromaticFlow", value => root.barChromaticFlow = Boolean(value))
        root.assignIfPresent(bar, "chromaticIntensity", value =>
            root.barChromaticIntensity = root.clampNumber(value, 0.05, 0.45, 0.20))
        root.assignIfPresent(bar, "chromaticSeconds", value =>
            root.barChromaticSeconds = Math.max(12, Math.min(60, Math.round(Number(value) || 28))))
        root.assignIfPresent(bar, "dividerStyle", value => {
            const requested = String(value ?? "line")
            root.barDividerStyle = ["line", "dot", "space"].includes(requested) ? requested : "line"
        })
        root.assignIfPresent(bar, "dividerSpacing", value => root.barDividerSpacing = Math.round(root.clampNumber(value, 4, 48, 20)))
        root.assignIfPresent(bar, "height", value => root.barHeight = Math.round(root.clampNumber(value, 34, 58, 44)))
        root.assignIfPresent(bar, "radius", value => root.barRadius = Math.round(root.clampNumber(value, 0, 30, 18)))
        root.assignIfPresent(bar, "opacity", value => root.barOpacity = root.clampNumber(value, 0.35, 1.0, 0.94))
        root.assignIfPresent(bar, "edgeMargin", value => root.barEdgeMargin = Math.round(root.clampNumber(value, 0, 48, 16)))
        root.assignIfPresent(bar, "moduleSpacing", value => root.barModuleSpacing = Math.round(root.clampNumber(value, 0, 20, 5)))
        root.assignIfPresent(bar, "horizontalPadding", value => root.barHorizontalPadding = Math.round(root.clampNumber(value, 2, 24, 8)))
        root.assignIfPresent(bar, "workspaceCount", value => root.barWorkspaceCount = Math.round(root.clampNumber(value, 2, 10, 6)))
        root.assignIfPresent(bar, "workspaceStyle", value => {
            const requested = String(value ?? "numbers")
            root.barWorkspaceStyle = ["numbers", "dots", "minimal"].includes(requested) ? requested : "numbers"
        })
        root.assignIfPresent(bar, "clock24Hour", value => root.barClock24Hour = Boolean(value))
        root.assignIfPresent(bar, "clockShowSeconds", value => root.barClockShowSeconds = Boolean(value))
        root.assignIfPresent(bar, "clockDateFormat", value => {
            const requested = String(value ?? "short")
            root.barClockDateFormat = ["short", "compact", "numeric"].includes(requested) ? requested : "short"
        })

        root.assignIfPresent(frame, "enabled", value => root.frameEnabled = Boolean(value))
        root.assignIfPresent(frame, "thickness", value => root.frameThickness = Math.max(1, Math.min(24, Number(value) || 4)))
        root.assignIfPresent(frame, "color", value => root.frameColor = String(value || "#000000"))
        root.assignIfPresent(frame, "barSideVisible", value => root.frameBarSideVisible = Boolean(value))

        root.assignIfPresent(corners, "roundingMode", value => root.screenRoundingMode = Math.max(0, Math.min(2, Number(value) || 0)))
        root.assignIfPresent(corners, "radius", value => root.screenCornerRadius = Math.max(6, Math.min(96, Number(value) || 22)))
        root.assignIfPresent(corners, "deadPixelWorkaround", value => root.deadPixelWorkaround = Boolean(value))
        root.assignIfPresent(corners, "enabled", value => root.hotCornersEnabled = Boolean(value))
        root.assignIfPresent(corners, "valueScroll", value => root.hotCornerValueScroll = Boolean(value))
        root.assignIfPresent(corners, "clickless", value => root.hotCornerClickless = Boolean(value))
        root.assignIfPresent(corners, "regionWidth", value => root.hotCornerRegionWidth = Math.max(12, Math.min(600, Number(value) || 250)))
        root.assignIfPresent(corners, "regionHeight", value => root.hotCornerRegionHeight = Math.max(2, Math.min(80, Number(value) || 5)))
        root.assignIfPresent(corners, "bottomLeftAction", value => root.hotCornerBottomLeftAction = ["sidebarLeftOpen", "leftSidebar"].includes(value) ? "none" : String(value ?? "none"))
        root.assignIfPresent(corners, "bottomRightAction", value => root.hotCornerBottomRightAction = String(value ?? "sidebarRightOpen"))
        root.assignIfPresent(corners, "visualize", value => root.hotCornerVisualize = Boolean(value))
        root.assignIfPresent(corners, "clicklessEnd", value => root.hotCornerClicklessEnd = Boolean(value))
        root.assignIfPresent(corners, "verticalOffset", value => root.hotCornerVerticalOffset = Math.max(0, Math.min(40, Number(value) || 0)))

        root.assignIfPresent(osk, "pinned", value => root.oskPinned = Boolean(value))
        root.assignIfPresent(osk, "layout", value => root.oskLayout = String(value || "English (US)"))

        root.assignIfPresent(document?.launcher ?? {}, "width", value => root.launcherWidth = Math.round(root.clampNumber(value, 520, 920, 680)))
        root.assignIfPresent(document?.launcher ?? {}, "results", value => root.launcherResults = Math.round(root.clampNumber(value, 3, 12, 8)))
        root.assignIfPresent(document?.launcher ?? {}, "pinned", value => root.launcherPinned = value === true)
        root.assignIfPresent(document?.settings ?? {}, "pins", value => {
            if (Array.isArray(value))
                root.settingsPins = Array.from(new Set(value.filter(id => typeof id === "string" && id.length <= 80)))
        })
        root.assignIfPresent(document?.screenshot ?? {}, "notify", value => root.captureNotification = value === true)
        root.assignIfPresent(document?.screenshot ?? {}, "save", value => root.captureSave = value === true)
        root.assignIfPresent(document?.idle ?? {}, "media", value => root.awakeDuringMedia = value === true)
        root.assignIfPresent(document?.idle ?? {}, "recording", value => root.awakeDuringRecording = value === true)
        root.assignIfPresent(document?.weather ?? {}, "enabled", value => root.weatherEnabled = value === true)
        root.assignIfPresent(document?.weather ?? {}, "location", value => root.weatherLocation = String(value ?? "").trim().slice(0, 100))
        root.assignIfPresent(document?.weather ?? {}, "unit", value => root.weatherUnit = ["celsius", "fahrenheit", "kelvin"].includes(value) ? value : "celsius")
        root.assignIfPresent(document?.weather ?? {}, "minutes", value => root.weatherMinutes = root.clampNumber(value, 15, 180, 30))
        root.assignIfPresent(document?.wellbeing ?? {}, "trackFocusTime", value => root.trackFocusTime = value === true)
        root.assignIfPresent(document?.feedback ?? {}, "enabled", value => root.uiSounds = value === true)
        root.assignIfPresent(document?.feedback ?? {}, "volume", value => root.uiSoundVolume = root.clampNumber(value, 0, 1, 0.42))
        root.assignIfPresent(osd, "timeout", value => root.osdTimeout = Math.max(250, Math.min(10000, Number(value) || 1000)))

        root.assignIfPresent(display, "colorTemperature", value => root.colorTemperature = Math.max(1000, Math.min(10000, Number(value) || 5000)))
        root.assignIfPresent(display, "nightEnabled", value => root.nightLightEnabled = value === true)
        root.assignIfPresent(display, "nightAutomatic", value => root.nightLightAutomatic = Boolean(value))

        root.audioCustomProfile = AudioProfile.sanitize(document?.audio?.customProfile)
        root.appTransparency = AppTransparency.sanitize(apps.transparency)
        root.assignIfPresent(apps, "network", value => root.networkCommand = String(value ?? ""))
        root.assignIfPresent(apps, "networkEthernet", value => root.networkEthernetCommand = String(value ?? ""))
        root.assignIfPresent(apps, "bluetooth", value => root.bluetoothCommand = String(value ?? ""))
        root.assignIfPresent(apps, "taskManager", value => root.taskManagerCommand = String(value ?? ""))
        root.assignIfPresent(apps, "changePassword", value => root.changePasswordCommand = String(value ?? "passwd"))

        root.assignIfPresent(profile, "displayName", value => root.profileDisplayName = String(value ?? ""))
        root.assignIfPresent(profile, "avatarPath", value => root.profileAvatarPath = String(value ?? ""))

        root.assignIfPresent(quickControls, "showBrightness", value => root.quickSliderBrightness = Boolean(value))
        root.assignIfPresent(quickControls, "showVolume", value => root.quickSliderVolume = Boolean(value))
        root.assignIfPresent(quickControls, "showMic", value => root.quickSliderMic = Boolean(value))
        root.assignIfPresent(quickControls, "tiles", value => root.quickControlTiles = root.sanitizeQuickControlTiles(value))

        root.assignIfPresent(desktopWidgets, "enabled", value => root.desktopWidgetsEnabled = Boolean(value))
        root.assignIfPresent(desktopWidgets, "showClock", value => root.desktopWidgetClock = Boolean(value))
        root.assignIfPresent(desktopWidgets, "showContext", value => root.desktopWidgetContext = Boolean(value))
        root.assignIfPresent(desktopWidgets, "showSystem", value => root.desktopWidgetSystem = Boolean(value))
        root.assignIfPresent(desktopWidgets, "showVela", value => root.desktopWidgetVela = Boolean(value))
        root.assignIfPresent(desktopWidgets, "showCalendar", value => root.desktopWidgetCalendar = Boolean(value))
        root.assignIfPresent(desktopWidgets, "showWeather", value => root.desktopWidgetWeather = Boolean(value))
        root.assignIfPresent(desktopWidgets, "showTimer", value => root.desktopWidgetTimer = Boolean(value))
        root.assignIfPresent(desktopWidgets, "composition", value => root.desktopWidgetComposition = root.sanitizeDesktopWidgetComposition(value))
        root.assignIfPresent(desktopWidgets, "freeLayouts", value => root.desktopWidgetFreeLayouts = root.sanitizeDesktopWidgetFreeLayouts(value))
        root.assignIfPresent(desktopWidgets, "styles", value => root.desktopWidgetStyles = root.sanitizeDesktopWidgetStyles(value))
        root.assignIfPresent(desktopWidgets, "compact", value => root.desktopWidgetsCompact = Boolean(value))
        root.assignIfPresent(desktopWidgets, "layout", value => {
            const requested = String(value ?? "balanced")
            root.desktopWidgetsLayout = ["balanced", "left", "right", "free"].indexOf(requested) >= 0 ? requested : "balanced"
        })
        root.assignIfPresent(desktopWidgets, "scale", value => root.desktopWidgetsScale = root.clampNumber(value, 0.75, 1.25, 1.0))
        root.assignIfPresent(desktopWidgets, "opacity", value => root.desktopWidgetsOpacity = root.clampNumber(value, 0.45, 1.0, 0.94))

        root.assignIfPresent(features, "contextIsland", value => root.contextIslandEnabled = Boolean(value))
        root.onlineLyrics = features.onlineLyrics === true
        root.assignIfPresent(features, "mediaOverlay", value => root.mediaOverlayEnabled = Boolean(value))
        root.assignIfPresent(features, "mediaOverlayPosition", value => root.mediaOverlayPosition = root.sanitizeMediaOverlayPosition(value))
        root.assignIfPresent(features, "mediaOverlayGamingPosition", value => root.mediaOverlayGamingPosition = root.sanitizeMediaOverlayPosition(value))
        root.assignIfPresent(features, "mediaOverlayGamingAutoHideSeconds", value => root.mediaOverlayGamingAutoHideSeconds = root.sanitizeMediaOverlayGamingAutoHideSeconds(value))
        root.assignIfPresent(features, "widgetLyricMode", value => root.widgetLyricMode = root.sanitizeWidgetLyricMode(value))
        root.assignIfPresent(features, "lyricEffectMode", value => root.lyricEffectMode = root.sanitizeLyricEffectMode(value))
        root.assignIfPresent(features, "integrationMode", value => root.integrationMode = Boolean(value))
        root.assignIfPresent(features, "cursorTheme", value => root.cursorTheme =
            ["Iris", "Frost", "Ink"].includes(value) ? value : "system")
        root.assignIfPresent(features, "cursorSize", value => root.cursorSize =
            [24, 32, 40, 48].includes(value) ? value : 24)
        root.assignIfPresent(features, "themePreset", value => root.themePreset = String(value || "valora-dark"))

        root.keybinds = root.sanitizeKeybinds(keybinds)
        root.animations = root.sanitizeAnimations(animations)
        root.style = root.sanitizeStyle(style)

        root.loading = false
        root.ready = true
        root.reloaded()
        root.scheduleHyprlandApply()
    }

    function parseAndApply(text: string): void {
        try {
            const parsed = JSON.parse(text)
            if (parsed && typeof parsed === "object" && !Array.isArray(parsed)) {
                root.applyDocument(parsed)
                return
            }
        } catch (error) {
            console.warn("[ValoraConfig] Invalid native config, keeping current values:", error)
        }

        // A partial external edit must not cause us to overwrite the file.
        root.ready = true
        root.scheduleHyprlandApply()
    }

    function scheduleSave(): void {
        if (!root.loading && root.ready && configFile.directoryReady)
            saveTimer.restart()
    }

    function scheduleHyprlandApply(): void {
        if (root.loading || !root.ready)
            return
        const signature = root.hyprlandSignature()
        if (signature === root.lastHyprlandSignature)
            return
        root.lastHyprlandSignature = signature
        root.hyprlandApplyPending = true
        hyprlandApplyTimer.restart()
    }

    // A newer build can add preferences without changing the schema number.
    // Keep unknown sections and fields, never removed entries inside a
    // wallpaper, widget or application map owned by this version.
    function persistedDocument(): var {
        const next = root.snapshot()
        if (!configFile.loaded || root.pendingInitialWrite)
            return next
        let previous
        try {
            previous = JSON.parse(configFile.text())
        } catch (error) {
            return null
        }
        if (!previous || typeof previous !== "object" || Array.isArray(previous))
            return null
        for (const section of Object.keys(previous)) {
            if (["__proto__", "constructor", "prototype"].includes(section)) continue
            const stored = previous[section]
            if (!Object.prototype.hasOwnProperty.call(next, section)) {
                next[section] = stored
                continue
            }
            const group = next[section]
            if (!group || !stored || typeof group !== "object" || typeof stored !== "object"
                    || Array.isArray(group) || Array.isArray(stored)) continue
            for (const key of Object.keys(stored)) {
                if (!["__proto__", "constructor", "prototype"].includes(key)
                        && !Object.prototype.hasOwnProperty.call(group, key))
                    group[key] = stored[key]
            }
        }
        if (Number.isInteger(previous.schemaVersion) && previous.schemaVersion > next.schemaVersion)
            next.schemaVersion = previous.schemaVersion
        return next
    }

    function saveNow(): void {
        if (!configFile.directoryReady) return
        // File notifications from the previous write can arrive between
        // consecutive selections. Never reload over the newer local edit.
        if (root.writing) {
            saveTimer.restart()
            return
        }
        saveTimer.stop()
        reloadTimer.stop()
        const document = root.persistedDocument()
        if (!document) {
            console.warn("[ValoraConfig] Skipping write over an incomplete profile")
            return
        }
        const text = JSON.stringify(document, null, 2) + "\n"
        if (!root.pendingInitialWrite && configFile.loaded && configFile.text() === text)
            return
        root.writing = true
        configFile.setText(text)
    }

    onWallpaperPathChanged: scheduleSave()
    onWallpaperDirectoryChanged: scheduleSave()
    onWallpaperPreviewChanged: scheduleSave()
    onWallpaperColumnsChanged: scheduleSave()
    onWallpaperChangeIntervalChanged: scheduleSave()
    onWallpaperFavoritesChanged: scheduleSave()
    onWallpaperCollectionsChanged: scheduleSave()
    onWallpaperMonitorsChanged: scheduleSave()
    onWallpaperAutoSourceChanged: scheduleSave()
    onWallpaperPaletteProviderChanged: scheduleSave()
    onWallpaperAdaptiveThemeChanged: scheduleSave()
    onWallpaperAdaptivePaletteChanged: scheduleSave()
    onWallpaperFlowColorAChanged: scheduleSave()
    onWallpaperFlowColorBChanged: scheduleSave()
    onWallpaperHideWhenFullscreenChanged: scheduleSave()
    onWallpaperPickerStyleChanged: scheduleSave()
    onWallpaperTransitionStrengthChanged: scheduleSave()
    onWallpaperTransitionDurationChanged: scheduleSave()
    onWallpaperTransitionModeChanged: scheduleSave()
    onWallpaperTransitionEffectChanged: scheduleSave()
    onWallpaperDimChanged: scheduleSave()
    onLockStyleChanged: scheduleSave()
    onLockPrivateChanged: scheduleSave()
    onLockWallpaperDimChanged: scheduleSave()
    onLockOutputCompositionsChanged: scheduleSave()
    onOverviewWorkspaceCountChanged: scheduleSave()
    onOverviewColumnsChanged: scheduleSave()
    onDockEnabledChanged: scheduleSave()
    onDockAutoHideChanged: scheduleSave()
    onDockPinnedChanged: scheduleSave()
    onDockExclusiveZoneChanged: scheduleSave()
    onDockHeightChanged: scheduleSave()
    onDockIconSizeChanged: scheduleSave()
    onDockBottomMarginChanged: scheduleSave()
    onDockPinnedAppsChanged: scheduleSave()
    onBarBottomChanged: scheduleSave()
    onBarVerticalChanged: scheduleSave()
    onBarRightChanged: scheduleSave()
    onBarAutoHideChanged: scheduleSave()
    onBarAutoHidePushWindowsChanged: scheduleSave()
    onBarShowOnSuperChanged: scheduleSave()
    onBarShowOnSuperDelayChanged: scheduleSave()
    onBarScreenListChanged: scheduleSave()
    onBarShowDateChanged: scheduleSave()
    onBarOutputLayoutsChanged: scheduleSave()
    onBarModuleLayoutChanged: scheduleSave()
    onBarVerticalModuleLayoutChanged: scheduleSave()
    onBarStylePresetChanged: scheduleSave()
    onBarSurfaceStyleChanged: scheduleSave()
    onBarGroupStyleChanged: scheduleSave()
    onBarShowBackgroundChanged: scheduleSave()
    onBarKeepLayoutChanged: scheduleSave()
    onBarWinterChanged: scheduleSave()
    onBarCanvasPainterChanged: scheduleSave()
    onBarSnowChanged: scheduleSave()
    onBarLightsChanged: scheduleSave()
    onBarNewYearIntroChanged: scheduleSave()
    onBarShadowChanged: scheduleSave()
    onBarChromaticFlowChanged: scheduleSave()
    onBarChromaticIntensityChanged: scheduleSave()
    onBarChromaticSecondsChanged: scheduleSave()
    onBarDividerStyleChanged: scheduleSave()
    onBarDividerSpacingChanged: scheduleSave()
    onBarHeightChanged: scheduleSave()
    onBarRadiusChanged: scheduleSave()
    onBarOpacityChanged: scheduleSave()
    onBarEdgeMarginChanged: scheduleSave()
    onBarModuleSpacingChanged: scheduleSave()
    onBarHorizontalPaddingChanged: scheduleSave()
    onBarWorkspaceCountChanged: scheduleSave()
    onBarWorkspaceStyleChanged: scheduleSave()
    onBarClock24HourChanged: scheduleSave()
    onBarClockShowSecondsChanged: scheduleSave()
    onBarClockDateFormatChanged: scheduleSave()
    onFrameEnabledChanged: scheduleSave()
    onFrameThicknessChanged: scheduleSave()
    onFrameColorChanged: scheduleSave()
    onFrameBarSideVisibleChanged: scheduleSave()
    onScreenRoundingModeChanged: scheduleSave()
    onScreenCornerRadiusChanged: scheduleSave()
    onDeadPixelWorkaroundChanged: scheduleSave()
    onHotCornersEnabledChanged: scheduleSave()
    onHotCornerValueScrollChanged: scheduleSave()
    onHotCornerClicklessChanged: scheduleSave()
    onHotCornerRegionWidthChanged: scheduleSave()
    onHotCornerRegionHeightChanged: scheduleSave()
    onHotCornerBottomLeftActionChanged: scheduleSave()
    onHotCornerBottomRightActionChanged: scheduleSave()
    onHotCornerVisualizeChanged: scheduleSave()
    onHotCornerClicklessEndChanged: scheduleSave()
    onHotCornerVerticalOffsetChanged: scheduleSave()
    onOskPinnedChanged: scheduleSave()
    onOskLayoutChanged: scheduleSave()
    onLauncherWidthChanged: scheduleSave()
    onLauncherResultsChanged: scheduleSave()
    onLauncherPinnedChanged: scheduleSave()
    onSettingsPinsChanged: scheduleSave()
    onCaptureNotificationChanged: scheduleSave()
    onCaptureSaveChanged: scheduleSave()
    onAwakeDuringMediaChanged: scheduleSave()
    onAwakeDuringRecordingChanged: scheduleSave()
    onWeatherEnabledChanged: scheduleSave()
    onWeatherLocationChanged: scheduleSave()
    onWeatherUnitChanged: scheduleSave()
    onWeatherMinutesChanged: scheduleSave()
    onTrackFocusTimeChanged: scheduleSave()
    onUiSoundsChanged: scheduleSave()
    onUiSoundVolumeChanged: scheduleSave()
    onOsdTimeoutChanged: scheduleSave()
    onColorTemperatureChanged: scheduleSave()
    onNightLightEnabledChanged: scheduleSave()
    onNightLightAutomaticChanged: scheduleSave()
    onNetworkCommandChanged: scheduleSave()
    onNetworkEthernetCommandChanged: scheduleSave()
    onBluetoothCommandChanged: scheduleSave()
    onTaskManagerCommandChanged: scheduleSave()
    onChangePasswordCommandChanged: scheduleSave()
    // App backgrounds are native app preferences. Never reload the
    // compositor or reconcile monitor profiles for a background edit.
    onAppTransparencyChanged: scheduleSave()
    onAudioCustomProfileChanged: scheduleSave()
    onProfileDisplayNameChanged: scheduleSave()
    onProfileAvatarPathChanged: scheduleSave()
    onQuickSliderBrightnessChanged: scheduleSave()
    onQuickSliderVolumeChanged: scheduleSave()
    onQuickSliderMicChanged: scheduleSave()
    onQuickControlTilesChanged: scheduleSave()
    onDesktopWidgetsEnabledChanged: scheduleSave()
    onDesktopWidgetClockChanged: scheduleSave()
    onDesktopWidgetContextChanged: scheduleSave()
    onDesktopWidgetSystemChanged: scheduleSave()
    onDesktopWidgetVelaChanged: scheduleSave()
    onDesktopWidgetCalendarChanged: scheduleSave()
    onDesktopWidgetWeatherChanged: scheduleSave()
    onDesktopWidgetTimerChanged: scheduleSave()
    onDesktopWidgetCompositionChanged: scheduleSave()
    onDesktopWidgetFreeLayoutsChanged: scheduleSave()
    onDesktopWidgetStylesChanged: scheduleSave()
    onDesktopWidgetsCompactChanged: scheduleSave()
    onDesktopWidgetsLayoutChanged: scheduleSave()
    onDesktopWidgetsScaleChanged: scheduleSave()
    onDesktopWidgetsOpacityChanged: scheduleSave()
    onContextIslandEnabledChanged: scheduleSave()
    onOnlineLyricsChanged: scheduleSave()
    onMediaOverlayEnabledChanged: scheduleSave()
    onMediaOverlayPositionChanged: scheduleSave()
    onMediaOverlayGamingPositionChanged: scheduleSave()
    onMediaOverlayGamingAutoHideSecondsChanged: scheduleSave()
    onWidgetLyricModeChanged: scheduleSave()
    onLyricEffectModeChanged: scheduleSave()
    onIntegrationModeChanged: scheduleSave()
    onCursorThemeChanged: scheduleSave()
    onCursorSizeChanged: scheduleSave()
    onThemePresetChanged: scheduleSave()
    onKeybindsChanged: {
        scheduleSave()
        scheduleHyprlandApply()
    }
    onAnimationsChanged: {
        scheduleSave()
        scheduleHyprlandApply()
    }
    onStyleChanged: scheduleSave()

    Timer {
        id: saveTimer
        interval: 120
        repeat: false
        onTriggered: root.saveNow()
    }

    Timer {
        id: reloadTimer
        interval: 80
        repeat: false
        onTriggered: { if (!root.localChangesPending) configFile.reload() }
    }

    Timer {
        id: hyprlandApplyTimer
        interval: 420
        repeat: false
        onTriggered: {
            // The helper reads native.json. Never apply the previous file
            // while a local edit is still waiting for its atomic write.
            if (hyprlandSync.running || root.localChangesPending) {
                hyprlandApplyTimer.restart()
                return
            }
            root.hyprlandApplyPending = false
            hyprlandSync.exec([
                "python3",
                Quickshell.shellPath("scripts/hyprland-sync.py"),
                "--apply", "--check-apply"
            ])
        }
    }

    Process {
        id: hyprlandSync
        onExited: (exitCode, exitStatus) => {
            root.hyprlandApplyStatus = exitCode
            if (exitCode !== 0 && exitCode !== 3 && exitCode !== 4)
                console.warn("[ValoraConfig] Hyprland preference sync exited with", exitCode)
            if (root.hyprlandApplyPending)
                hyprlandApplyTimer.restart()
        }
    }

    ValoraUserFile {
        id: configFile
        location: root.filePath
        watchChanges: true
        onUnavailable: root.ready = true
        onSaved: {
            root.writing = false
            root.pendingInitialWrite = false
            root.saved()
        }
        onSaveFailed: error => {
            root.writing = false
            if (root.hyprlandApplyPending) {
                hyprlandApplyTimer.stop()
                root.hyprlandApplyPending = false
                root.hyprlandApplyStatus = 2
                root.lastHyprlandSignature = ""
            }
        }
        onLoaded: {
            if (!root.localChangesPending)
                root.parseAndApply(configFile.text())
        }
        onFileChanged: reloadTimer.restart()
        onLoadFailed: error => {
            if (root.localChangesPending)
                return
            if (error === FileViewError.FileNotFound) {
                root.ready = true
                root.pendingInitialWrite = true
                saveTimer.restart()
                root.scheduleHyprlandApply()
            } else {
                root.ready = true
            }
        }
    }
}
