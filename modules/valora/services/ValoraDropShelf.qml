pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.valora.config

// Native transient drag/drop shelf backend. The shelf intentionally owns only
// session state: stale file paths should not survive a shell restart.
Singleton {
    id: root

    property var items: []
    property int maxItems: 30
    property bool open: false
    property real positionX: 20
    property real positionY: 220
    property string targetScreenName: ""

    property string message: ""

    function report(text: string): void {
        root.message = text
        hideMessage.restart()
    }

    Timer {
        id: hideMessage
        interval: 2600
        onTriggered: root.message = ""
    }

    function addItems(urls): bool {
        const next = Array.from(root.items)
        for (const url of Array.from(urls ?? [])) {
            const path = ValoraPaths.cleanPath(url)
            if (path.startsWith("/") && !next.includes(path) && next.length < root.maxItems)
                next.push(path)
        }
        if (next.length === root.items.length) return false
        root.items = next
        return true
    }

    function removeAt(index: int): void {
        if (index < 0 || index >= root.items.length)
            return
        const next = root.items.slice()
        next.splice(index, 1)
        root.items = next
    }

    function showOnScreen(urls, x: real, y: real, screenName): void {
        root.addItems(urls)
        if (Number.isFinite(Number(x)))
            root.positionX = Number(x)
        if (Number.isFinite(Number(y)))
            root.positionY = Number(y)
        root.targetScreenName = String(screenName ?? "")
        root.open = true
    }

    function openPath(value): void {
        const path = ValoraPaths.cleanPath(value)
        if (path.length > 0)
            Quickshell.execDetached(["xdg-open", path])
    }

    function revealPath(value): void {
        const path = ValoraPaths.cleanPath(value)
        if (path.length > 0)
            Quickshell.execDetached(["xdg-open", ValoraPaths.parentDirectory(path)])
    }

    function copyPaths(paths): void {
        if (writer.running || !paths?.length) return
        if (!ValoraTools.has("wl-copy")) {
            root.report(qsTr("Clipboard unavailable. Check wl-clipboard."))
            return
        }
        // text/uri-list uses CRLF. Never put the path list in a shell command
        // or in the process arguments. Escape each native filename exactly once.
        const urls = paths.map(path => ValoraPaths.fileUrl(path)).filter(url => url.length > 0)
        if (!urls.length) return
        writer.stdinEnabled = true
        writer.exec(["wl-copy", "--type", "text/uri-list"])
        writer.write(urls.join("\r\n") + "\r\n")
        writer.stdinEnabled = false
    }

    Process {
        id: writer
        onExited: (exitCode, exitStatus) => root.report(exitCode === 0
            ? qsTr("Copied") : qsTr("Clipboard unavailable. Check wl-clipboard."))
    }

    function clear(): void {
        root.items = []
        root.hide()
    }

    function hide(): void {
        root.open = false
        root.message = ""
    }
}
