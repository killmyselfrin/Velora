pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import qs.modules.valora.config

Singleton {
    id: root

    readonly property string fallbackFolderPath: ValoraPaths.pictures ? ValoraPaths.join(ValoraPaths.pictures, "Wallpapers") : ""
    readonly property string defaultFolderPath: ValoraConfig.wallpaperDirectory.length > 0
        ? ValoraConfig.wallpaperDirectory
        : ValoraPaths.join(ValoraPaths.bundledWallpaperDirectory, "nature")
    property alias directory: imageFiles.folder
    readonly property string effectiveDirectory: ValoraPaths.cleanPath(imageFiles.folder.toString())
    property bool videosOnly: false
    readonly property var folderModel: videosOnly ? (useSamples ? samples : localVideos) : imageFiles
    readonly property bool useSamples: videosOnly && localVideos.status === FolderListModel.Ready
        && localVideos.count === 0 && (!effectiveSearchQuery || (allVideos.status === FolderListModel.Ready && allVideos.count === 0))
    readonly property string videoPattern: effectiveSearchQuery.trim() ? "*" + effectiveSearchQuery.trim().replace(/\s+/g, "*") + "*" : "*"
    FolderListModel {
        id: allVideos
        folder: root.directory
        showDirs: false
        caseSensitive: false
        nameFilters: root.videoExtensions.map(ext => "*." + ext)
    }
    FolderListModel {
        id: localVideos
        folder: root.directory
        showDirs: false
        caseSensitive: false
        nameFilters: root.videoExtensions.map(ext => root.videoPattern + "." + ext)
        sortField: FolderListModel.Time
    }
    FolderListModel {
        id: samples
        folder: ValoraPaths.fileUrl(ValoraPaths.join(ValoraPaths.bundledWallpaperDirectory, "motion"))
        showDirs: false
        caseSensitive: false
        nameFilters: [root.videoPattern + ".mp4"]
    }
    property string searchQuery: ""
    property string effectiveSearchQuery: ""
    readonly property list<string> videoExtensions: ["mp4", "webm", "mkv", "mov", "avi", "m4v"]
    readonly property list<string> imageExtensions: ["jpg", "jpeg", "png", "webp", "avif", "bmp", "svg"]
    property list<string> wallpapers: []
    property string previewPath: ""
    property string previewScreenName: ""
    property bool videoPreviewPaused: false
    // Poster paths come from the decoder. A symlink can have a different
    // canonical URI, so consumers never reconstruct a cache filename.
    property var generatedVideoPosters: ({})
    readonly property var appliedVideos: [ValoraConfig.wallpaperPath, ...Object.values(ValoraConfig.wallpaperMonitors)]
        .filter(path => root.isVideo(path))
    onAppliedVideosChanged: Qt.callLater(root.refreshAppliedVideos)

    property list<url> folderHistory: []
    property int currentFolderHistoryIndex: -1
    property bool historyNavigationLock: false

    readonly property string matugenPaletteScriptPath: Quickshell.shellPath("scripts/matugen-palette.py")
    property string paletteProbePath: ""
    signal unavailable()
    signal posterAvailable(path: string)

    // Load titles once, on the first visit to the picker. Personal files keep
    // their original names even when they share a basename with a bundled file.
    property var bundledTitles: ({})
    function load(): void {
        if (!catalogFile.path)
            catalogFile.path = ValoraPaths.join(ValoraPaths.bundledWallpaperDirectory, "catalog.json")
    }

    FileView {
        id: catalogFile
        onLoaded: {
            const titles = {}
            try {
                for (const entry of JSON.parse(catalogFile.text())) {
                    if (entry?.file && entry.title)
                        titles[ValoraPaths.join(ValoraPaths.bundledWallpaperDirectory, entry.file)] = entry.title
                }
                root.bundledTitles = titles
            } catch (error) {
                console.warn("[Valora] Cannot read wallpaper titles:", error)
            }
        }
    }

    function displayName(path: string, fileName): string {
        return root.bundledTitles[path] || fileName || path.split("/").pop()
    }

    function isVideo(path: string): bool {
        const clean = ValoraPaths.cleanPath(path).toLowerCase()
        if (!clean.length)
            return false
        return root.videoExtensions.some(extension => clean.endsWith("." + extension))
    }

    function bundledPoster(path: string): string {
        const motion = ValoraPaths.join(ValoraPaths.bundledWallpaperDirectory, "motion")
        return path === motion + "/Aurora.mp4" || path === motion + "/Ember.mp4"
            ? path.slice(0, -4) + ".jpg" : ""
    }

    function generatedVideoPosterUrl(path: string): string {
        const key = ValoraPaths.cleanPath(path)
        return ValoraPaths.fileUrl(root.bundledPoster(key) || root.generatedVideoPosters[key] || "")
    }

    function requestVideoPoster(path: string): void {
        const key = ValoraPaths.cleanPath(path)
        if (!key.startsWith("/") || !root.isVideo(key) || root.bundledPoster(key)
                || posterProcess.batch.includes(key) || posterProcess.pending.includes(key))
            return
        if (posterProcess.selection?.path === key || root.appliedVideos.includes(key))
            posterProcess.pending.unshift(key)
        else
            posterProcess.pending.push(key)
        Qt.callLater(posterProcess.drain)
    }

    function releaseVideoPoster(path: string): void {
        const index = posterProcess.pending.indexOf(path)
        if (index >= 0 && !root.appliedVideos.includes(path) && posterProcess.selection?.path !== path)
            posterProcess.pending.splice(index, 1)
    }

    function refreshAppliedVideos(): void {
        if (ValoraConfig.ready)
            root.appliedVideos.forEach(path => root.requestVideoPoster(path))
    }

    function invalidVideo(path: string): bool {
        return root.generatedVideoPosters[ValoraPaths.cleanPath(path)] === null
    }

    function rememberVideoPoster(key: string, file): void {
        if (root.generatedVideoPosters[key] === file)
            return
        const updated = Object.assign({}, root.generatedVideoPosters)
        updated[key] = file
        const unused = Object.keys(updated).filter(path => !root.appliedVideos.includes(path))
        if (unused.length > 128)
            delete updated[unused[0]]
        root.generatedVideoPosters = updated
        if (file)
            root.posterAvailable(key)
        else if (file === null && root.previewPath === key)
            root.stopPreview()
    }

    function startPreview(path: string, screenName): void {
        const clean = ValoraPaths.cleanPath(path)
        if (clean.length > 0 && !root.invalidVideo(clean)) {
            if (root.previewPath !== clean)
                root.videoPreviewPaused = false
            root.previewScreenName = String(screenName ?? "")
            root.previewPath = clean
        }
    }

    function stopPreview(): void {
        root.previewPath = ""
        root.previewScreenName = ""
        root.videoPreviewPaused = false
    }

    function apply(path: string, screenName = ""): void {
        const clean = ValoraPaths.cleanPath(path)
        if (!clean.length)
            return
        if (!screenName)
            ValoraConfig.wallpaperPath = clean
        else if (Quickshell.screens.some(screen => screen.name === screenName))
            ValoraConfig.setWallpaperForScreen(screenName, clean)
    }

    function select(filePath: string, onFileSelected = null): void {
        const clean = ValoraPaths.cleanPath(filePath)
        posterProcess.selection = null
        if (!clean.length)
            return
        if (!clean.startsWith("/")) {
            root.unavailable()
            return
        }
        const commit = onFileSelected ?? (path => root.apply(path))
        fileProbe.check(clean, path => {
            if (!root.isVideo(path) || root.bundledPoster(path)) {
                commit(path)
                return
            }
            // Also validate native-dialog and IPC selections that have no tile.
            posterProcess.selection = { path, callback: commit }
            root.requestVideoPoster(path)
        })
    }

    function isFavorite(path: string): bool {
        return ValoraConfig.wallpaperFavorites.includes(ValoraPaths.cleanPath(path))
    }

    function toggleFavorite(path: string): void {
        const clean = ValoraPaths.cleanPath(path)
        if (!clean.startsWith("/") || clean.length > 4096)
            return
        const current = ValoraConfig.sanitizeWallpaperPaths(ValoraConfig.wallpaperFavorites)
        const next = current.includes(clean)
            ? current.filter(item => item !== clean)
            : current.concat([clean])
        ValoraConfig.wallpaperFavorites = ValoraConfig.sanitizeWallpaperPaths(next)
    }

    function saveCurrentCollection(): void {
        const path = root.effectiveDirectory
        if (!path.startsWith("/"))
            return
        const current = ValoraConfig.sanitizeWallpaperCollections(ValoraConfig.wallpaperCollections)
        if (current.some(entry => entry.path === path))
            return
        const name = path.split("/").pop() || qsTr("Wallpapers")
        ValoraConfig.wallpaperCollections =
            ValoraConfig.sanitizeWallpaperCollections(current.concat([{ name: name, path: path }]))
    }

    function removeCollection(path): void {
        const target = ValoraPaths.cleanPath(path)
        ValoraConfig.wallpaperCollections = ValoraConfig.wallpaperCollections
            .filter(entry => entry.path !== target)
    }

    function autoAdvance(): void {
        const source = ValoraConfig.wallpaperAutoSource === "favorites"
            ? ValoraConfig.wallpaperFavorites : root.wallpapers
        root.select(root.getRandomWallpaperPath(ValoraConfig.wallpaperPath || ValoraPaths.defaultWallpaperPath, source))
    }

    function randomFromCurrentFolder(screenName = ""): void {
        const previous = ValoraConfig.wallpaperPathForScreen(screenName) || ValoraPaths.defaultWallpaperPath
        root.select(root.getRandomWallpaperPath(previous), path => root.apply(path, screenName))
    }

    function getRandomWallpaperPath(excludePath = "", source = root.wallpapers): string {
        const excluded = ValoraPaths.cleanPath(excludePath)
        const candidates = source.filter(path => path && path !== excluded)
        return candidates.length ? candidates[Math.floor(Math.random() * candidates.length)] : ""
    }

    function setDirectory(path): void {
        const clean = ValoraPaths.cleanPath(path)
        if (clean.length)
            directoryProbe.check(clean.replace(/\/+$/, "") || "/")
    }

    function pushHistory(path): void {
        const resolved = path.toString()
        if (root.folderHistory[root.currentFolderHistoryIndex]?.toString() === resolved)
            return
        root.folderHistory = root.folderHistory.slice(0, root.currentFolderHistoryIndex + 1)
        root.folderHistory.push(path)
        root.currentFolderHistoryIndex = root.folderHistory.length - 1
    }

    function navigateUp(): void {
        if (imageFiles.parentFolder)
            imageFiles.folder = imageFiles.parentFolder
    }

    function navigateBack(): void {
        if (root.currentFolderHistoryIndex <= 0)
            return
        root.currentFolderHistoryIndex--
        root.historyNavigationLock = true
        imageFiles.folder = root.folderHistory[root.currentFolderHistoryIndex]
    }

    function navigateForward(): void {
        if (root.currentFolderHistoryIndex >= root.folderHistory.length - 1)
            return
        root.currentFolderHistoryIndex++
        root.historyNavigationLock = true
        imageFiles.folder = root.folderHistory[root.currentFolderHistoryIndex]
    }

    onSearchQueryChanged: {
        // FolderListModel can rescan a large directory when its nameFilters
        // change. Collapse a typing burst into one filter update instead of
        // forcing a filesystem pass for every key press. Clearing remains
        // immediate so dismissing a query never leaves a stale filtered model.
        if (root.searchQuery.length === 0) {
            searchDebounce.stop()
            root.effectiveSearchQuery = ""
        } else {
            searchDebounce.restart()
        }
    }

    Timer {
        id: searchDebounce
        interval: 220
        repeat: false
        onTriggered: root.effectiveSearchQuery = root.searchQuery
    }

    // A second click can arrive before test(1) finishes. Never attach the
    // old exit status to the new path or hold a discarded page's callback.
    component PathProbe: Process {
        id: probe

        required property string flag
        property var current: null
        property var pending: null
        signal valid(string path)

        function check(path: string, callback = null): void {
            pending = { path, callback }
            runNext()
        }

        function runNext(): void {
            if (current || !pending || running)
                return
            current = pending
            pending = null
            exec(["test", flag, current.path])
        }

        onExited: (exitCode, exitStatus) => {
            const finished = current
            current = null
            if (pending) {
                Qt.callLater(probe.runNext)
                return
            }
            if (!finished || exitCode !== 0) {
                root.unavailable()
                return
            }
            if (finished.callback)
                finished.callback(finished.path)
            else
                probe.valid(finished.path)
        }
    }

    PathProbe {
        id: directoryProbe
        flag: "-d"
        onValid: path => {
            imageFiles.folder = ValoraPaths.fileUrl(path)
            ValoraConfig.wallpaperDirectory = path
        }
    }

    PathProbe {
        id: fileProbe
        flag: "-f"
    }

    FolderListModel {
        id: imageFiles
        folder: ValoraPaths.fileUrl(root.defaultFolderPath)
        caseSensitive: false
        nameFilters: root.imageExtensions.map(extension => {
            const query = root.effectiveSearchQuery.trim().replace(/\s+/g, "*")
            return query.length > 0 ? `*${query}*.${extension}` : `*.${extension}`
        })
        showDirs: true
        showDotAndDotDot: false
        showOnlyReadable: true
        sortField: FolderListModel.Time
        sortReversed: false

        onFolderChanged: {
            if (root.historyNavigationLock) {
                root.historyNavigationLock = false
            } else {
                root.pushHistory(folder)
            }
            const clean = ValoraPaths.cleanPath(folder.toString())
            if (clean.length > 0 && clean !== ValoraConfig.wallpaperDirectory)
                ValoraConfig.wallpaperDirectory = clean
        }

        onCountChanged: root.rebuildWallpaperList()
    }

    function rebuildWallpaperList(): void {
        const next = []
        for (let index = 0; index < imageFiles.count; index++) {
            if (imageFiles.get(index, "fileIsDir"))
                continue
            const path = ValoraPaths.cleanPath(imageFiles.get(index, "filePath") || imageFiles.get(index, "fileURL"))
            if (path.length > 0)
                next.push(path)
        }
        root.wallpapers = next
    }

    // Decode one small local still to establish eligibility before the
    // desktop consumes it. Invalid, removed or unsupported scenes inherit.
    readonly property string sceneWallpaperRequest: String(ValoraScenes.activePolicy?.wallpaperPath ?? "")
    property string rejectedSceneWallpaper: ""
    onSceneWallpaperRequestChanged: rejectedSceneWallpaper = ""
    readonly property string sceneWallpaperPath: sceneStill.status === Image.Ready
        && root.rejectedSceneWallpaper !== root.sceneWallpaperRequest
        && ValoraPaths.cleanPath(sceneStill.source.toString()) === root.sceneWallpaperRequest
        ? root.sceneWallpaperRequest : ""
    function rejectSceneWallpaper(path: string): void {
        if (path === root.sceneWallpaperPath && path)
            root.rejectedSceneWallpaper = path
    }
    Image {
        id: sceneStill
        source: ValoraScenes.validWallpaperPath(root.sceneWallpaperRequest)
            ? ValoraPaths.fileUrl(root.sceneWallpaperRequest) : ""
        sourceSize: Qt.size(64, 64)
        asynchronous: true
        cache: false
        visible: false
    }
    function desktopPathForOutput(outputName: string): string {
        return root.sceneWallpaperPath || ValoraConfig.wallpaperPathForScreen(outputName) || ValoraPaths.defaultWallpaperPath
    }

    property var scenePalette: ({})
    property bool basePaletteDirty: false
    readonly property var effectivePalette: root.sceneWallpaperPath ? (root.scenePalette.palettes ?? ({}))
        : root.basePaletteDirty ? ({}) : ValoraConfig.wallpaperAdaptivePalette
    readonly property color effectiveFlowA: root.sceneWallpaperPath ? (root.scenePalette.primary ?? "#9067b3")
        : ValoraConfig.wallpaperFlowColorA
    readonly property color effectiveFlowB: root.sceneWallpaperPath ? (root.scenePalette.secondary ?? "#ca7e67")
        : ValoraConfig.wallpaperFlowColorB

    onSceneWallpaperPathChanged: {
        root.scenePalette = ({})
        if (root.sceneWallpaperPath || root.basePaletteDirty)
            root.queueWallpaperPalette()
        else
            paletteDebounce.stop()
    }

    // Extract one wallpaper palette after a confirmed wallpaper change, never
    // when hovering a carousel item or during video playback.
    readonly property string paletteSource: ValoraPaths.cleanPath(root.sceneWallpaperPath || ValoraConfig.wallpaperPath || ValoraPaths.defaultWallpaperPath)
    readonly property bool palettePending: paletteDebounce.running || paletteProcess.running
    property bool paletteFailed: false

    function queueWallpaperPalette(): void {
        root.paletteFailed = false
        if (!ValoraConfig.ready
                || (!ValoraConfig.barChromaticFlow && !ValoraConfig.wallpaperAdaptiveTheme)) {
            paletteDebounce.stop()
            return
        }
        // The palette adapter uses the same cached video frame as the picker.
        root.paletteProbePath = root.paletteSource
        if (root.paletteProbePath.length > 0) {
            paletteDebounce.restart()
        } else {
            paletteDebounce.stop()
            root.paletteFailed = true
        }
    }

    Timer {
        id: paletteDebounce
        interval: 350
        repeat: false
        onTriggered: {
            if (paletteProcess.running || !root.paletteProbePath.length)
                return
            paletteProcess.received = false
            paletteProcess.sourcePath = root.paletteSource
            paletteProcess.sceneSource = !!root.sceneWallpaperPath
            paletteProcess.paletteProvider = "matugen"
            paletteProcess.command = ["python3", "-E", root.matugenPaletteScriptPath, paletteProcess.paletteProvider, paletteProcess.sourcePath]
            paletteProcess.running = true
        }
    }

    Process {
        id: paletteProcess
        property string sourcePath: ""
        property string paletteProvider: "matugen"
        property bool sceneSource: false
        property bool received: false
        stdout: SplitParser {
            onRead: data => {
                const value = String(data).trim()
                let result
                try {
                    result = JSON.parse(value)
                } catch (error) {
                    return
                }
                const primary = String(result?.primary ?? "")
                const secondary = String(result?.secondary ?? "")
                if (!/^#[0-9a-fA-F]{6}$/.test(primary) || !/^#[0-9a-fA-F]{6}$/.test(secondary)
                        || !ValoraConfig.ready
                        || (!ValoraConfig.barChromaticFlow && !ValoraConfig.wallpaperAdaptiveTheme)
                        || paletteProcess.sourcePath !== root.paletteSource
                        || paletteProcess.sceneSource !== !!root.sceneWallpaperPath
                        || paletteProcess.paletteProvider !== ValoraConfig.wallpaperPaletteProvider)
                    return
                // Persist the two-color Bar Chromatic Flow pair and the complete
                // Material You role maps consumed by the shared theme resolver.
                paletteProcess.received = true
                root.paletteFailed = false
                const palettes = ValoraConfig.sanitizeWallpaperPalette(result?.palettes ?? {})
                if (paletteProcess.sceneSource) {
                    root.scenePalette = { primary: primary.toLowerCase(), secondary: secondary.toLowerCase(), palettes: palettes }
                } else {
                    ValoraConfig.wallpaperFlowColorA = primary.toLowerCase()
                    ValoraConfig.wallpaperFlowColorB = secondary.toLowerCase()
                    ValoraConfig.wallpaperAdaptivePalette = palettes
                    root.basePaletteDirty = false
                }
            }
        }
        onExited: (code, status) => {
            if (!paletteProcess.received && paletteProcess.sourcePath === root.paletteSource
                    && paletteProcess.sceneSource === !!root.sceneWallpaperPath
                    && paletteProcess.paletteProvider === ValoraConfig.wallpaperPaletteProvider)
                root.paletteFailed = true
            // An old sampling process may finish after the user applies a
            // new wallpaper. Ignore stale stdout and sample the new source.
            if ((ValoraConfig.barChromaticFlow || ValoraConfig.wallpaperAdaptiveTheme)
                    && (root.sceneWallpaperPath || root.basePaletteDirty || !paletteProcess.sceneSource)
                    && (paletteProcess.sourcePath !== root.paletteSource
                        || paletteProcess.sceneSource !== !!root.sceneWallpaperPath
                        || paletteProcess.paletteProvider !== ValoraConfig.wallpaperPaletteProvider))
                root.queueWallpaperPalette()
        }
    }

    // Whole-shell audition is explicitly requested, unlike thumbnail hover.
    // It uses the same local-only adapter but never persists its result. At
    // most one sampler is running and only the latest request may publish.
    property string studioPreviewPath: ""
    property var studioPreviewPalette: ({})
    property bool studioPreviewFailed: false
    property int studioPreviewRevision: 0
    readonly property bool studioPreviewPending: studioPreviewPath.length > 0
        && (studioPaletteDebounce.running || studioPaletteProcess.running)
        && !studioPreviewFailed && !studioPreviewPalette.primary

    function auditionPalette(path: string): void {
        const clean = ValoraPaths.cleanPath(path)
        if (!clean.startsWith("/") || clean === root.studioPreviewPath)
            return
        ++root.studioPreviewRevision
        root.studioPreviewPath = clean
        root.studioPreviewPalette = ({})
        root.studioPreviewFailed = false
        studioPaletteDebounce.restart()
    }

    function cancelPaletteAudition(): void {
        ++root.studioPreviewRevision
        root.studioPreviewPath = ""
        root.studioPreviewPalette = ({})
        root.studioPreviewFailed = false
        studioPaletteDebounce.stop()
    }

    Timer {
        id: studioPaletteDebounce
        interval: 380
        repeat: false
        onTriggered: studioPaletteProcess.drain()
    }

    Process {
        id: studioPaletteProcess
        property int revision: -1
        property bool received: false
        function drain(): void {
            if (running || !root.studioPreviewPath.length
                    || revision === root.studioPreviewRevision)
                return
            revision = root.studioPreviewRevision
            received = false
            command = ["python3", "-E", root.matugenPaletteScriptPath,
                       "matugen", root.studioPreviewPath]
            running = true
        }
        stdout: SplitParser {
            onRead: data => {
                if (studioPaletteProcess.revision !== root.studioPreviewRevision
                        || !root.studioPreviewPath.length)
                    return
                let result
                try { result = JSON.parse(String(data).trim()) } catch (_) { return }
                const primary = String(result?.primary ?? "")
                const secondary = String(result?.secondary ?? "")
                if (!/^#[0-9a-fA-F]{6}$/.test(primary) || !/^#[0-9a-fA-F]{6}$/.test(secondary))
                    return
                studioPaletteProcess.received = true
                root.studioPreviewPalette = {
                    primary: primary.toLowerCase(), secondary: secondary.toLowerCase(),
                    palettes: ValoraConfig.sanitizeWallpaperPalette(result?.palettes ?? {})
                }
            }
        }
        onExited: {
            if (revision === root.studioPreviewRevision) {
                if (!received && root.studioPreviewPath.length > 0)
                    root.studioPreviewFailed = true
            } else if (root.studioPreviewPath.length && !studioPaletteDebounce.running) {
                Qt.callLater(studioPaletteProcess.drain)
            }
        }
    }

    // One sequential decoder. Bound each invocation even if the user scrolls
    // through hundreds of videos or closes the picker during the first batch.
    Process {
        id: posterProcess
        property var pending: []
        property var batch: []
        property var selection: null

        function complete(path: string, poster: string, invalid: bool): void {
            root.rememberVideoPoster(path, invalid ? null : poster)
            if (selection?.path !== path)
                return
            const callback = selection.callback
            selection = null
            // A missing CLI or unwritable cache need not prevent Qt playback.
            if (!invalid)
                callback(path)
        }

        function drain(): void {
            if (running || batch.length || !pending.length)
                return
            batch = pending.splice(0, 4)
            command = ["python3", "-E", Quickshell.shellPath("scripts/thumbnails/thumbgen.py"),
                       "--posters"].concat(batch)
            running = true
        }

        stdout: SplitParser {
            onRead: data => {
                try {
                    const result = JSON.parse(data)
                    const index = posterProcess.batch.indexOf(result.source)
                    if (index < 0 || typeof result.poster !== "string")
                        return
                    posterProcess.batch.splice(index, 1)
                    posterProcess.complete(result.source, result.poster, result.invalid === true)
                } catch (error) {
                    console.warn("[Valora] Invalid wallpaper poster response")
                }
            }
        }

        onExited: {
            for (const path of batch)
                posterProcess.complete(path, "", false)
            batch = []
            Qt.callLater(posterProcess.drain)
        }
    }

    Connections {
        target: ValoraConfig
        function onWallpaperPaletteProviderChanged(): void { root.queueWallpaperPalette() }
        function onWallpaperAdaptiveThemeChanged(): void { root.queueWallpaperPalette() }
        function onWallpaperPathChanged(): void {
            if (root.sceneWallpaperPath) root.basePaletteDirty = true
            else root.queueWallpaperPalette()
        }
        function onBarChromaticFlowChanged(): void { root.queueWallpaperPalette() }
        function onReadyChanged(): void {
            root.refreshAppliedVideos()
            root.queueWallpaperPalette()
        }
        function onWallpaperDirectoryChanged(): void {
            const configured = ValoraConfig.wallpaperDirectory
            if (configured.length > 0 && ValoraPaths.cleanPath(imageFiles.folder.toString()) !== configured)
                root.setDirectory(configured)
        }
    }

    IpcHandler {
        target: "valoraWallpapers"

        function apply(path: string): void { root.select(path) }
        function random(): void { root.randomFromCurrentFolder() }
    }

    Component.onCompleted: {
        root.folderHistory = [imageFiles.folder]
        root.currentFolderHistoryIndex = 0
        root.rebuildWallpaperList()
        root.refreshAppliedVideos()
        if (ValoraConfig.ready)
            root.queueWallpaperPalette()
    }
}
