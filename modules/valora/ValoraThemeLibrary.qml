pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.modules.valora.config
import "config/ThemeDesign.js" as ThemeDesign

Singleton {
    id: root

    property var userPresets: []
    readonly property var presets: root.userPresets

    readonly property var requiredTokens: [
        "background", "backgroundElevated", "surface", "surfaceRaised", "surfaceDeep",
        "surfaceSubtle", "surfaceHover", "surfacePressed", "border", "borderStrong",
        "borderFaint", "highlight", "text", "textMuted", "textFaint", "accent",
        "accentSecondary", "accentBlue", "success", "warning", "critical", "info"
    ]

    function isColor(value): bool {
        return /^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(String(value ?? ""))
    }

    function sanitizePreset(raw): var {
        if (!raw || typeof raw !== "object")
            return null
        const id = String(raw.id ?? "").trim()
        const name = String(raw.name ?? "").trim()
        if (!/^[a-z0-9][a-z0-9-]*$/.test(id) || name.length === 0)
            return null
        for (const token of root.requiredTokens) {
            if (!root.isColor(raw[token]))
                return null
        }

        const preset = {
            id: id,
            name: name,
            description: String(raw.description ?? qsTr("Imported Valora theme")),
            tone: String(raw.tone ?? qsTr("Custom")),
            dark: Boolean(raw.dark),
            source: String(raw.source ?? "user")
        }
        for (const token of root.requiredTokens)
            preset[token] = String(raw[token])
        if (Object.prototype.hasOwnProperty.call(raw, "appearance")) {
            const appearance = ThemeDesign.validated(raw.appearance)
            if (!appearance || !id.startsWith("user-")) return null
            preset.appearance = appearance
            preset.source = "user"
        }
        return preset
    }

    function parseCatalog(contents: string, label: string): var {
        try {
            const document = JSON.parse(contents)
            if (!document || Number(document.schemaVersion) !== 1 || !Array.isArray(document.presets))
                throw new Error("expected theme catalog schema v1")
            const accepted = []
            for (const raw of document.presets) {
                const preset = root.sanitizePreset(raw)
                if (preset)
                    accepted.push(preset)
                else
                    console.warn("[ValoraThemeLibrary] Ignoring invalid preset in", label)
            }
            return accepted
        } catch (error) {
            console.warn("[ValoraThemeLibrary] Could not load", label + ":", error)
            return []
        }
    }

    function applyPreset(preset): void {
        const values = ThemeDesign.valuesFor(preset, ValoraConfig.style)
        if (values.style) values.style = ValoraConfig.sanitizeStyle(values.style)
        ValoraConfig.editGroup(values)
    }

    function refresh(): void {
        userCatalog.reload()
    }

    ValoraUserFile {
        id: userCatalog
        location: ValoraPaths.themeCatalogFile
        watchChanges: true
        onLoaded: root.userPresets = root.parseCatalog(userCatalog.text(), "user theme catalog")
        onFileChanged: reload()
        onLoadFailed: root.userPresets = []
    }
}
