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
    readonly property list<string> videoExtensions: ["mp4", "webm", "mkv", "mov", "avi"]
    readonly property list<string> imageExtensions: ["jpg", "jpeg", "png", "webp", "avif", "bmp", "svg"]
    property list<string> wallpapers: []
    property string previewPath: ""
    property string previewScreenName: ""
    property bool videoPreviewPaused: false
    // Exact thumbnail locations reported by the existing Python generator.
    // Keep only video posters in memory; their URI may differ from an
    // independently calculated QML hash when browsing a symlinked folder.
    property var generatedVideoPosters: ({})

    property list<url> folderHistory: []
    property int currentFolderHistoryIndex: -1
    property bool historyNavigationLock: false

    readonly property string thumbgenScriptPath: Quickshell.shellPath("scripts/thumbnails/thumbgen.sh")
    readonly property string magickThumbnailScriptPath: Quickshell.shellPath("scripts/thumbnails/generate-thumbnails-magick.sh")
    readonly property string paletteScriptPath: Quickshell.shellPath("scripts/wallpaper-palette.py")
    readonly property string matugenPaletteScriptPath: Quickshell.shellPath("scripts/matugen-palette.py")
    property string paletteProbePath: ""
    readonly property bool thumbnailGenerationRunning: thumbnailProcess.running
    property real thumbnailGenerationProgress: 0

    signal unavailable()
    signal thumbnailGenerated(directory: string)
    signal thumbnailGeneratedFile(filePath: string)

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

    function generatedVideoPosterUrl(path: string): string {
        const bundled = ValoraPaths.join(ValoraPaths.bundledWallpaperDirectory, "motion")
        const clean = ValoraPaths.cleanPath(path)
        if (clean === bundled + "/Aurora.mp4" || clean === bundled + "/Ember.mp4")
            return ValoraPaths.fileUrl(clean.slice(0, -4) + ".jpg")
        const stored = root.generatedVideoPosters[ValoraPaths.cleanPath(path)] ?? ""
        return ValoraPaths.fileUrl(stored)
    }

    function rememberVideoPoster(path: string, location: string): void {
        const key = ValoraPaths.cleanPath(path)
        const file = ValoraPaths.cleanPath(location)
        if (!root.isVideo(key) || !file.length || root.generatedVideoPosters[key] === file)
            return
        // Publish a new object to trigger Qt bindings for existing delegates.
        const updated = Object.assign({}, root.generatedVideoPosters)
        updated[key] = file
        root.generatedVideoPosters = updated
        if (key === ValoraConfig.wallpaperPath && (ValoraConfig.wallpaperAdaptiveTheme || ValoraConfig.barChromaticFlow))
            root.queueWallpaperPalette()
    }

    function startPreview(path: string, screenName): void {
        const clean = ValoraPaths.cleanPath(path)
        if (clean.length > 0) {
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
        if (clean.length)
            fileProbe.check(clean, onFileSelected)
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

    function generateThumbnail(size: string): void {
        if (!["normal", "large", "x-large", "xx-large"].includes(size))
            throw new Error("Invalid thumbnail size")
        if (root.effectiveDirectory.length === 0)
            return

        thumbnailProcess.directory = root.effectiveDirectory
        root.thumbnailGenerationProgress = 0
        thumbnailProcess.command = [
            "bash", "-c",
            `bash \"${root.thumbgenScriptPath}\" --size ${size} --machine_progress -d \"${root.effectiveDirectory}\" || \"${root.magickThumbnailScriptPath}\" --size ${size} -d \"${root.effectiveDirectory}\"`
        ]
        thumbnailProcess.running = true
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
        onValid: path => root.apply(path)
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

    // Extract one wallpaper palette after a confirmed wallpaper change, never
    // when hovering a carousel item or during video playback.
    readonly property string paletteSource: ValoraPaths.cleanPath(ValoraConfig.wallpaperPath || ValoraPaths.defaultWallpaperPath)
    readonly property bool palettePending: paletteDebounce.running || paletteProcess.running
    property bool paletteFailed: false

    function queueWallpaperPalette(): void {
        root.paletteFailed = false
        if (!ValoraConfig.ready
                || (!ValoraConfig.barChromaticFlow && !ValoraConfig.wallpaperAdaptiveTheme)) {
            paletteDebounce.stop()
            return
        }
        // Extract one representative frame directly from a video when its
        // poster has not been requested by the picker. This also works at
        // login and for wallpapers applied by another entry point.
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
            paletteProcess.sourcePath = root.paletteProbePath
            paletteProcess.paletteProvider = "matugen"
            paletteProcess.command = ["python3", "-E", root.matugenPaletteScriptPath, paletteProcess.paletteProvider, paletteProcess.sourcePath]
            paletteProcess.running = true
        }
    }

    Process {
        id: paletteProcess
        property string sourcePath: ""
        property string paletteProvider: "matugen"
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
                        || paletteProcess.paletteProvider !== ValoraConfig.wallpaperPaletteProvider)
                    return
                // Persist the two-color Bar Chromatic Flow pair and the complete
                // Material You role maps consumed by the shared theme resolver.
                paletteProcess.received = true
                root.paletteFailed = false
                ValoraConfig.wallpaperFlowColorA = primary.toLowerCase()
                ValoraConfig.wallpaperFlowColorB = secondary.toLowerCase()
                ValoraConfig.wallpaperAdaptivePalette = ValoraConfig.sanitizeWallpaperPalette(result?.palettes ?? {})
            }
        }
        onExited: (code, status) => {
            if (!paletteProcess.received && paletteProcess.sourcePath === root.paletteSource
                    && paletteProcess.paletteProvider === ValoraConfig.wallpaperPaletteProvider)
                root.paletteFailed = true
            // An old sampling process may finish after the user applies a
            // new wallpaper. Ignore stale stdout and sample the new source.
            if ((ValoraConfig.barChromaticFlow || ValoraConfig.wallpaperAdaptiveTheme)
                    && (paletteProcess.sourcePath !== root.paletteSource
                        || paletteProcess.paletteProvider !== ValoraConfig.wallpaperPaletteProvider))
                root.queueWallpaperPalette()
        }
    }

    Connections {
        target: ValoraConfig
        function onWallpaperPaletteProviderChanged(): void {
            if (ValoraConfig.ready)
                root.queueWallpaperPalette()
        }
        function onWallpaperAdaptiveThemeChanged(): void {
            if (ValoraConfig.ready)
                root.queueWallpaperPalette()
        }
    }

    Process {
        id: thumbnailProcess
        property string directory: ""

        stdout: SplitParser {
            onRead: data => {
                let match = data.match(/PROGRESS (\d+)\/(\d+)/)
                if (match) {
                    const completed = Number(match[1])
                    const total = Number(match[2])
                    root.thumbnailGenerationProgress = total > 0 ? completed / total : 0
                }
                match = data.match(/FILE (.+)/)
                if (match)
                    root.thumbnailGeneratedFile(match[1])
                match = data.match(/^THUMBNAIL ([^\t]+)\t([^\r\n]+)/)
                if (match)
                    root.rememberVideoPoster(match[1], match[2])
            }
        }

        onExited: (exitCode, exitStatus) => root.thumbnailGenerated(thumbnailProcess.directory)
    }

    Connections {
        target: ValoraConfig
        function onWallpaperPathChanged(): void {
            root.queueWallpaperPalette()
        }
        function onBarChromaticFlowChanged(): void { root.queueWallpaperPalette() }
        function onReadyChanged(): void { root.queueWallpaperPalette() }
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
        if (ValoraConfig.ready)
            root.queueWallpaperPalette()
    }
}
