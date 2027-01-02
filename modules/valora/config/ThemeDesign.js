.pragma library

// Portable appearance only. Never include motion, app files, display settings,
// adaptive palette overrides or local font paths in a shared theme.
var ranges = {
    glassOpacity: [0.55, 1], borderStrength: [0.45, 1.5], radiusScale: [0.7, 1.4],
    densityScale: [0.82, 1.18], glassBlur: [0, 1], glassTint: [0.2, 0.88],
    glassDepth: [0, 1], glassGloss: [0, 1], glassGrain: [0, 1], accentStrength: [0.45, 1.5]
}
var switches = ["frostedWallpaper", "liquidGlass", "sheenEnabled"]
var keys = Object.keys(ranges).concat(switches, ["glassFinish", "interfaceFont"])

function portableFont(value) {
    return typeof value === "string" && value.length <= 128 && !/[\\/:\x00-\x1f\x7f]/.test(value)
}

function validated(raw) {
    if (!raw || typeof raw !== "object" || Array.isArray(raw)
            || Object.keys(raw).length !== keys.length) return null
    const result = {}
    for (const key of Object.keys(ranges)) {
        const value = raw[key]
        if (typeof value !== "number" || !Number.isFinite(value)
                || value < ranges[key][0] || value > ranges[key][1]) return null
        result[key] = value
    }
    for (const key of switches) {
        if (typeof raw[key] !== "boolean") return null
        result[key] = raw[key]
    }
    if (!["clear", "satin", "grain", "prism"].includes(raw.glassFinish) || !portableFont(raw.interfaceFont)) return null
    result.glassFinish = raw.glassFinish
    result.interfaceFont = raw.interfaceFont
    return result
}

function fromStyle(style, defaults) {
    let picked = {}
    for (const key of keys) picked[key] = style[key] === undefined ? defaults[key] : style[key]
    if (!portableFont(picked.interfaceFont)) picked.interfaceFont = ""
    return validated(picked)
}

function valuesFor(preset, currentStyle) {
    const appearance = validated(preset?.appearance)
    if (!appearance) return {themePreset: String(preset.id)}
    // Opting into a fixed design explicitly freezes the palette. Existing
    // wallpaper collections, unrelated preferences and motion are unchanged.
    return {
        themePreset: String(preset.id), wallpaperAdaptiveTheme: false,
        style: Object.assign({}, currentStyle, appearance, {materialOverrides: {}})
    }
}
