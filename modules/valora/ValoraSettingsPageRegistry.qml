pragma Singleton

import QtQuick

// Single source of truth for Settings navigation, routing, page loading and
// generic native setting schemas. Persistent values remain owned by ValoraConfig.
QtObject {
    id: root

    readonly property var pages: [
        { key: "home", name: qsTr("Home"), icon: "home", group: qsTr("GENERAL"), subtitle: qsTr("Appearance, scenes and system"), source: "ValoraSettingsHome.qml", hideHeader: true },
        { key: "profile", name: qsTr("Profile"), icon: "account_circle", group: qsTr("GENERAL"), subtitle: qsTr("Local identity used by Valora surfaces"), source: "ValoraSettingsSectionPage.qml" },
        { key: "interface", name: qsTr("Appearance"), icon: "wand_stars", group: qsTr("PERSONALIZE"), subtitle: qsTr("Surfaces, fonts, cursors and effects"), source: "ValoraAppearanceStudio.qml" },
        { key: "themes", name: qsTr("Material You"), icon: "palette", group: qsTr("PERSONALIZE"), subtitle: qsTr("Dynamic palettes, semantic color roles and live theme editing"), source: "ValoraThemeStudio.qml" },
        { key: "wallpapers", name: qsTr("Wallpapers"), keywords: "обои wallpaper", icon: "wallpaper", group: qsTr("PERSONALIZE"), subtitle: qsTr("Current wallpaper, library and transition effects"), source: "ValoraWallpaperStudio.qml", hideHeader: true },
        { key: "lockscreen", name: qsTr("Lock screen"), icon: "lock", group: qsTr("PERSONALIZE"), subtitle: qsTr("Background, privacy and automatic locking"), source: "ValoraSettingsSectionPage.qml" },
        { key: "desktop", name: qsTr("Workspaces"), icon: "view_quilt", group: qsTr("DESKTOP"), subtitle: qsTr("Number of desktops and overview grid"), source: "ValoraSettingsSectionPage.qml" },
        { key: "widgets", name: qsTr("Widgets"), icon: "widgets", group: qsTr("DESKTOP"), subtitle: qsTr("Choose widgets and arrange them on the desktop"), source: "ValoraWidgetStudio.qml" },
        { key: "weather", name: qsTr("Weather"), icon: "partly_cloudy_day", group: qsTr("DESKTOP"), subtitle: qsTr("Location, temperature and refresh interval"), source: "ValoraSettingsSectionPage.qml" },
        { key: "displays", name: qsTr("Displays"), icon: "monitor", group: qsTr("DESKTOP"), subtitle: qsTr("Layout, refresh rate, brightness and night light"), source: "ValoraDisplaySettings.qml" },
        { key: "bar", name: qsTr("Bar & Dock"), icon: "dock_to_bottom", group: qsTr("SHELL"), subtitle: qsTr("Position, modules and visibility"), source: "ValoraSettingsSectionPage.qml" },
        { key: "quick", name: qsTr("Quick Controls"), icon: "instant_mix", group: qsTr("SHELL"), subtitle: qsTr("Sliders and tiles in Control Center"), source: "ValoraSettingsSectionPage.qml" },
        { key: "notifications", name: qsTr("Notifications"), icon: "notifications", group: qsTr("SHELL"), subtitle: qsTr("Notification cards and interface sounds"), source: "ValoraSettingsSectionPage.qml" },
        { key: "launcher", name: qsTr("Launcher"), icon: "search", group: qsTr("SHELL"), subtitle: qsTr("Search results and pinned apps"), source: "ValoraSettingsSectionPage.qml" },
        { key: "general", name: qsTr("Sound & media"), icon: "volume_up", group: qsTr("SHELL"), subtitle: qsTr("Audio devices, playback controls and on-screen indicators"), source: "ValoraSettingsSectionPage.qml" },
        { key: "screenshot", name: qsTr("Screen capture"), keywords: "screenshots снимки скриншот скриншоты", icon: "screenshot", group: qsTr("SHELL"), subtitle: qsTr("Screenshots, video and system audio"), source: "ValoraSettingsSectionPage.qml" },
        { key: "scenes", name: qsTr("Scenes"), icon: "tune", group: qsTr("SHELL"), subtitle: qsTr("Context-aware modes and application rules"), source: "ValoraSettingsScenes.qml" },
        { key: "preferences", name: qsTr("Keyboard & Motion"), icon: "keyboard", group: qsTr("SYSTEM"), subtitle: qsTr("Shortcuts, application bindings and animation behavior"), source: "ValoraSettingsPreferences.qml" },
        { key: "language", name: qsTr("Language"), icon: "language", group: qsTr("SYSTEM"), subtitle: qsTr("Choose the language used by Valora"), source: "ValoraSettingsLanguage.qml" },
        { key: "wellbeing", name: qsTr("Screen time"), icon: "timelapse", group: qsTr("SYSTEM"), subtitle: qsTr("App focus time in this session"), source: "ValoraSettingsSectionPage.qml" },
        { key: "hyprland", name: qsTr("Hyprland"), icon: "select_window_2", group: qsTr("SYSTEM"), subtitle: qsTr("Screen frame, hot corners and compositor integration"), source: "ValoraSettingsSectionPage.qml" },
        { key: "plugins", name: qsTr("Plugin Studio"), icon: "extension", group: qsTr("SYSTEM"), subtitle: qsTr("Optional Hyprland effects"), keywords: "hyprpm plugins плагины расширения", source: "ValoraPluginStudio.qml" },
        { key: "services", name: qsTr("Integrations"), icon: "hub", group: qsTr("SYSTEM"), subtitle: qsTr("Connections, Bluetooth and helper apps"), source: "ValoraSettingsSectionPage.qml" },
        { key: "backup", name: qsTr("Backup & Restore"), icon: "inventory_2", group: qsTr("SYSTEM"), subtitle: qsTr("Portable Valora settings, wallpapers and monitor profiles"), source: "ValoraBackupSettings.qml" },
        { key: "about", name: qsTr("About"), icon: "info", group: qsTr("SYSTEM"), subtitle: qsTr("Version, runtime and system information"), source: "ValoraSettingsAbout.qml" }
    ]

    readonly property var aliases: ({
        "appearance": "interface",
        "desktop widgets": "widgets",
        [qsTr("Desktop Widgets").toLowerCase()]: "widgets",
        [qsTr("Desktop & Spaces").toLowerCase()]: "desktop",
        [qsTr("Interface sounds").toLowerCase()]: "notifications",
        [qsTr("Idle").toLowerCase()]: "lockscreen",
        "idle": "lockscreen",
        "sound": "notifications",
        "interface sounds": "notifications",
        "wallpaper": "wallpapers",
        "wallpaper studio": "wallpapers",
        "display": "displays",
        "monitor": "displays",
        "monitors": "displays",
        "bar & dock": "bar",
        "dock": "bar",
        "quick controls": "quick",
        "scene": "scenes",
        "scenes": "scenes",
        "modes": "scenes",
        "media": "general",
        "media & osd": "general",
        "desktop & spaces": "desktop",
        "spaces": "desktop",
        "integrations": "services",
        "hyprpm": "plugins",
        "plugin studio": "plugins",
        "плагины": "plugins",
        "audio": "general",
        "network": "services",
        "wifi": "services",
        "bluetooth": "services",
        "screenshots": "screenshot",
        [qsTr("Screenshots").toLowerCase()]: "screenshot",
        [qsTr("Media & OSD").toLowerCase()]: "general",
        "recording": "screenshot",
        "system": "services",
        "restore": "backup",
        "backup & restore": "backup",
        "locale": "language"
    })

    readonly property var routeAliases: ({
        "network": { page: "services", control: "connections" },
        "wifi": { page: "services", control: "connections" },
        "bluetooth": { page: "services", control: "bluetooth" },
        "dock": { page: "bar", control: "dockEnabled" },
        "audio": { page: "general", control: "systemAudio" },
        "recording": { page: "screenshot", control: "recording" },
        "matugen": { page: "themes", control: "wallpaperAdaptiveTheme" },
        [qsTr("Idle").toLowerCase()]: { page: "lockscreen", control: "awakeDuringMedia" },
        [qsTr("Interface sounds").toLowerCase()]: { page: "notifications", control: "uiSounds" },
        "idle": { page: "lockscreen", control: "awakeDuringMedia" },
        "sound": { page: "notifications", control: "uiSounds" },
        "interface sounds": { page: "notifications", control: "uiSounds" },
        "keybinds": { page: "preferences", control: "keybinds" },
        "shortcuts": { page: "preferences", control: "keybinds" },
        "keyboard": { page: "preferences", control: "keybinds" },
        "motion": { page: "preferences", control: "motion" },
        "animations": { page: "preferences", control: "motion" },
        "animation": { page: "preferences", control: "motion" }
    })

    readonly property var sectionOrder: [
        "weather", "wellbeing", "notifications", "lockscreen", "launcher", "screenshot", "quick", "general", "bar", "desktop", "wallpapers", "widgets", "hyprland", "services", "profile"
    ]

    // A subsection has one visible owner. Its old route still opens its first control.
    readonly property var subsections: ({
        notifications: "sound",
        lockscreen: "idle",
        hyprland: "interface"
    })

    readonly property var sectionSchemas: ({
        weather: {
            title: qsTr("Current weather"),
            description: qsTr("When enabled, Valora sends the city to Open-Meteo and displays the current temperature in Control Center."),
            entries: [
                { type: "toggle", key: "weatherEnabled", icon: "partly_cloudy_day", label: qsTr("Show weather"), detail: qsTr("Fetch weather only when a city is set") },
                { type: "text", key: "weatherLocation", icon: "location_on", placeholder: qsTr("Enter a city"), label: qsTr("City"), detail: qsTr("Enter a city name and press Enter") },
                { type: "choice", key: "weatherUnit", icon: "thermostat", label: qsTr("Temperature unit"), detail: qsTr("Choose the display scale"), options: [
                    { label: "°C", value: "celsius" }, { label: "°F", value: "fahrenheit" }, { label: "K", value: "kelvin" }
                ] },
                { type: "number", key: "weatherMinutes", icon: "update", unit: qsTr("min"), label: qsTr("Refresh interval"), detail: qsTr("Minutes between weather updates"), min: 15, max: 180, step: 15 }
            ]
        },
        wellbeing: {
            title: qsTr("Focused windows"),
            description: qsTr("Counts foreground time while unlocked, including idle time. Data stays in memory and clears when disabled or restarted."),
            entries: [
                { type: "toggle", key: "trackFocusTime", icon: "timelapse", label: qsTr("Track app focus time"), detail: qsTr("Only application IDs and durations are counted") }
            ]
        },
        sound: {
            title: qsTr("Interface sounds"),
            description: qsTr("Adjust shell feedback independently of media volume."),
            entries: [
                { type: "toggle", key: "uiSounds", icon: "touch_app", label: qsTr("Play interface sounds"), detail: qsTr("Clicks, navigation and confirmation") },
                { type: "number", key: "uiSoundVolume", icon: "volume_up", unit: "percent", label: qsTr("Effect volume"), detail: qsTr("Volume of interface sounds"), min: 0, max: 1, step: 0.05 }
            ]
        },
        launcher: {
            title: qsTr("Search layout"),
            entries: [
                { type: "number", key: "launcherWidth", icon: "width", unit: "px", label: qsTr("Launcher width"), detail: qsTr("Maximum width in logical pixels"), min: 520, max: 920, step: 10 },
                { type: "number", key: "launcherResults", icon: "format_list_bulleted", label: qsTr("Result limit"), detail: qsTr("Maximum matches for each search"), min: 3, max: 12, step: 1 },
                { type: "toggle", key: "launcherPinned", icon: "push_pin", label: qsTr("Pinned apps"), detail: qsTr("Show dock apps before you type") }
            ]
        },
        screenshot: {
            title: qsTr("Screenshot"),
            entries: [
                { type: "toggle", key: "captureSave", icon: "save", label: qsTr("Save a PNG copy"), detail: qsTr("Store captures in the Screenshots folder under Pictures") },
                { type: "toggle", key: "captureNotification", icon: "add_alert", label: qsTr("Capture notification"), detail: qsTr("Notify when the image is copied") }
            ]
        },
        idle: {
            title: qsTr("Keep Awake"),
            description: qsTr("These rules can delay automatic screen locking. Manual locking stays available."),
            entries: [
                { type: "toggle", key: "awakeDuringMedia", icon: "play_circle", label: qsTr("During playback"), detail: qsTr("Prevent idle while your media player is playing") },
                { type: "toggle", key: "awakeDuringRecording", icon: "videocam", label: qsTr("During recording"), detail: qsTr("Prevent idle during screen recording") }
            ]
        },
        notifications: {
            title: qsTr("Notification style"),
            description: qsTr("Changes below apply to popups and notification history."),
            entries: [
                { type: "toggle", style: true, key: "notificationCompact", icon: "compress", label: qsTr("Compact notifications"), detail: qsTr("Use smaller cards and up to two lines of text") },
                { type: "number", style: true, key: "notificationScale", icon: "aspect_ratio", unit: "percent", label: qsTr("Notification scale"), detail: qsTr("Adjust the size of notification cards"), min: 0.85, max: 1.15, step: 0.05 },
                { type: "number", style: true, key: "notificationBodyLines", icon: "notes", label: qsTr("Message lines"), detail: qsTr("Maximum number of visible lines"), min: 1, max: 6, step: 1 }
            ]
        },
        lockscreen: {
            title: qsTr("Lock screen"),
            description: qsTr("Preview the lock screen without locking your session."),
            entries: [
                { type: "choice", key: "lockStyle", icon: "lock", label: qsTr("Lock layout"), detail: qsTr("Use the desktop wallpaper on each display"), options: [
                    { label: qsTr("Dashboard"), value: "dashboard" },
                    { label: qsTr("Cinematic"), value: "cinematic" },
                    { label: qsTr("Minimal"), value: "minimal" }
                ] },
                { type: "toggle", key: "lockPrivate", icon: "visibility_off", label: qsTr("Private lock screen"), detail: qsTr("Hide profile, location, apps and media while locked") },
                { type: "number", key: "lockWallpaperDim", icon: "brightness_4", unit: "percent", label: qsTr("Dimming"), detail: qsTr("Darken the background behind the clock"), min: 0, max: 0.9, step: 0.05 }
            ]
        },
        quick: {
            title: qsTr("Control layout"),
            entries: [
                { type: "toggle", key: "quickSliderBrightness", icon: "brightness_6", label: qsTr("Brightness slider"), detail: qsTr("Show display brightness in Quick Controls") },
                { type: "toggle", key: "quickSliderVolume", icon: "volume_up", label: qsTr("Volume slider"), detail: qsTr("Show speaker volume in Quick Controls") },
                { type: "toggle", key: "quickSliderMic", icon: "mic", label: qsTr("Microphone slider"), detail: qsTr("Show microphone gain in Quick Controls") }
            ]
        },
        general: {
            title: qsTr("Playback & indicators"),
            entries: [
                { type: "toggle", key: "contextIslandEnabled", icon: "pill", label: qsTr("Context Island"), detail: qsTr("Show media and active windows. Privacy indicators stay visible.") },
                { type: "toggle", key: "mediaOverlayEnabled", icon: "music_note", label: qsTr("Media overlay"), detail: qsTr("Show playback controls over the desktop") },
                { type: "toggle", key: "onlineLyrics", icon: "lyrics", label: qsTr("Look up lyrics online"),
                    detail: qsTr("If no local lyrics exist, share title, artist, album and duration with LRCLIB.") },
                { type: "number", key: "osdTimeout", icon: "timer", unit: qsTr("ms"), label: qsTr("OSD timeout"), detail: qsTr("Milliseconds before the native OSD closes"), min: 250, max: 10000, step: 250 }
            ]
        },
        bar: {
            title: qsTr("Dock"),
            entries: [
                { type: "toggle", key: "dockEnabled", icon: "dock_to_bottom", label: qsTr("Dock"), detail: qsTr("Enable the Valora dock") },
                { type: "toggle", key: "dockAutoHide", icon: "keyboard_arrow_down", label: qsTr("Auto-hide dock"), detail: qsTr("Hide when unpinned and the pointer moves away"), requiresKey: "dockPinned", requiresValue: false },
                { type: "number", key: "dockHeight", icon: "height", unit: "px", label: qsTr("Dock height"), detail: qsTr("Overall dock surface height in pixels"), min: 48, max: 120, step: 2 },
                { type: "number", key: "dockIconSize", icon: "resize", unit: "px", label: qsTr("Dock icon size"), detail: qsTr("Native dock icon size in pixels"), min: 26, max: 72, step: 2 },
                { type: "number", key: "dockBottomMargin", icon: "padding", unit: "px", label: qsTr("Bottom margin"), detail: qsTr("Distance from the bottom edge"), min: 0, max: 40, step: 1 },
                { type: "toggle", key: "dockExclusiveZone", icon: "select_all", label: qsTr("Reserve dock space"), detail: qsTr("Keep windows clear of the pinned dock"), requiresKey: "dockPinned" }
            ]
        },
        wallpapers: {
            title: qsTr("Wallpaper picker"),
            entries: [
                { type: "toggle", key: "wallpaperPreview", icon: "preview", label: qsTr("Wallpaper preview"), detail: qsTr("Preview wallpapers before applying them") },
                { type: "toggle", key: "wallpaperHideWhenFullscreen", icon: "fullscreen", label: qsTr("Hide wallpaper on fullscreen"), detail: qsTr("Reduce background rendering behind fullscreen clients") },
                { type: "number", key: "wallpaperColumns", icon: "view_column", label: qsTr("Wallpaper columns"), detail: qsTr("Columns in the wallpaper selector"), min: 2, max: 8, step: 1 }
            ]
        },
        desktop: {
            title: qsTr("Workspaces"),
            entries: [
                { type: "number", key: "overviewWorkspaceCount", icon: "grid_view", label: qsTr("Overview workspaces"), detail: qsTr("Workspace count represented in Overview"), min: 2, max: 12, step: 1 },
                { type: "number", key: "overviewColumns", icon: "view_week", label: qsTr("Overview columns"), detail: qsTr("Workspace grid columns"), min: 1, max: 4, step: 1 }
            ]
        },
        widgets: {
            title: qsTr("Desktop composition"),
            entries: [
                { type: "toggle", key: "desktopWidgetsEnabled", icon: "widgets", label: qsTr("Desktop widgets"), detail: qsTr("Show all enabled widgets above the wallpaper") },
                { type: "toggle", key: "desktopWidgetsCompact", icon: "compress", label: qsTr("Compact layout"), detail: qsTr("Reduce spacing and card sizes on smaller screens") },
                { type: "number", key: "desktopWidgetsScale", icon: "open_in_full", label: qsTr("Widget scale"), detail: qsTr("Resize the complete desktop composition"), min: 0.75, max: 1.25, step: 0.05, unit: "percent" },
                { type: "number", key: "desktopWidgetsOpacity", icon: "opacity", label: qsTr("Background opacity"), detail: qsTr("Keep text and artwork at full strength"), min: 0.45, max: 1.0, step: 0.05, unit: "percent" }
            ]
        },
        interface: {
            title: qsTr("Screen framing"),
            entries: [
                { type: "toggle", key: "frameEnabled", icon: "frame_source", label: qsTr("Screen frame"), detail: qsTr("Draw the native Valora screen frame") },
                { type: "number", key: "frameThickness", icon: "line_weight", unit: "px", label: qsTr("Frame thickness"), detail: qsTr("Screen frame thickness in pixels"), min: 1, max: 24, step: 1 },
                { type: "toggle", key: "frameBarSideVisible", icon: "border_top", label: qsTr("Frame on bar edge"), detail: qsTr("Keep frame visible on the bar side") },
                { type: "choice", key: "screenRoundingMode", icon: "rounded_corner", label: qsTr("Rounding mode"), detail: qsTr("Choose when simulated screen rounding is visible"), options: [
                    { value: 0, label: qsTr("Off"), icon: "rounded_corner" },
                    { value: 1, label: qsTr("Always"), icon: "crop_square" },
                    { value: 2, label: qsTr("Hide on fullscreen"), icon: "fullscreen" }
                ] },
                { type: "number", key: "screenCornerRadius", icon: "border_outer", unit: "px", label: qsTr("Corner radius"), detail: qsTr("Fake-screen rounding radius in pixels"), min: 6, max: 96, step: 2 },
                { type: "toggle", key: "hotCornersEnabled", icon: "highlight_mouse_cursor", label: qsTr("Hot corners"), detail: qsTr("Enable native bottom-corner actions") },
                { type: "choice", key: "hotCornerBottomLeftAction", icon: "south_west", label: qsTr("Bottom-left action"), detail: qsTr("Choose what the lower-left hot corner opens"), options: ValoraActionRegistry.hotCornerOptions() },
                { type: "choice", key: "hotCornerBottomRightAction", icon: "south_east", label: qsTr("Bottom-right action"), detail: qsTr("Choose what the lower-right hot corner opens"), options: ValoraActionRegistry.hotCornerOptions() },
                { type: "toggle", key: "hotCornerVisualize", icon: "visibility", label: qsTr("Visualize hot corners"), detail: qsTr("Show interaction regions while tuning them") }
            ]
        },
        hyprland: {
            title: qsTr("Interaction"),
            entries: [
                { type: "toggle", key: "integrationMode", icon: "sync", label: qsTr("Integration mode"), detail: qsTr("Keep Hyprland integration features enabled") },
                { type: "toggle", key: "deadPixelWorkaround", icon: "grid_on", label: qsTr("Dead-pixel workaround"), detail: qsTr("Enable the native screen-edge workaround") },
                { type: "toggle", key: "hotCornerValueScroll", icon: "mouse", label: qsTr("Hot-corner value scroll"), detail: qsTr("Allow scroll interaction in native hot corners") },
                { type: "toggle", key: "hotCornerClickless", icon: "pan_tool_alt", label: qsTr("Clickless hot corners"), detail: qsTr("Trigger corner actions without a click") },
                { type: "number", key: "hotCornerRegionWidth", icon: "width", unit: "px", label: qsTr("Corner region width"), detail: qsTr("Hyprland edge interaction width"), min: 12, max: 600, step: 10 },
                { type: "number", key: "hotCornerRegionHeight", icon: "height", unit: "px", label: qsTr("Corner region height"), detail: qsTr("Hyprland edge interaction height"), min: 2, max: 80, step: 1 },
            ]
        },
        services: {
            title: qsTr("External tools"),
            entries: [
                { type: "text", key: "networkCommand", icon: "wifi", label: qsTr("Network command"), detail: qsTr("Program launched for Wi-Fi/network settings") },
                { type: "text", key: "networkEthernetCommand", icon: "lan", label: qsTr("Ethernet command"), detail: qsTr("Program launched for wired network settings") },
                { type: "text", key: "bluetoothCommand", icon: "bluetooth", label: qsTr("Bluetooth command"), detail: qsTr("Program launched for Bluetooth management") },
                { type: "text", key: "taskManagerCommand", icon: "monitor_heart", label: qsTr("Task manager command"), detail: qsTr("Optional process manager command") },
                { type: "text", key: "changePasswordCommand", icon: "password", label: qsTr("Password command"), detail: qsTr("Command used by profile/session password actions") }
            ]
        },
        profile: {
            title: qsTr("Identity"),
            entries: [
                { type: "text", key: "profileDisplayName", icon: "badge", label: qsTr("Display name"), detail: qsTr("Name shown in Valora profile surfaces") },
                { type: "text", key: "profileAvatarPath", icon: "account_circle", label: qsTr("Avatar path"), detail: qsTr("Absolute local path to your profile image") }
            ]
        }
    })

    readonly property var nightRows: [
        { type: "toggle", key: "nightLightAutomatic", label: qsTr("Automatic night light"), detail: qsTr("Full strength from 20:00 to 06:00, with gradual changes at dawn and dusk."), icon: "night_sight_auto" },
        { type: "number", key: "colorTemperature", unit: "K", label: qsTr("Night temperature"), detail: qsTr("Lower values are warmer"), min: 1000, max: 10000, step: 250, icon: "thermostat" }
    ]

    readonly property var geometryRows: [
        { type: "number", style: true, key: "radiusScale", icon: "rounded_corner", label: qsTr("Corner radius"), detail: qsTr("Global roundness without changing layout"), min: 0.7, max: 1.4, step: 0.05, unit: "percent" },
        { type: "number", style: true, key: "densityScale", icon: "density_medium", label: qsTr("Interface density"), detail: qsTr("Compact or airy shared spacing"), min: 0.82, max: 1.18, step: 0.03, unit: "percent" },
        { type: "number", style: true, key: "borderStrength", icon: "border_outer", label: qsTr("Border strength"), detail: qsTr("Hairline contrast around cards and islands"), min: 0.45, max: 1.5, step: 0.05, unit: "percent" },
        { type: "number", style: true, key: "accentStrength", icon: "contrast", label: qsTr("Selection emphasis"), detail: qsTr("Strength of active states and selection"), min: 0.45, max: 1.5, step: 0.05, unit: "percent" },
        { type: "number", style: true, key: "dockHoverScale", icon: "zoom_in", label: qsTr("Dock hover lift"), detail: qsTr("How much dock items grow on hover"), min: 1, max: 1.12, step: 0.01, unit: "percent" },
        { type: "number", style: true, key: "contextIslandScale", icon: "fit_screen", label: qsTr("Context Island size"), detail: qsTr("Independent scale for the center island"), min: 0.8, max: 1.25, step: 0.05, unit: "percent" },
        { type: "toggle", style: true, key: "contextIslandDetail", icon: "more_horiz", label: qsTr("Context detail"), detail: qsTr("Show the second line inside Context Island") },
        { type: "toggle", style: true, key: "contextIslandIndicators", icon: "circle", label: qsTr("Context indicators"), detail: qsTr("Show the three quiet state dots on the right") }
    ]

    readonly property var materialRows: [
        { key: "glassOpacity", icon: "opacity", label: qsTr("Glass opacity"), detail: qsTr("How solid the frosted surfaces feel"), min: 0.55, max: 1, step: 0.05 },
        { key: "glassBlur", icon: "blur_on", label: qsTr("Blur strength"), detail: qsTr("Soften wallpaper details"), keywords: "размытие" },
        { key: "glassTint", icon: "invert_colors", label: qsTr("Tint"), detail: qsTr("Control contrast behind text"), min: 0.2, max: 0.88 },
        { key: "glassDepth", icon: "water_drop", label: qsTr("Refraction"), detail: qsTr("Bend the background near the edges") },
        { key: "glassGloss", icon: "flare", label: qsTr("Highlights"), detail: qsTr("Light along the glass rim") },
        { key: "glassGrain", icon: "grain", label: qsTr("Fine grain"), detail: qsTr("Subtle texture on the glass surface") }
    ].map(row => Object.assign({ type: "number", style: true, min: 0, max: 1, step: 0.02, unit: "percent" }, row))

    // Panel fields define their own search routes. They are loaded one group
    // at a time by Bar Studio and never duplicated in the Dock's generic form.
    readonly property var panelGroups: [
        {
            id: "position", label: qsTr("Edge & surface"), icon: "dashboard_customize",
            entries: [
                { type: "choice", key: "barSurfaceStyle", icon: "view_day", label: qsTr("Bar style"),
                    options: [
                        { value: "hug", label: qsTr("Hug"), icon: "line_curve" },
                        { value: "float", label: qsTr("Float"), icon: "view_day" },
                        { value: "islands", label: qsTr("Islands"), icon: "view_week" },
                        { value: "panel", label: qsTr("Panel"), icon: "toolbar" }
                    ], customBar: true },
                { type: "choice", key: "barGroupStyle", icon: "view_column", label: qsTr("Group style"),
                    options: [
                        { value: "transparent", label: qsTr("Transparent"), icon: "opacity" },
                        { value: "pills", label: qsTr("Pills"), icon: "pill" },
                        { value: "separated", label: qsTr("Separated"), icon: "view_column_2" },
                        { value: "segmented", label: qsTr("Segmented"), icon: "table_rows" }
                    ], customBar: true },
                { type: "toggle", key: "barShowBackground", icon: "variable_insert", label: qsTr("Show background"),
                    detail: qsTr("Draw panel and group surfaces"), customBar: true },
                { type: "toggle", key: "barShadow", icon: "filter_vintage", label: qsTr("Surface depth"),
                    detail: qsTr("Use the raised surface treatment"), customBar: true }
            ]
        },
        {
            id: "geometry", label: qsTr("Geometry"), icon: "straighten",
            entries: [
                { type: "number", key: "barHeight", icon: "height", label: qsTr("Bar height"),
                    detail: qsTr("Thickness of horizontal pods and vertical bar"),
                    min: 34, max: 58, step: 1, unit: "px", customBar: true },
                { type: "number", key: "barRadius", icon: "rounded_corner", label: qsTr("Panel corner radius"),
                    detail: qsTr("Roundness of bar surfaces"),
                    min: 0, max: 30, step: 1, unit: "px", customBar: true },
                { type: "number", key: "barOpacity", icon: "opacity", label: qsTr("Panel opacity"),
                    detail: qsTr("Transparency of panel surfaces"),
                    min: 0.35, max: 1.0, step: 0.01, unit: "percent", customBar: true },
                { type: "number", key: "barEdgeMargin", icon: "margin", label: qsTr("Outer gap"),
                    detail: qsTr("Distance between a floating bar and the screen edge"),
                    min: 0, max: 48, step: 1, unit: "px", customBar: true },
                { type: "number", key: "barModuleSpacing", icon: "space_bar", label: qsTr("Module spacing"),
                    detail: qsTr("Gap between modules inside a group"),
                    min: 0, max: 20, step: 1, unit: "px", customBar: true },
                { type: "number", key: "barHorizontalPadding", icon: "padding", label: qsTr("Group padding"),
                    detail: qsTr("Space inside grouped bar surfaces"),
                    min: 2, max: 24, step: 1, unit: "px", customBar: true }
            ]
        },
        {
            id: "behavior", label: qsTr("Behavior"), icon: "visibility",
            entries: [
                { type: "toggle", key: "barAutoHide", icon: "preview_off", label: qsTr("Auto-hide bar"),
                    detail: qsTr("Hide the bar until interaction requires it") },
                { type: "toggle", key: "barAutoHidePushWindows", icon: "open_in_full", label: qsTr("Push windows"),
                    detail: qsTr("Reserve space while the auto-hidden bar is visible"), requiresKey: "barAutoHide" },
                { type: "toggle", key: "barShowOnSuper", icon: "keyboard_command_key", label: qsTr("Reveal on Super"),
                    detail: qsTr("Temporarily reveal the bar while Super is held") },
                { type: "number", key: "barShowOnSuperDelay", icon: "timer", label: qsTr("Super reveal delay"),
                    detail: qsTr("Delay before Super reveals the bar"),
                    min: 0, max: 1000, step: 20, unit: qsTr("ms"), requiresKey: "barShowOnSuper" }
            ]
        },
        {
            id: "clock", label: qsTr("Clock"), icon: "schedule",
            entries: [
                { type: "toggle", key: "barClock24Hour", icon: "schedule", label: qsTr("24-hour time"),
                    detail: qsTr("Use 24-hour time instead of AM/PM") },
                { type: "toggle", key: "barClockShowSeconds", icon: "timer", label: qsTr("Show seconds"),
                    detail: qsTr("Update the clock every second") },
                { type: "toggle", key: "barShowDate", icon: "calendar_today", label: qsTr("Show date"),
                    detail: qsTr("Display the date alongside the clock") },
                { type: "choice", key: "barClockDateFormat", icon: "calendar_month", label: qsTr("Date format"),
                    options: [
                        { value: "short", label: qsTr("Mon 20 Sep"), icon: "calendar_view_week" },
                        { value: "compact", label: qsTr("20 Sep"), icon: "calendar_view_day" },
                        { value: "numeric", label: qsTr("20.09"), icon: "calendar_month" }
                    ], requiresKey: "barShowDate" }
            ]
        },
        {
            id: "workspaces", label: qsTr("Workspaces"), icon: "space_dashboard",
            entries: [
                { type: "number", key: "barWorkspaceCount", icon: "view_week", label: qsTr("Visible workspaces"),
                    detail: qsTr("Number of workspace buttons shown around the active workspace group"),
                    min: 2, max: 10, step: 1 },
                { type: "choice", key: "barWorkspaceStyle", icon: "grid_view", label: qsTr("Indicator style"),
                    options: [
                        { value: "numbers", label: qsTr("Numbers"), icon: "123" },
                        { value: "dots", label: qsTr("Dots"), icon: "more_horiz" },
                        { value: "minimal", label: qsTr("Minimal"), icon: "drag_handle" }
                    ] }
            ]
        },
        {
            id: "colors", label: qsTr("Chromatic Flow"), icon: "gradient",
            entries: [
                { type: "toggle", key: "barChromaticFlow", icon: "auto_awesome", label: qsTr("Wallpaper gradient"),
                    detail: qsTr("Gently exchange two prominent wallpaper colors") },
                { type: "number", key: "barChromaticIntensity", icon: "palette", label: qsTr("Color richness"),
                    detail: qsTr("Make both wallpaper tones clearer without increasing opacity"),
                    min: 0.05, max: 0.45, step: 0.01, unit: "percent", requiresKey: "barChromaticFlow" },
                { type: "number", key: "barChromaticSeconds", icon: "timer", label: qsTr("Flow duration"),
                    detail: qsTr("Time for a complete, gentle color exchange"),
                    min: 12, max: 60, step: 2, unit: qsTr("s"), requiresKey: "barChromaticFlow" }
            ]
        },
        {
            id: "divider", label: qsTr("Divider"), icon: "horizontal_rule",
            entries: [
                { type: "choice", key: "barDividerStyle", icon: "horizontal_rule", label: qsTr("Divider"),
                    options: [
                        { value: "line", label: qsTr("Line"), icon: "remove" },
                        { value: "dot", label: qsTr("Dot"), icon: "fiber_manual_record" },
                        { value: "space", label: qsTr("Space"), icon: "space_bar" }
                    ] },
                { type: "number", key: "barDividerSpacing", icon: "width", label: qsTr("Space width"),
                    detail: qsTr("Width of an invisible spacing divider"),
                    min: 4, max: 48, step: 1, unit: "px", requiresKey: "barDividerStyle", requiresValue: "space" }
            ]
        },
        {
            id: "screens", label: qsTr("Displays"), icon: "monitor",
            entries: []
        }
    ]

    readonly property var searchOnlyEntries: [
        { section: "interface", key: "interfaceFont", label: qsTr("Interface font"), detail: qsTr("Interface"), keywords: "fonts шрифт", icon: "font_download" },
        { section: "interface", key: "geometry", label: qsTr("Spacing & shape"), detail: qsTr("Interface"), keywords: "radius scale border density spacing углы плотность отступы радиус масштаб", icon: "rounded_corner" },
        { section: "interface", key: "materials", label: qsTr("Window material"), detail: qsTr("Appearance"), keywords: "жидкое стекло матовое песок сатин призма liquid glass frosted satin prism sand", icon: "layers" },
        { section: "interface", key: "toolkits", label: qsTr("Qt and GTK apps"), detail: qsTr("Appearance"), keywords: "qt6ct adw-gtk-theme adw gtk3 kvantum papirus icons", icon: "apps" },
        { section: "interface", key: "userThemes", label: qsTr("User presets"), detail: qsTr("Themes"), keywords: "import export импорт экспорт", icon: "palette" },
        { section: "plugins", key: "glass", label: "HyprGlass", detail: qsTr("Plugin Studio"), keywords: "liquid glass refraction стекло преломление", icon: "blur_on" },
        { section: "plugins", key: "glass-draft", label: qsTr("HyprGlass application draft"), detail: qsTr("Plugin Studio"), keywords: "glass terminal kitty foot draft конфигурация стекло терминал", icon: "blur_on" },
        { section: "plugins", key: "liquid", label: "Hyprliquid", detail: qsTr("Plugin Studio"), keywords: "acrylic mica aero стекло", icon: "layers" },
        { section: "plugins", key: "shade", label: "HyprWindowShade", detail: qsTr("Plugin Studio"), keywords: "shader animation шейдер анимация", icon: "animation" },
        { section: "plugins", key: "cursor", label: "Dynamic Cursors", detail: qsTr("Plugin Studio"), keywords: "cursor physics курсор", icon: "mouse" },
        { section: "plugins", key: "cursor-draft", label: qsTr("Dynamic Cursors settings draft"), detail: qsTr("Plugin Studio"), keywords: "shake cursor config lua hyprlang курсор настройки", icon: "tune" },
        { section: "plugins", key: "overview", label: "Hyprspace", detail: qsTr("Plugin Studio"), keywords: "workspace overview рабочие столы", icon: "view_quilt" },
        { section: "plugins", key: "chroma", label: "Hyprchroma", detail: qsTr("Plugin Studio"), keywords: "chroma transparency прозрачность фон", icon: "opacity" },
        { section: "services", key: "connections", label: qsTr("Wi-Fi & Ethernet"), detail: qsTr("Integrations"), keywords: "network wifi сеть интернет вайфай подключение", icon: "wifi" },
        { section: "services", key: "bluetooth", label: qsTr("Bluetooth devices"), detail: qsTr("Integrations"), keywords: "bluetooth блютуз", icon: "bluetooth" },
        { section: "general", key: "systemAudio", label: qsTr("Audio output"), detail: qsTr("Sound & media"), keywords: "volume speakers sound звук громкость колонки наушники", icon: "speaker" },
        { section: "general", key: "audioEngine", label: qsTr("Valora Audio"), detail: qsTr("Sound & media"), keywords: "equalizer compressor bass headphones баланс эквалайзер компрессор бас наушники", icon: "equalizer" },
        { section: "general", key: "microphone", label: qsTr("Audio input"), detail: qsTr("Sound & media"), keywords: "microphone mic микрофон", icon: "mic" },
        { section: "screenshot", key: "recording", label: qsTr("Screen recording"), detail: qsTr("Screen capture"), keywords: "record video wf-recorder запись экрана видео", icon: "videocam" },
        { section: "screenshot", key: "captureTools", label: qsTr("Capture tools"), detail: qsTr("Screen capture"), keywords: "grim slurp wl-copy ffmpeg pactl", icon: "checklist" },
        { section: "themes", key: "wallpaperAdaptiveTheme", label: qsTr("Wallpaper adaptive theme"), detail: "Matugen · Material You", icon: "palette" },
        { section: "bar", key: "dockPinnedApps", icon: "apps", label: qsTr("Dock applications"), detail: qsTr("Dock"), keywords: "закрепить избранное pinned favorites" },
        { section: "bar", key: "dockPinned", icon: "keep", label: qsTr("Pin dock"), detail: qsTr("Dock") },
        { section: "bar", key: "barKeepLayout", icon: "layers", label: qsTr("Keep my layout"), detail: qsTr("Styles") },
        { section: "bar", key: "barWinter", icon: "snowing", label: qsTr("New Year"), detail: qsTr("Bar & Dock"), description: "winter christmas holiday зима праздник новогоднее оформление" },
        { section: "bar", key: "barCanvasPainter", icon: "brush", label: qsTr("Accelerated snow"), detail: qsTr("New Year"), keywords: "qt6-canvaspainter Canvas2D снег" },
        { section: "bar", key: "barSnow", icon: "ac_unit", label: qsTr("Snowfall"), detail: qsTr("New Year"), description: "snowflakes снег снежинки сугроб" },
        { section: "bar", key: "barLights", icon: "lightbulb", label: qsTr("String lights"), detail: qsTr("New Year"), description: "lights гирлянда огоньки" },
        { section: "bar", key: "barNewYearIntro", icon: "celebration", label: qsTr("Midnight greeting"), detail: qsTr("New Year"), description: "intro анимация поздравление интро" },
        { section: "bar", key: "barStylePreset", label: qsTr("Bar presets"), detail: qsTr("Styles"), icon: "style" },
        { section: "wallpapers", key: "wallpaperTransitionEffect", icon: "view_carousel", label: qsTr("Wallpaper transitions"), detail: qsTr("Wallpapers") },
        { section: "wallpapers", key: "wallpaperTransitionMode", icon: "shuffle", label: qsTr("Random transitions"), detail: qsTr("Wallpapers"), keywords: "случайные переходы" },
        { section: "wallpapers", key: "wallpaperTransitionDuration", icon: "timer", label: qsTr("Transition duration"), detail: qsTr("Wallpapers"), keywords: "скорость перехода" },
        { section: "wallpapers", key: "wallpaperTransitionStrength", icon: "opacity", label: qsTr("Effect strength"), detail: qsTr("Wallpapers"), keywords: "сила эффекта" },
        { section: "wallpapers", key: "wallpaperPickerStyle", icon: "grid_view", label: qsTr("Wallpaper picker"), detail: qsTr("Wallpapers") },
        { section: "wallpapers", key: "wallpaperDirectory", icon: "folder", label: qsTr("Wallpaper directory"), detail: qsTr("Wallpapers") },
        { section: "interface", key: "cursor", label: qsTr("Mouse cursor"), detail: "Iris · Frost · Ink", description: "cursor pointer", icon: "mouse" },
        { section: "interface", key: "fish", label: qsTr("Fish terminal theme"), detail: "Valora Nocturne", icon: "terminal" },
        { section: "interface", key: "appTransparency", label: qsTr("App transparency"), detail: qsTr("Appearance"), description: "window opacity transparency app class Hyprland прозрачность окон приложений", icon: "opacity" },
        { section: "displays", key: "refreshRate", label: qsTr("Refresh rate"), detail: qsTr("Displays"), description: "hz герц герцовка частота обновления", icon: "speed" },
        { section: "displays", key: "displayScale", label: qsTr("Display scale"), detail: qsTr("Displays"), keywords: "размер масштаб dpi", icon: "zoom_in" },
        { section: "displays", key: "rotation", label: qsTr("Rotation"), detail: qsTr("Displays"), keywords: "поворот orientation", icon: "screen_rotation" },
        { section: "displays", key: "adaptiveSync", label: qsTr("Adaptive sync (VRR)"), detail: qsTr("Displays"), keywords: "частота кадры sync", icon: "sync" },
        { section: "displays", key: "colorDepth", label: qsTr("Color depth"), detail: qsTr("Displays"), keywords: "глубина цвета 10 bit", icon: "palette" },
        { section: "displays", key: "displayBrightness", label: qsTr("Display brightness"), detail: qsTr("Displays"), keywords: "яркость brightnessctl ddc", icon: "brightness_6" },
        { section: "displays", key: "nightLightEnabled", label: qsTr("Night light"), detail: qsTr("Displays"), keywords: "hyprsunset синий ночной свет", icon: "nightlight" },
        { section: "displays", key: "resolution", label: qsTr("Resolution"), detail: qsTr("Displays"), description: "display resolution разрешение экрана", icon: "aspect_ratio" },
        { section: "bar", key: "barVertical", icon: "dock_to_left", label: qsTr("Position"), detail: qsTr("Panel"), keywords: "edge top bottom left right край сверху снизу слева справа" },
        { section: "bar", key: "barScreenList", icon: "desktop_windows", label: qsTr("Show panel on"), detail: qsTr("Displays") },
        { section: "bar", key: "barModuleLayout", icon: "dashboard", label: qsTr("Bar modules"), detail: qsTr("Modules") },
        { section: "quick", key: "quickControlTiles", icon: "tune", label: qsTr("Quick Control tiles"), detail: qsTr("Quick Controls Studio") },
        { section: "general", key: "widgetLyricMode", icon: "lyrics", label: qsTr("Desktop lyrics"), detail: qsTr("Sound & media") },
        { section: "general", key: "lyricEffectMode", icon: "subtitles", label: qsTr("Lyric effects"), detail: qsTr("Sound & media") },
        { section: "general", key: "mediaOverlayPosition", icon: "picture_in_picture_alt", label: qsTr("Player position"), detail: qsTr("Sound & media") },
        { section: "general", key: "mediaOverlayGamingPosition", icon: "sports_esports", label: qsTr("Gaming position"), detail: qsTr("Sound & media") },
        { section: "general", key: "mediaOverlayGamingAutoHideSeconds", icon: "timer_off", label: qsTr("Gaming auto-hide"), detail: qsTr("Media overlay") },
        { section: "widgets", key: "desktopWidgetsLayout", icon: "widgets", label: qsTr("Composition preset"), detail: qsTr("Desktop Widgets") },
        { section: "widgets", key: "desktopWidgetComposition", icon: "add_box", label: qsTr("Widget positions"), detail: qsTr("Desktop Widgets") },
        { section: "widgets", key: "desktopWidgetStyles", icon: "palette", label: qsTr("Widget styles"), detail: qsTr("Desktop Widgets") },
        { section: "scenes", key: "sceneBehavior", icon: "psychology", label: qsTr("Scene behavior"), detail: qsTr("Scenes"), keywords: "gaming focus work motion dnd игровой фокус работа" },
        { section: "scenes", key: "sceneAutoSwitch", icon: "autorenew", label: qsTr("Automatic scene switching"), detail: qsTr("Scenes") },
        { section: "scenes", key: "sceneRules", icon: "rule", label: qsTr("Application rules"), detail: qsTr("Scenes"), keywords: "appId steam gamescope правила приложений" },
        { section: "scenes", key: "sceneSchedule", icon: "schedule", label: qsTr("Scheduled scenes"), detail: qsTr("Scenes"), keywords: "time weekdays work режим расписание время" },
        { section: "about", key: "updates", icon: "update", label: qsTr("Software updates"), detail: qsTr("About"), keywords: "automatic experimental channel version откат версия экспериментальный канал автообновление" },
        { section: "about", key: "diagnostics", icon: "monitor_heart", label: qsTr("Diagnostics"), detail: qsTr("About"), keywords: "runtime doctor smoke cpu gpu kernel system info пакеты ядро процессор диагностика система" },
        { section: "preferences", key: "keybinds", icon: "keyboard", label: qsTr("Keyboard shortcuts"), detail: qsTr("Keyboard & Motion") },
        { section: "preferences", key: "applications", icon: "app_registration", label: qsTr("Application shortcuts"),
            detail: qsTr("Keyboard & Motion"), keywords: "custom command запуск приложений команды" },
        { section: "preferences", key: "motion", icon: "animation", label: qsTr("Motion & animations"), detail: qsTr("Keyboard & Motion"),
            keywords: "studio физика студия анимации" },
        { section: "preferences", key: "motionScale", icon: "speed", label: qsTr("Valora shell motion"),
            detail: qsTr("Keyboard & Motion"), keywords: "speed duration скорость длительность" },
        { section: "preferences", key: "motionSpring", icon: "animation", label: qsTr("Spring response"),
            detail: qsTr("Keyboard & Motion"), keywords: "spring stiffness жесткость пружины" },
        { section: "preferences", key: "motionInertia", icon: "motion_photos_on", label: qsTr("Spring inertia"),
            detail: qsTr("Keyboard & Motion"), keywords: "momentum damping инерция затухание" },
        { section: "preferences", key: "motionAmount", icon: "swap_horiz", label: qsTr("Movement intensity"),
            detail: qsTr("Keyboard & Motion"), keywords: "travel distance spring amplitude амплитуда движение анимации пружина" },
        { section: "preferences", key: "settingsTransition", icon: "unfold_more", label: qsTr("Opening settings"), detail: qsTr("Keyboard & Motion"),
            keywords: qsTr("Desktop preview, wallpaper and blur") }
    ]

    function isFirstInGroup(index: int): bool {
        return index <= 0 || root.pages[index - 1].group !== root.pages[index].group
    }

    function page(key: string): var {
        const normalized = String(key ?? "").trim().toLowerCase()
        return root.pages.find(item => item.key === normalized) ?? null
    }

    function resolvePageIndex(requestedValue: string): int {
        let requested = String(requestedValue ?? "").trim().toLowerCase()
        requested = root.aliases[requested] ?? requested
        return root.pages.findIndex(item => item.key === requested || item.name.toLowerCase() === requested)
    }

    function resolveRoute(requestedValue: string, control: string): var {
        const requested = String(requestedValue ?? "").trim().toLowerCase()
        const explicitControl = String(control ?? "").trim()
        if (explicitControl === "") {
            const routed = root.routeAliases[requested]
            if (routed)
                return { page: routed.page, control: routed.control }
        }
        const index = root.resolvePageIndex(requested)
        if (index < 0)
            return null
        const pageKey = root.pages[index].key
        if (explicitControl === "wallpaperAdaptiveTheme" && ["interface", "wallpapers"].includes(pageKey))
            return { page: "themes", control: explicitControl }
        if (pageKey === "general" && root.nightRows.some(row => row.key === explicitControl))
            return { page: "displays", control: explicitControl }
        if (pageKey === "desktop" && root.sectionSchemas.wallpapers.entries.some(entry => entry.key === explicitControl))
            return { page: "wallpapers", control: explicitControl }
        if (pageKey === "interface" && explicitControl) {
            if (root.sectionSchemas.interface.entries.some(entry => entry.key === explicitControl))
                return { page: "hyprland", control: explicitControl }
            if (explicitControl === "motionScale")
                return { page: "preferences", control: "motion" }
            if (root.sectionSchemas.notifications.entries.some(entry => entry.key === explicitControl))
                return { page: "notifications", control: explicitControl }
        }
        return { page: pageKey, control: explicitControl }
    }

    function sectionSchema(key: string): var {
        const normalized = String(key ?? "").trim().toLowerCase()
        return root.sectionSchemas[normalized] ?? null
    }

    function sectionTitle(key: string): string {
        return root.sectionSchema(key)?.title ?? ""
    }

    function sectionDescription(key: string): string {
        return root.sectionSchema(key)?.description ?? ""
    }

    function sectionEntries(key: string): var {
        const entries = root.sectionSchema(key)?.entries ?? []
        if (key === "widgets") {
            return entries.concat(ValoraDesktopWidgetRegistry.definitions().map(widget => ({
                key: widget.key, type: "toggle", icon: widget.icon, label: widget.id === "weather" ? qsTr("Weather widget") : widget.title,
                detail: widget.detail, keywords: widget.id === "vela" ? "Vela" : ""
            })))
        }
        const extra = root.sectionSchemas[root.subsections[key]]
        if (!extra)
            return entries
        return entries.concat(extra.entries.map((entry, index) => index > 0 ? entry
            : Object.assign({}, entry, { heading: extra.title, note: extra.description ?? "" })))
    }

    // Resolve only actual schema-backed editors. A persisted key must never
    // be used to construct an arbitrary writable property on ValoraConfig.
    function pinnableSettings(): var {
        const choices = []
        for (const section of root.sectionOrder) {
            const page = root.page(section)
            for (const item of root.sectionEntries(section)) {
                if (!["toggle", "choice", "number"].includes(item.type) || section === "widgets")
                    continue
                choices.push({
                    key: item.key, entry: item, icon: item.icon,
                    label: page.name + "  ·  " + item.label
                })
            }
        }
        return choices
    }

    readonly property var shellBindings: [
        { key: "closeWindow", icon: "close", category: qsTr("WINDOW"), label: qsTr("Close active window"), detail: qsTr("Close the currently focused Hyprland window") },
        { key: "launcher", icon: "search", category: qsTr("SHELL"), label: qsTr("Launcher"), detail: qsTr("Open the Valora application launcher") },
        { key: "settings", icon: "settings", category: qsTr("SHELL"), label: qsTr("Settings"), detail: qsTr("Open Valora Settings") },
        { key: "controlCenter", icon: "tune", category: qsTr("SHELL"), label: qsTr("Control Center"), detail: qsTr("Open the right-side Control Center") },
        { key: "overview", icon: "grid_view", category: qsTr("SHELL"), label: qsTr("Overview"), detail: qsTr("Open the workspace overview") },
        { key: "calendar", icon: "calendar_month", category: qsTr("SHELL"), label: qsTr("Calendar"), detail: qsTr("Clock and weather forecast") },
        { key: "clipboardSearch", icon: "content_paste_search", category: qsTr("SEARCH"), label: qsTr("Clipboard search"), detail: qsTr("Open Launcher directly in clipboard search") },
        { key: "wallpaper", icon: "wallpaper", category: qsTr("DESKTOP"), label: qsTr("Wallpaper Selector"), detail: qsTr("Open the wallpaper library") },
        { key: "randomWallpaper", icon: "shuffle", category: qsTr("DESKTOP"), label: qsTr("Random wallpaper"), detail: qsTr("Apply a random wallpaper") },
        { key: "mediaOverlay", icon: "music_note", category: qsTr("SHELL"), label: qsTr("Media overlay"), detail: qsTr("Open the fullscreen-friendly media controls") },
        { key: "session", icon: "power_settings_new", category: qsTr("SYSTEM"), label: qsTr("Session controls"), detail: qsTr("Open lock, logout and power actions") },
        { key: "lock", icon: "lock", category: qsTr("SYSTEM"), label: qsTr("Lock screen"), detail: qsTr("Secure the current Valora session immediately") },
        { key: "taskManager", icon: "browse_activity", category: qsTr("SYSTEM"), label: qsTr("Task Manager"), detail: qsTr("Open the Valora process manager") },
        { key: "osk", icon: "keyboard", category: qsTr("TOOLS"), label: qsTr("On-screen keyboard"), detail: qsTr("Toggle the Valora on-screen keyboard") },
        { key: "screenTranslate", icon: "translate", category: qsTr("TOOLS"), label: qsTr("Screen Translator"), detail: qsTr("Select an area and translate recognized text") },
        { key: "screenshot", icon: "screenshot_region", category: qsTr("CAPTURE"), label: qsTr("Screenshot"), detail: qsTr("Select an area or copy a whole display") },
        { key: "regionSearch", icon: "image_search", category: qsTr("CAPTURE"), label: qsTr("Region image search"), detail: qsTr("Capture a region for image search") },
        { key: "regionOcr", icon: "document_scanner", category: qsTr("CAPTURE"), label: qsTr("Region OCR"), detail: qsTr("Recognize text inside a selected region") },
        { key: "regionRecord", icon: "screen_record", category: qsTr("CAPTURE"), label: qsTr("Record screen"), detail: qsTr("Select a display or area. Press again to stop.") },
        { key: "regionRecordWithSound", icon: "video_camera_back", category: qsTr("CAPTURE"), label: qsTr("Record with system audio"), detail: qsTr("Include the speaker output, without microphone input") }
    ]

    readonly property var animationRows: [
        { key: "enabled", type: "toggle", icon: "animation", label: qsTr("Hyprland animations"),
            detail: qsTr("Enable compositor window, layer, workspace and fade transitions") },
        { key: "windowMs", type: "number", icon: "select_window", label: qsTr("Window duration"),
            detail: qsTr("Open, close and window movement timing"), min: 80, max: 1200, step: 10, unit: qsTr("ms") },
        { key: "workspaceMs", type: "number", icon: "view_week", label: qsTr("Workspace duration"),
            detail: qsTr("Workspace slide-fade timing"), min: 80, max: 1600, step: 10, unit: qsTr("ms") },
        { key: "layerMs", type: "number", icon: "layers", label: qsTr("Layer duration"),
            detail: qsTr("Panels and compositor layer timing"), min: 80, max: 1200, step: 10, unit: qsTr("ms") },
        { key: "fadeMs", type: "number", icon: "opacity", label: qsTr("Fade duration"),
            detail: qsTr("Opacity transition timing"), min: 60, max: 1000, step: 10, unit: qsTr("ms") },
        { key: "curve", type: "choice", icon: "timeline", label: qsTr("Compositor easing"),
            detail: qsTr("Shape window, layer and workspace transitions; fades and exits keep their own curves"),
            options: [
                { value: "balanced", label: qsTr("Balanced") },
                { value: "snappy", label: qsTr("Snappy") },
                { value: "soft", label: qsTr("Soft") }
            ] },
        { key: "workspaceDistance", type: "number", icon: "width", label: qsTr("Workspace travel"),
            detail: qsTr("How far workspace transitions move across the screen"), min: 4, max: 40, step: 1, unit: "%" }
    ]

    function searchEntries(): var {
        const result = root.searchOnlyEntries.slice()
        for (const group of root.panelGroups)
            for (const row of group.entries)
                result.push({ section: "bar", key: row.key, label: row.label, icon: row.icon,
                    detail: qsTr("Panel") + "  ·  " + group.label, description: row.detail ?? "",
                    keywords: (row.options ?? []).map(option => option.label).join(" ") })
        for (const row of root.nightRows)
            result.push({ section: "displays", key: row.key, label: row.label, detail: qsTr("Displays"), icon: row.icon })
        for (const row of root.shellBindings)
            result.push({ section: "preferences", key: "bind-" + row.key, icon: row.icon,
                label: qsTr("Shortcut · %1").arg(row.label), detail: qsTr("Keyboard shortcuts"),
                keywords: row.key + " " + row.category + " hotkey горячие клавиши" })
        for (const row of root.animationRows)
            result.push({ section: "preferences", key: "timing-" + row.key, icon: row.icon,
                label: row.label, detail: qsTr("Motion & animations"), keywords: row.detail })
        for (const row of root.materialRows)
            result.push({ section: "interface", key: row.key, label: row.label, detail: qsTr("Materials"),
                keywords: row.keywords ?? "", icon: "layers" })
        for (const pageInfo of root.pages) {
            result.push({
                section: pageInfo.key,
                key: "",
                label: pageInfo.name,
                keywords: pageInfo.keywords ?? "",
                detail: pageInfo.group,
                description: pageInfo.subtitle,
                icon: pageInfo.icon
            })
        }
        for (let i = 0; i < root.sectionOrder.length; ++i) {
            const sectionKey = root.sectionOrder[i]
            const pageInfo = root.page(sectionKey)
            const entries = root.sectionEntries(sectionKey)
            for (let j = 0; j < entries.length; ++j) {
                const entry = entries[j]
                result.push({
                    section: sectionKey,
                    key: entry.key,
                    label: entry.label,
                    detail: pageInfo?.name ?? sectionKey,
                    description: [entry.heading, entry.detail, entry.keywords].filter(Boolean).join(" "),
                    icon: entry.icon
                })
            }
        }
        // Build the localized index once per catalog change, not per keystroke.
        const aliases = Object.keys(root.aliases).filter(alias => !root.routeAliases[alias])
        const routes = Object.keys(root.routeAliases)
        return result.map(entry => {
            const names = aliases.filter(alias => root.aliases[alias] === entry.section)
            for (const alias of routes) {
                const route = root.routeAliases[alias]
                if (route.page === entry.section && route.control === entry.key)
                    names.push(alias)
            }
            return root.indexEntry(entry, names)
        })
    }

    function indexEntry(entry: var, aliases = []): var {
        const text = root.normalizeSearch([entry.label, entry.detail, entry.description ?? "",
            entry.keywords ?? "", entry.key, entry.section ?? "", aliases.join(" ")].join(" "))
        return Object.assign({}, entry, {
            // Give the page's actual route the same priority in any locale.
            // Its section name occurs in the search corpus of every child.
            searchLabel: root.normalizeSearch(entry.label),
            searchKey: root.normalizeSearch(entry.key || entry.section || ""),
            icon: entry.icon || root.page(entry.section)?.icon || "tune",
            searchText: text, searchTokens: text.split(" ")
        })
    }

    function normalizeSearch(value: string): string {
        return String(value ?? "").replace(/([a-z])([A-Z])/g, "$1 $2")
            .toLowerCase().replace(/ё/g, "е").replace(/wi[-\u2010\u2011 ]fi/g, "wifi")
            .trim().replace(/\s+/g, " ")
    }

    // A single adjacent swap is common when typing quickly. Never fuzzy
    // match short words, and always rank literal results above corrections.
    function transposed(word: string, candidate: string): bool {
        if (word.length < 4 || word.length !== candidate.length)
            return false
        let i = 0
        while (i < word.length && word[i] === candidate[i]) ++i
        return i + 1 < word.length && word[i] === candidate[i + 1]
            && word[i + 1] === candidate[i] && word.slice(i + 2) === candidate.slice(i + 2)
    }

    function rankedSearch(entries: var, value: string): var {
        const query = root.normalizeSearch(value)
        const matches = root.matchWords(entries, query)
        if (matches.length > 0 || query.length < 3)
            return matches
        // Only fall back to the other keyboard layout after a literal miss.
        // Map before normalizing punctuation so "j,jb" still yields "обои".
        const latin = "qwertyuiop[]asdfghjkl;'zxcvbnm,."
        const russian = "йцукенгшщзхъфывапролджэячсмитьбю"
        const from = /[а-я]/.test(query) ? russian : latin
        const to = from === latin ? russian : latin
        const swapped = Array.from(query).map(c => from.includes(c) ? to[from.indexOf(c)] : c).join("")
        return swapped === query ? [] : root.matchWords(entries, root.normalizeSearch(swapped))
    }

    function matchWords(entries: var, query: string): var {
        if (query.length === 0)
            return []
        const words = query.split(" ")
        const ranked = []
        for (let index = 0; index < entries.length; ++index) {
            const entry = entries[index]
            const label = entry.searchLabel
            const key = entry.searchKey
            const text = entry.searchText
            const exact = words.every(word => text.includes(word))
            if (!exact && !words.every(word => text.includes(word)
                    || (word.length >= 4 && entry.searchTokens.some(token => root.transposed(word, token)))))
                continue
            const score = !exact ? 10 : label === query || key === query ? 100
                : label.startsWith(query) ? 80
                : label.includes(query) ? 60
                : words.every(word => label.includes(word)) ? 40 : 20
            ranked.push({ entry: entry, score: score, index: index })
        }
        ranked.sort((a, b) => b.score - a.score || a.index - b.index)
        return ranked.map(match => match.entry)
    }
}
