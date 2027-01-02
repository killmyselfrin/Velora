pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // Only the visible player requests color work. A track change while the
    // overlay is closed must not launch Python or make a network request.
    property string artwork: ""
    readonly property string requestedSource: {
        const value = artwork.trim()
        return value.length <= 8192 && /^(?:file:|https?:\/\/|\/)/i.test(value) ? value : ""
    }
    property string currentSource: ""
    property string accentHex: ""
    readonly property bool busy: extractor.running
    readonly property bool available: /^#[0-9a-fA-F]{6}$/.test(accentHex)
    readonly property color accent: available ? accentHex : "transparent"

    readonly property int cacheLimit: 32
    readonly property var cache: new Map()

    onRequestedSourceChanged: {
        debounce.stop()
        accentHex = cache.get(requestedSource) ?? ""
        if (requestedSource && !available && !busy)
            debounce.restart()
    }

    function startExtraction(): void {
        if (busy || !requestedSource || available)
            return
        currentSource = requestedSource
        // MPRIS artwork URLs can include private paths and signed parameters.
        // Use the child's pipe rather than exposing the URL in the process list.
        extractor.stdinEnabled = true
        extractor.exec(["python3", Quickshell.shellPath("scripts/cover-accent.py"), "--stdin"])
        extractor.write(currentSource + "\n")
        extractor.stdinEnabled = false
    }

    function applyResult(source: string, payload: string): void {
        const value = payload.trim()
        if (!source || !/^#[0-9a-fA-F]{6}$/.test(value))
            return
        cache.set(source, value)
        if (cache.size > cacheLimit)
            cache.delete(cache.keys().next().value)
        if (source === requestedSource)
            accentHex = value
    }

    Timer {
        id: debounce
        interval: 180
        repeat: false
        onTriggered: root.startExtraction()
    }

    Process {
        id: extractor
        stdout: StdioCollector { id: result }

        onExited: exitCode => {
            const completed = root.currentSource
            root.currentSource = ""
            if (exitCode === 0)
                root.applyResult(completed, result.text)
            if (completed !== root.requestedSource && root.requestedSource && !root.available)
                debounce.restart()
        }
    }
}
