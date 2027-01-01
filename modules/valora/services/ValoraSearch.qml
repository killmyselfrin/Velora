pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import "ClipboardPrivacy.js" as ClipboardPrivacy
import Quickshell
import Quickshell.Io
import qs.modules.valora.config

Singleton {
    id: root

    function desktopEntry(value: string): var {
        const id = String(value ?? "").trim()
        return id ? DesktopEntries.byId(id) ?? DesktopEntries.heuristicLookup(id) ?? null : null
    }

    readonly property var pinnedApps: {
        if (!ValoraConfig.launcherPinned) return []
        const pinnedIds = Array.from(ValoraConfig.dockPinnedApps ?? []).slice(0, 6)
        const entries = pinnedIds
            .map(id => root.desktopEntry(id))
            .filter(entry => !!entry)
        return entries.length > 0 ? entries : root.applications.slice(0, 6)
    }
    property string query: ""
    property string mathResult: ""
    property list<string> clipboardEntries: []

    // DesktopEntries can contain duplicate ids through aliases. Build one stable
    // application list when the source changes instead of running findIndex for
    // every entry. The normalized search index below is then reused for each
    // keystroke so launcher typing does not repeatedly lowercase comments and
    // keyword arrays for every installed application.
    readonly property var applications: {
        const values = Array.from(DesktopEntries.applications.values)
        const seen = new Set()
        const entries = []
        for (const entry of values) {
            if (!entry)
                continue
            const id = String(entry.id ?? "")
            if (id.length === 0 || seen.has(id))
                continue
            seen.add(id)
            entries.push(entry)
        }
        return entries
    }

    readonly property var indexedApplications: root.applications.map(entry => ({
        entry: entry,
        name: root.normalized(entry.name),
        haystack: root.applicationText(entry)
    }))

    readonly property var destinations: [
        { surface: "wallpaper", name: qsTr("Choose Wallpaper"), iconName: "wallpaper",
            comment: qsTr("Photos, videos and saved collections"), keywords: "background wallpaper image" },
        { surface: "controlCenter", name: qsTr("Control Center"), iconName: "tune",
            comment: qsTr("Sound, brightness and wireless connections"), keywords: "quick settings volume wifi audio bluetooth" },
        { surface: "calendar", name: qsTr("Calendar"), iconName: "calendar_today",
            comment: qsTr("Today and the month ahead"), keywords: "date time calendar" },
        { surface: "mediaOverlay", name: qsTr("Media player"), iconName: "graphic_eq",
            comment: qsTr("Playback and synced lyrics"), keywords: "audio music player lyrics" },
        { surface: "taskManager", name: qsTr("Open Task Manager"), iconName: "browse_activity",
            comment: qsTr("Running processes and memory use"), keywords: "processes cpu ram memory system monitor tasks" },
        { surface: "settings", name: qsTr("Open Settings"), iconName: "settings",
            comment: qsTr("Appearance, desktop and shortcuts"), keywords: "valora preferences config settings настройки" }
    ]

    function destinationResult(item): var {
        return Object.assign({iconType: "material", type: qsTr("Valora action")}, item)
    }

    function navigationResults(needle: string, listed = []): var {
        // An exact destination such as /settings beats "quick settings"
        // in another destination's tags. Preserve the idle order on ties.
        const shown = new Set(listed.map(result => result.surface).filter(Boolean))
        return root.destinations.filter(item => !shown.has(item.surface)).map(item => {
            const name = root.normalized(item.name)
            const haystack = root.normalized([name, item.comment, item.surface, item.keywords].join(" "))
            const score = !needle ? 1 : root.normalized(item.surface) === needle ? 1100
                : root.matchScore({name, haystack}, needle)
            return {item, score}
        }).filter(match => match.score > 0)
            .sort((a, b) => b.score - a.score)
            .map(match => root.destinationResult(match.item))
    }

    readonly property var builtInActions: [
        { name: qsTr("Random Wallpaper"), icon: "casino", command: ["valora", "wallpaper", "random"], keywords: "background random wallpaper" },
        { name: qsTr("Session / Power"), icon: "power_settings_new", command: ["valora", "session"], keywords: "logout reboot shutdown power" },
        { name: qsTr("Lock Session"), icon: "lock", command: ["qs", "-c", "valora", "ipc", "call", "lock", "activate"], keywords: "lock screen security" },
        { name: qsTr("Restart Valora"), icon: "restart_alt", command: ["valora", "restart"], keywords: "reload restart shell" },
        ...ValoraScenes.catalog.map(scene => ({
            name: qsTr("Scene · %1").arg(scene.label),
            icon: scene.icon,
            keywords: "scene profile " + scene.id + " " + scene.keywords,
            active: ValoraScenes.activeSceneId === scene.id,
            execute: () => ValoraScenes.activate(scene.id, "launcher")
        }))
    ]

    // One interpretation of a prefix for typing, mode switching, search and
    // service activation. Pin and action rows share one keyboard selection.
    readonly property var modes: [
        { id: "app", prefix: "", label: qsTr("Apps"), icon: "apps" },
        { id: "action", prefix: "/", label: qsTr("Actions"), icon: "bolt" },
        { id: "command", prefix: ">", label: qsTr("Commands"), icon: "terminal" },
        { id: "calculator", prefix: "=", label: qsTr("Calculator"), icon: "calculate" },
        { id: "clipboard", prefix: ":", label: qsTr("Clipboard"), icon: "content_paste" }
    ]
    readonly property int modeIndex: Math.max(0, modes.findIndex(item => item.prefix === query.trim().charAt(0)))
    readonly property string mode: modes[modeIndex].id
    readonly property string body: query.trim().slice(modes[modeIndex].prefix.length).trim()
    readonly property bool clipboardMode: mode === "clipboard"
    readonly property bool readHistory: clipboardMode && ValoraTools.has("cliphist") && ValoraTools.has("wl-copy")
    readonly property string calculation: mode === "calculator" && ValoraTools.has("qalc") ? body : ""
    property bool mathFailed: false
    readonly property string hint: {
        if (mode === "calculator") {
            if (ValoraTools.ready && !ValoraTools.has("qalc"))
                return qsTr("Install libqalculate to use the calculator.")
            if (mathFailed) return qsTr("Check the expression and try again.")
        } else if (clipboardMode && ValoraTools.ready && !readHistory) {
            return !ValoraTools.has("cliphist") ? qsTr("Install cliphist to see clipboard history.")
                : qsTr("Clipboard unavailable. Check wl-clipboard.")
        }
        return ""
    }
    readonly property var results: root.buildResults()

    onCalculationChanged: {
        calculatorDelay.stop()
        root.mathResult = ""
        root.mathFailed = false
        if (root.calculation)
            calculatorDelay.restart()
        else
            calculator.running = false
    }

    // Load once per visit. Filtering a local snapshot should never spawn
    // one cliphist process per keystroke.
    onReadHistoryChanged: {
        if (root.readHistory)
            clipboardDelay.restart()
        else {
            clipboardDelay.stop()
            clipboardReader.running = false
            root.clipboardEntries = []
        }
    }

    function normalized(value): string {
        return String(value ?? "").toLowerCase().trim()
    }

    function applicationText(entry): string {
        return root.normalized([
            entry.name,
            entry.genericName,
            entry.comment,
            ...(entry.keywords ?? [])
        ].join(" "))
    }

    function matchScore(candidate, needle: string): int {
        const name = candidate.name
        const haystack = candidate.haystack
        if (name === needle)
            return 1000
        if (name.startsWith(needle))
            return 850
        if (name.split(/\s+/).some(word => word.startsWith(needle)))
            return 700
        if (name.includes(needle))
            return 600
        if (haystack.includes(needle))
            return 350

        const tokens = needle.split(/\s+/).filter(token => token.length > 0)
        if (tokens.length > 1 && tokens.every(token => haystack.includes(token)))
            return 250
        return 0
    }

    function executeApplication(entry): void {
        if (!entry)
            return
        if (!entry.runInTerminal) {
            entry.execute()
            return
        }

        // A desktop entry is an argv list. Keep it separate from shell code,
        // including paths containing spaces, quotes or dollar signs.
        const argv = Array.from(entry.command ?? [])
        if (!argv.length) return
        Quickshell.execDetached(["bash", "-c",
            'if command -v xdg-terminal-exec >/dev/null; then exec xdg-terminal-exec "$@"; '
            + 'elif [[ -n "$TERMINAL" ]]; then exec "$TERMINAL" -e "$@"; '
            + 'elif command -v kitty >/dev/null; then exec kitty -e "$@"; else exec foot -e "$@"; fi',
            "valora-terminal", ...argv])
    }

    function applicationResult(entry): var {
        // The installer also provides this desktop entry for other launchers.
        // Keep its pin and search terms but open the native route only once.
        if (entry.id === "valora-settings" || entry.id === "valora-settings.desktop") {
            const settings = root.destinations.find(item => item.surface === "settings")
            return Object.assign(root.destinationResult(settings), {id: entry.id})
        }
        return {
            id: entry.id,
            name: entry.name,
            iconName: entry.icon || "application-x-executable",
            iconType: "system",
            verb: qsTr("OPEN"),
            type: qsTr("App"),
            comment: entry.comment || entry.genericName || "",
            execute: () => root.executeApplication(entry)
        }
    }

    function browseResults(limit: int): var {
        const entries = []
        const seen = new Set()
        for (const group of [root.pinnedApps, root.applications]) {
            for (const app of group) {
                if (!app || seen.has(app.id)) continue
                seen.add(app.id)
                entries.push(root.applicationResult(app))
                if (entries.length >= limit) return entries
            }
        }
        // With no desktop entries only offer passive destinations. Keep
        // Settings reachable even at the smallest configured result limit.
        const navigation = root.navigationResults("", entries)
        if (!entries.length)
            navigation.sort((a, b) => Number(b.surface === "settings") - Number(a.surface === "settings"))
        return entries.concat(navigation.slice(0, Math.min(entries.length ? 4 : limit, limit - entries.length)))
    }

    function appResults(needle: string): var {
        if (needle.length === 0)
            return []

        const matches = []
        for (const candidate of root.indexedApplications) {
            const score = root.matchScore(candidate, needle)
            if (score > 0)
                matches.push({ candidate: candidate, score: score })
        }

        matches.sort((left, right) => right.score - left.score
            || left.candidate.name.localeCompare(right.candidate.name))

        return matches.slice(0, ValoraConfig.launcherResults).map(match => root.applicationResult(match.candidate.entry))
    }

    function gamingActionResults(): var {
        if (ValoraScenes.activeSceneId !== "gaming")
            return []

        const actions = []
        if (ValoraAudio.microphoneReady) {
            actions.push({
                name: qsTr("Microphone"),
                iconName: ValoraAudio.microphoneMuted ? "mic_off" : "mic",
                iconType: "material",
                verb: ValoraAudio.microphoneMuted ? qsTr("UNMUTE") : qsTr("MUTE"),
                type: qsTr("Gaming action"),
                comment: ValoraAudio.sourceName || qsTr("Microphone input"),
                execute: () => ValoraAudio.toggleMicrophoneMute()
            })
        }

        const nextOutput = ValoraAudio.nextOutputName()
        if (nextOutput.length > 0) {
            actions.push({
                name: qsTr("Audio output"),
                iconName: "speaker",
                iconType: "material",
                verb: qsTr("SWITCH"),
                type: qsTr("Gaming action"),
                comment: nextOutput === ValoraAudio.sinkName ? nextOutput
                    : qsTr("%1 → %2").arg(ValoraAudio.sinkName || qsTr("Current output")).arg(nextOutput),
                execute: () => ValoraAudio.cycleDefaultSink()
            })
        }
        return actions.concat([
            {
                name: ValoraRecorder.ownedRecording ? qsTr("Stop recording") : qsTr("Record gameplay"),
                iconName: ValoraRecorder.ownedRecording ? "stop_circle" : "fiber_manual_record",
                iconType: "material",
                verb: ValoraRecorder.ownedRecording ? qsTr("STOP") : qsTr("RECORD"),
                type: qsTr("Gaming action"),
                comment: ValoraRecorder.ownedRecording
                    ? qsTr("Recording · %1").arg(ValoraRecorder.elapsedText)
                    : !ValoraRecorder.available ? qsTr("wf-recorder unavailable")
                    : ValoraRecorder.soundAvailable ? qsTr("Focused monitor with audio")
                    : qsTr("Install libpulse (pactl) for system audio."),
                execute: () => ValoraRecorder.toggleFullscreen(true)
            },
            {
                name: qsTr("Game Mode"),
                iconName: "speed",
                iconType: "material",
                verb: ValoraPerformance.gameModeActive ? qsTr("DISABLE") : qsTr("ENABLE"),
                type: qsTr("Gaming action"),
                comment: qsTr("Performance profile"),
                execute: () => ValoraPerformance.toggleGameMode()
            },
            {
                name: qsTr("Do Not Disturb"),
                iconName: ValoraNotifications.silent ? "notifications_off" : "notifications_active",
                iconType: "material",
                verb: ValoraNotifications.silent ? qsTr("DISABLE") : qsTr("ENABLE"),
                type: qsTr("Gaming action"),
                comment: qsTr("Notification popups"),
                execute: () => ValoraNotifications.silent = !ValoraNotifications.silent
            },
            {
                name: qsTr("Media"),
                iconName: ValoraMedia.isPlaying ? "pause" : "play_arrow",
                iconType: "material",
                verb: ValoraMedia.available
                    ? (ValoraMedia.isPlaying ? qsTr("PAUSE") : qsTr("PLAY"))
                    : qsTr("OPEN"),
                type: qsTr("Gaming action"),
                comment: ValoraMedia.available && ValoraMedia.title.length > 0
                    ? ValoraMedia.title
                    : qsTr("Media overlay"),
                execute: () => {
                    if (ValoraMedia.available)
                        ValoraMedia.togglePlaying()
                    else
                        Quickshell.execDetached(["valora", "media"])
                }
            }
        ])
    }

    function sceneManagementResults(needle: string): var {
        if (needle.length === 0)
            return []

        const actions = []
        actions.push({
            name: ValoraScenes.autoSwitchEnabled ? qsTr("Disable automatic Scenes") : qsTr("Enable automatic Scenes"),
            iconName: ValoraScenes.autoSwitchEnabled ? "auto_awesome" : "auto_awesome_motion",
            iconType: "material",
            verb: ValoraScenes.autoSwitchEnabled ? qsTr("DISABLE") : qsTr("ENABLE"),
            type: qsTr("Scene control"),
            comment: ValoraScenes.autoSwitchEnabled ? qsTr("Automatic app rules enabled") : qsTr("Manual Scene switching only"),
            keywords: "scene auto automatic profile rule switching",
            execute: () => ValoraScenes.setAutoSwitch(!ValoraScenes.autoSwitchEnabled)
        })

        if (ValoraScenes.manualOverride) {
            actions.push({
                name: qsTr("Resume automatic Scene switching"),
                iconName: "resume",
                iconType: "material",
                verb: qsTr("ENABLE"),
                type: qsTr("Scene control"),
                comment: ValoraScenes.activeAppId || qsTr("Clear manual override"),
                keywords: "scene auto resume override rule",
                execute: () => ValoraScenes.clearManualOverride()
            })
        }

        const appId = ValoraScenes.activeAppId
        if (appId.length > 0) {
            for (const scene of ValoraScenes.catalog) {
                const sceneId = scene.id
                actions.push({
                    name: qsTr("Assign %1 to %2").arg(appId).arg(scene.label),
                    iconName: scene.icon,
                    iconType: "material",
                    verb: qsTr("APPLY"),
                    type: qsTr("Scene rule"),
                    comment: qsTr("Exact appId rule"),
                    keywords: `scene assign app rule ${sceneId} ${appId}`,
                    execute: () => ValoraScenes.setRule(appId, "exact", sceneId)
                })
            }
        }

        const activeRule = ValoraScenes.matchingRuleFor(appId)
        if (activeRule && !activeRule.builtin) {
            actions.push({
                name: qsTr("Remove active Scene rule"),
                iconName: "link_off",
                iconType: "material",
                verb: qsTr("REMOVE"),
                type: qsTr("Scene rule"),
                comment: qsTr("%1 match · %2").arg(activeRule.match).arg(activeRule.pattern),
                keywords: `scene remove app rule ${activeRule.match} ${activeRule.pattern}`,
                execute: () => ValoraScenes.removeRule(activeRule.pattern, activeRule.match)
            })
        }

        return actions.filter(action => {
            const haystack = root.normalized(`${action.name} ${action.type} ${action.comment} ${action.keywords}`)
            return haystack.includes(needle)
        })
    }

    function actionResults(needle: string): var {
        if (needle.length === 0) {
            const contextual = root.gamingActionResults()
            if (contextual.length > 0)
                return contextual
        }

        const contextualManagement = root.sceneManagementResults(needle)
        const commands = root.builtInActions
            .filter(action => {
                const haystack = root.normalized(`${action.name} ${action.keywords}`)
                return needle.length === 0 || haystack.includes(needle)
            })
            .map(action => ({
                name: action.name,
                iconName: action.icon,
                iconType: "material",
                verb: action.active ? qsTr("ACTIVE") : (action.execute ? qsTr("APPLY") : qsTr("RUN")),
                type: action.execute ? qsTr("Valora scene") : qsTr("Valora action"),
                comment: action.active ? qsTr("Current scene") : action.execute ? qsTr("Valora scene") : qsTr("Valora action"),
                execute: action.execute ? action.execute : () => Quickshell.execDetached(action.command)
            }))
        const builtIns = root.navigationResults(needle).concat(commands)
        return contextualManagement.concat(builtIns)
    }

    function commandResult(command: string): var {
        if (command.length === 0)
            return []
        return [{
            name: command,
            iconName: "terminal",
            iconType: "material",
            verb: qsTr("RUN"),
            type: qsTr("Shell command"),
            comment: qsTr("Run through your login shell"),
            execute: () => Quickshell.execDetached(["bash", "-lc", command])
        }]
    }

    function calculatorResults(expression: string): var {
        if (expression.length === 0)
            return []
        const answer = root.mathResult
        return [{
            name: answer.length > 0 ? answer : qsTr("Calculating…"),
            iconName: "calculate",
            iconType: "material",
            verb: answer.length > 0 ? qsTr("COPY") : "",
            type: qsTr("Calculator"),
            comment: answer === expression ? "" : expression,
            execute: answer.length > 0 ? () => { Quickshell.clipboardText = answer } : null
        }]
    }

    function clipboardResults(needle: string): var {
        return root.clipboardEntries
            .filter(entry => needle.length === 0 || root.normalized(entry).includes(needle))
            .slice(0, 20)
            .map(entry => ({
                name: entry.replace(/^\s*\d+\s+/, "").slice(0, 180),
                iconName: "content_paste",
                iconType: "material",
                verb: qsTr("COPY"),
                type: qsTr("Clipboard"),
                comment: "",
                execute: () => {
                    const historyId = ClipboardPrivacy.historyId(entry)
                    if (historyId.length > 0) {
                        Quickshell.execDetached(["bash", "-c",
                            "cliphist list | awk -v id=\"$1\" '$1 == id {print; exit}' | cliphist decode | wl-copy",
                            "valora", historyId])
                    }
                }
            }))
    }

    function buildResults(): var {
        const needle = root.normalized(root.body)
        switch (root.mode) {
        case "action": return root.actionResults(needle)
        case "command": return root.commandResult(root.body)
        case "calculator": return !root.mathFailed && root.calculation ? root.calculatorResults(root.calculation) : []
        case "clipboard": return root.readHistory ? root.clipboardResults(needle) : []
        }
        if (!needle) return []
        const apps = root.appResults(needle)
        return apps.concat(root.navigationResults(needle, apps))
    }

    Timer {
        id: calculatorDelay
        interval: 120
        repeat: false
        onTriggered: {
            const expression = root.calculation
            if (!expression)
                return
            if (calculator.running) {
                calculator.running = false
                calculatorDelay.restart()
                return
            }
            calculator.request = expression
            calculator.answer = ""
            calculator.command = ["qalc", "-t", expression]
            calculator.running = true
        }
    }

    Process {
        id: calculator
        property string request
        property string answer
        stdout: StdioCollector {
            onStreamFinished: calculator.answer = text.trim()
        }
        onExited: (exitCode, exitStatus) => {
            if (calculator.request === root.calculation && root.calculation) {
                root.mathFailed = exitCode !== 0 || !calculator.answer
                root.mathResult = root.mathFailed ? "" : calculator.answer
            }
        }
    }

    Timer {
        id: clipboardDelay
        interval: 90
        repeat: false
        onTriggered: {
            if (!root.readHistory) return
            clipboardReader.command = ["bash", "-c", "cliphist list | head -80"]
            clipboardReader.running = true
        }
    }

    Process {
        id: clipboardReader
        stdout: StdioCollector {
            onStreamFinished: {
                root.clipboardEntries = root.readHistory
                    ? text.split("\n").filter(line => ClipboardPrivacy.safePreview(line)) : []
            }
        }
    }
}
