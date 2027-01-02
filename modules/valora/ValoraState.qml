pragma Singleton

import QtQuick

// Valora-owned cross-surface state. All ephemeral product state lives here;
// the active runtime has no legacy global-state bridge. Surface identity and
// exclusivity rules are described by ValoraSurfaceRegistry rather than being
// repeated as switch tables across the shell.
QtObject {
    id: root

    property bool launcherOpen: false
    // Drives only the island's extension. The launcher retains ownership
    // of keyboard focus and the panel animation, including reversals.
    property real launcherReveal: 0
    // Output-local island widths, never native window objects. The actual
    // bar publishes geometry; Search does not guess it from the configured
    // size. Release the entry when its layer is destroyed.
    property var launcherIslandWidths: ({})
    function setLauncherIslandWidth(output: string, width: real): void {
        if (!output.length) return
        const value = Number.isFinite(width) ? Math.max(0, width) : 0
        if ((launcherIslandWidths[output] ?? 0) === value) return
        const next = Object.assign({}, launcherIslandWidths)
        if (value > 0) next[output] = value
        else delete next[output]
        launcherIslandWidths = next
    }
    // The launcher loads asynchronously. Pass just the requested mode
    // across that boundary, never clipboard entries or the previous query.
    property bool launcherClipboardRequested: false
    onLauncherOpenChanged: if (!launcherOpen) launcherClipboardRequested = false

    function openClipboardSearch(): void {
        if (root.screenLocked)
            return
        root.launcherClipboardRequested = true
        root.setPrimaryOpen("launcher", true)
    }

    property bool mediaOverlayOpen: false
    property string mediaOverlayOutput: ""
    property bool calendarOpen: false
    property bool wallpaperSelectorOpen: false
    property var wallpaperRequest: null
    onWallpaperSelectorOpenChanged: if (!wallpaperSelectorOpen) wallpaperRequest = null

    function openWallpaperMenu(output: string, fromFile: bool): void {
        if (root.screenLocked)
            return
        root.wallpaperRequest = { output, fromFile }
        root.setPrimaryOpen("wallpaper", true)
    }

    property bool overviewOpen: false

    property bool barOpen: true
    signal focusPowerActions()
    property bool controlCenterOpen: false
    // A bar invocation owns its destination and logical position, independent
    // of keyboard focus. The visible panel retains a snapshot during exit.
    property var controlCenterRequest: null
    onControlCenterOpenChanged: if (!controlCenterOpen) controlCenterRequest = null

    function showControlCenter(output: string, anchor, section: string, keepOpen = false): void {
        if (root.screenLocked)
            return
        const destination = ["controls", "media", "activity"].includes(section) ? section : "controls"
        const previous = root.controlCenterRequest
        if (!keepOpen && root.controlCenterOpen && previous?.output === output
                && previous?.anchor?.module === anchor?.module && previous?.section === destination) {
            root.setPrimaryOpen("controlCenter", false)
            return
        }
        root.controlCenterRequest = { output: output, anchor: anchor, section: destination }
        root.setPrimaryOpen("controlCenter", true)
    }

    property bool radioPanelOpen: false
    property string radioPanelMode: "wifi"
    property string radioPanelOutput: ""
    property int radioPanelBarInset: 0

    function setRadioPanelMode(mode: string): void {
        if (mode === "wifi" || mode === "bluetooth")
            root.radioPanelMode = mode
    }

    function showRadioPicker(mode: string, output: string, barInset: int): void {
        if (root.screenLocked || (mode !== "wifi" && mode !== "bluetooth"))
            return
        if (root.radioPanelOpen && mode === root.radioPanelMode && output === root.radioPanelOutput) {
            root.setPrimaryOpen("radioPanel", false)
            return
        }
        root.setRadioPanelMode(mode)
        root.radioPanelOutput = output
        root.radioPanelBarInset = Math.max(0, barInset)
        root.setPrimaryOpen("radioPanel", true)
    }
    property bool overlayOpen: false
    property bool regionSelectorOpen: false
    property bool screenTranslatorOpen: false
    property bool oskOpen: false
    property bool settingsOpen: false
    property bool sessionOpen: false
    property bool taskManagerOpen: false
    property bool osdOpen: false
    property bool screenLocked: false
    property bool authenticating: false
    property bool superDown: false

    property bool desktopMenuOpen: false
    property var desktopMenuScreen: null
    property real desktopMenuX: 0
    property real desktopMenuY: 0
    // Blank desktop clicks leave widgetId empty. Widget context actions target
    // the originating output rather than whichever monitor has focus later.
    property string desktopMenuWidgetId: ""

    function openDesktopMenu(screen, x: real, y: real, widgetId = ""): void {
        if (!screen || root.screenLocked)
            return
        root.desktopMenuScreen = screen
        root.desktopMenuX = x
        root.desktopMenuY = y
        root.desktopMenuWidgetId = widgetId
        root.setPrimaryOpen("desktopMenu", true)
    }

    // Transient on-desktop widget editing; placements remain in ValoraConfig.
    readonly property int focusDuration: 1500
    property double focusDeadline: 0
    property int focusRemaining: focusDuration
    property bool focusPaused: false
    property double focusNow: Date.now()
    readonly property bool focusCounting: focusDeadline > 0
    readonly property bool focusSessionActive: focusCounting || focusPaused
    readonly property int focusSeconds: focusCounting
        ? Math.max(0, Math.ceil((focusDeadline - focusNow) / 1000)) : focusRemaining
    readonly property string focusTime: String(Math.floor(focusSeconds / 60)).padStart(2, "0")
        + ":" + String(focusSeconds % 60).padStart(2, "0")
    // One deadline-driven clock for desktop widgets, notifications and every
    // output's Context Island. No periodic work outside a running session.
    property Timer focusClock: Timer {
        repeat: true
        interval: 1000
        running: root.focusCounting
        onTriggered: root.refreshFocusClock(Date.now())
    }

    function refreshFocusClock(now: double): void {
        root.focusNow = now
        if (root.focusCounting && now >= root.focusDeadline)
            root.resetFocus()
    }

    function toggleFocus(): void {
        if (root.screenLocked)
            return
        const now = Date.now()
        root.refreshFocusClock(now)
        if (root.focusCounting) {
            root.focusRemaining = root.focusSeconds
            root.focusPaused = true
            root.focusDeadline = 0
        } else {
            root.focusPaused = false
            root.focusDeadline = now + (root.focusRemaining || root.focusDuration) * 1000
        }
    }

    function resetFocus(): void {
        root.focusRemaining = root.focusDuration
        root.focusPaused = false
        root.focusDeadline = 0
    }
    property bool desktopWidgetEditMode: false
    property string desktopWidgetEditScreenName: ""
    property string desktopWidgetEditWidgetId: "clock"

    function beginWidgetEditing(output: string, widgetId: string): void {
        if (!output || root.screenLocked || root.authenticating)
            return
        root.desktopWidgetEditScreenName = output
        root.desktopWidgetEditWidgetId = widgetId
        root.desktopWidgetEditMode = true
        root.closePrimarySurfaces("")
    }

    function surfaceOpen(name: string): bool {
        const stateProperty = ValoraSurfaceRegistry.stateProperty(name)
        if (!stateProperty)
            return false
        return !!root[stateProperty]
    }

    function setSurfaceOpen(name: string, open: bool): void {
        const id = ValoraSurfaceRegistry.normalizeId(name)
        const metadata = ValoraSurfaceRegistry.definition(id)
        if (!metadata || !metadata.stateProperty) {
            console.warn("[ValoraState] Unknown surface:", name)
            return
        }

        if (metadata.kind === "primary") {
            if (open)
                root.closePrimarySurfaces(id)
            root[metadata.stateProperty] = open
            return
        }

        if (metadata.kind === "transient") {
            if (open && metadata.closePrimaryOnOpen === true)
                root.closePrimarySurfaces("")
            root[metadata.stateProperty] = open
            return
        }

        console.warn("[ValoraState] Surface has no state policy:", id)
    }

    function toggleSurface(name: string): void {
        const id = ValoraSurfaceRegistry.normalizeId(name)
        if (!id) {
            console.warn("[ValoraState] Unknown surface:", name)
            return
        }
        root.setSurfaceOpen(id, !root.surfaceOpen(id))
    }

    function primaryOpen(name: string): bool {
        if (!ValoraSurfaceRegistry.isPrimary(name))
            return false
        return root.surfaceOpen(name)
    }

    function closePrimarySurfaces(except: string): void {
        const keep = ValoraSurfaceRegistry.normalizeId(except)
        const ids = ValoraSurfaceRegistry.primarySurfaceIds
        for (let i = 0; i < ids.length; ++i) {
            const id = ids[i]
            if (id === keep)
                continue
            const stateProperty = ValoraSurfaceRegistry.stateProperty(id)
            if (stateProperty)
                root[stateProperty] = false
        }
    }

    function setPrimaryOpen(name: string, open: bool): void {
        const id = ValoraSurfaceRegistry.normalizeId(name)
        if (!id || !ValoraSurfaceRegistry.isPrimary(id)) {
            console.warn("[ValoraState] Unknown primary surface:", name)
            return
        }
        root.setSurfaceOpen(id, open)
    }

    function togglePrimary(name: string): void {
        const id = ValoraSurfaceRegistry.normalizeId(name)
        if (!id || !ValoraSurfaceRegistry.isPrimary(id)) {
            console.warn("[ValoraState] Unknown primary surface:", name)
            return
        }
        root.toggleSurface(id)
    }

    function toggleAction(name: string): void {
        if (!name || name === "none")
            return

        const id = ValoraSurfaceRegistry.normalizeId(name)
        if (!id) {
            console.warn("[ValoraState] Unknown transient action:", name)
            return
        }
        root.toggleSurface(id)
    }

    function closeTransientSurfaces(): void {
        root.closePrimarySurfaces("")

        const ids = ValoraSurfaceRegistry.transientSurfaceIds
        for (let i = 0; i < ids.length; ++i) {
            const stateProperty = ValoraSurfaceRegistry.stateProperty(ids[i])
            if (stateProperty)
                root[stateProperty] = false
        }
    }
}
