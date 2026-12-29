pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

// One preference, one catalog and one change notification for the shell.
// The installer merges translation fragments before it activates a runtime.
Singleton {
    id: root

    property string language: "en_US"
    property bool ready: false
    property bool chosen: false
    property bool saveFailed: false
    property bool catalogFailed: false
    property var russian: ({})
    readonly property var supportedLanguages: [
        { code: "en_US", nativeName: "English" },
        { code: "ru_RU", nativeName: "Русский" }
    ]

    function normalizeLanguage(value: string): string {
        return String(value ?? "").trim().toLowerCase().startsWith("ru") ? "ru_RU" : "en_US"
    }

    function apply(code: string): void {
        root.language = root.normalizeLanguage(code)
        Qt.uiLanguage = root.language
        root.ready = true
    }

    function setLanguage(value: string): void {
        const code = root.normalizeLanguage(value)
        if (root.chosen && code === root.language && !root.saveFailed) return
        root.saveFailed = false
        root.apply(code)
        preference.setText(code + "\n")
    }

    function tr(source: string): string {
        const key = String(source ?? "")
        if (root.language !== "ru_RU") return key
        const value = root.russian[key]
        return typeof value === "string" ? value : key
    }

    FileView {
        id: catalog
        path: Quickshell.shellPath("translations/ru_RU.json")
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const entries = JSON.parse(catalog.text())
                if (entries === null || typeof entries !== "object" || Array.isArray(entries))
                    throw new Error("Expected a translation catalog")
                root.russian = entries
                root.catalogFailed = false
            } catch (error) {
                root.catalogFailed = true
                console.warn("[ValoraLocale] Invalid catalog", error)
            }
        }
        onLoadFailed: root.catalogFailed = true
    }

    FileView {
        id: preference
        path: ValoraPaths.configDirectory + "/language"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            root.chosen = true
            root.saveFailed = false
            root.apply(preference.text())
        }
        onLoadFailed: error => {
            root.chosen = false
            if (error !== FileViewError.FileNotFound)
                console.warn("[ValoraLocale] Cannot read language preference", error)
            root.apply("en_US")
        }
        onSaved: root.chosen = true
        onSaveFailed: error => {
            root.saveFailed = true
            console.warn("[ValoraLocale] Cannot save language preference", error)
        }
    }
}
