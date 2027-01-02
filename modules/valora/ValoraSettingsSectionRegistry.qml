pragma Singleton

import QtQuick

// Registry for section-specific Settings extensions. Generic section rendering
// stays independent from concrete editors such as Bar and Quick Controls Studio.
QtObject {
    id: root

    readonly property var extensions: ({
        bar: {
            // Keep the editor source explicit as an architectural contract;
            // shellSource composes it with the native live preview.
            source: "ValoraBarStudio.qml",
            tabs: [qsTr("Styles"), qsTr("Panel"), qsTr("Modules"), qsTr("Dock"), qsTr("New Year")],
            baseTab: 3,
            groupTabs: { presets: 0, modules: 2, winter: 4 },
            shellSource: "ValoraBarStudioShell.qml",
            previewSource: "ValoraDockPreview.qml",
            controlGroups: {
                presets: ["barStylePreset", "barKeepLayout"],
                winter: ["barWinter", "barSnow", "barLights", "barNewYearIntro", "barCanvasPainter"],
                position: ["barBottom", "barVertical", "barRight"],
                screens: ["barScreenList"],
                modules: ["barModuleLayout", "barVerticalModuleLayout"]
            }
        },
        quick: {
            source: "ValoraQuickControlsStudio.qml",
            controlKeys: ["quickControlTiles"]
        },
        general: {
            source: "ValoraMediaStudio.qml",
            controlGroups: {
                placement: ["mediaOverlayPosition", "mediaOverlayGamingPosition", "mediaOverlayGamingAutoHideSeconds"],
                lyrics: ["widgetLyricMode"],
                effects: ["lyricEffectMode"]
            }
        }
    })

    // Previews reflect the existing model; staged editors commit through its
    // existing setting owner rather than creating duplicate preferences.
    readonly property var previews: ({
        profile: "ValoraSettingsPreview.qml",
        launcher: "ValoraSettingsPreview.qml",
        notifications: "ValoraSettingsPreview.qml",
        lockscreen: "ValoraLockStudio.qml",
        weather: "ValoraSettingsPreview.qml",
        wellbeing: "ValoraSettingsPreview.qml",
        hyprland: "ValoraSettingsPreview.qml",
        desktop: "ValoraDesktopPreview.qml",
        services: "ValoraSettingsDevices.qml",
        general: "ValoraSettingsDevices.qml",
        screenshot: "ValoraCaptureSettings.qml"
    })

    readonly property var previewKeys: ({
        bar: ["dockPinned", "dockPinnedApps"],
        services: ["connections", "bluetooth"],
        general: ["systemAudio", "microphone", "audioEngine"],
        screenshot: ["recording", "captureTools"],
        lockscreen: ["lockStyle", "lockPrivate", "lockWallpaperDim"]
    })

    // These controls are composed once by the staged editor, while their
    // canonical entries remain searchable in the page catalog.
    readonly property var replacedPreviewSections: ["lockscreen"]

    function previewReplaces(sectionKey: string, key: string): bool {
        return root.replacedPreviewSections.includes(sectionKey) && root.previewOwns(sectionKey, key)
    }

    function previewOwns(sectionKey: string, key: string): bool {
        return root.previewKeys[sectionKey]?.includes(key) ?? false
    }

    function preview(sectionKey: string): string {
        return root.previews[sectionKey] ?? root.extension(sectionKey)?.previewSource ?? ""
    }

    function extension(sectionKey: string): var {
        const normalized = String(sectionKey ?? "").trim().toLowerCase()
        return root.extensions[normalized] ?? null
    }

    function source(sectionKey: string): string {
        const entry = root.extension(sectionKey)
        return entry?.shellSource ?? entry?.source ?? ""
    }

    function controlGroup(sectionKey: string, key: string): string {
        if (sectionKey === "bar") {
            const panel = ValoraSettingsPageRegistry.panelGroups.find(group => group.entries.some(row => row.key === key))
            if (panel) return panel.id
        }
        const groups = root.extension(sectionKey)?.controlGroups ?? {}
        return Object.keys(groups).find(name => groups[name].includes(key)) ?? ""
    }

    function ownsControl(sectionKey: string, controlKey: string): bool {
        const key = String(controlKey ?? "").trim()
        if (key === "")
            return false
        const keys = root.extension(sectionKey)?.controlKeys ?? []
        return root.previewOwns(sectionKey, key) || keys.includes(key) || root.controlGroup(sectionKey, key) !== ""
    }
}
