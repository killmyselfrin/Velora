.pragma library

// Only presentation state. Normalized centers survive resolution/scale changes;
// authentication, names, credentials and service data never enter this map.
var keys = ["clock", "information", "activity"]
var styles = ["dashboard", "cinematic", "minimal"]

function clamp(v, low, high) {
    return Math.max(low, Math.min(high, v))
}

function finite(v) {
    return typeof v === "number" && Number.isFinite(v)
}

function coordinate(v) {
    return Math.round(clamp(v, 0, 1) * 10000) / 10000
}

function sanitize(value) {
    const result = {}
    if (!value || typeof value !== "object" || Array.isArray(value)) return result
    for (const name of Object.keys(value).slice(0, 64)) {
        if (!name || name.length >= 128 || ["__proto__", "constructor", "prototype"].includes(name)) continue
        const source = value[name]
        if (!source || typeof source !== "object" || Array.isArray(source)) continue
        const entry = {}
        if (styles.includes(source.style) && finite(source.dim)) {
            entry.style = source.style
            entry.dim = Math.round(clamp(source.dim, 0, 0.9) * 1000) / 1000
        }
        const positions = {}
        for (const key of keys) {
            const point = source.positions?.[key]
            if (point && finite(point.x) && finite(point.y))
                positions[key] = { x: coordinate(point.x), y: coordinate(point.y) }
        }
        if (Object.keys(positions).length) entry.positions = positions
        if (Object.keys(entry).length) result[name] = entry
    }
    return result
}

function forScreen(value, name) {
    return value && Object.prototype.hasOwnProperty.call(value, name) ? value[name] : {}
}

function rect(x, y, w, h) {
    return { x, y, width: w, height: h }
}

function overlaps(a, b) {
    const margin = 4
    return a.x < b.x + b.width + margin && a.x + a.width + margin > b.x
        && a.y < b.y + b.height + margin && a.y + a.height + margin > b.y
}

function fit(point, box, viewportWidth, viewportHeight) {
    // Match the power action strip and entrance translation. The outer
    // rectangle includes card padding; content can never cover credentials.
    const inset = 16
    const bottom = viewportHeight < 270 ? 16 : 76
    if (box.width > viewportWidth - inset * 2 || box.height > viewportHeight - inset - bottom)
        return null
    return rect(clamp(point.x * viewportWidth - box.width / 2, inset, viewportWidth - inset - box.width),
                clamp(point.y * viewportHeight - box.height / 2, inset, viewportHeight - bottom - box.height),
                box.width, box.height)
}

function layout(viewportWidth, viewportHeight, fullWidth, height, compact, clockVisible, positions) {
    const left = (viewportWidth - fullWidth) / 2
    const top = (viewportHeight - height) / 2
    const side = (fullWidth - 100) / 3
    const centerWidth = compact ? fullWidth : side + 36
    const protectedCard = rect((viewportWidth - centerWidth) / 2, top, centerWidth, height)
    const defaults = compact ? {} : {
        information: rect(left + 14, top + 14, side + 16, height - 28),
        activity: rect(left + fullWidth - side - 30, top + 14, side + 16, height - 28)
    }
    const proposed = Object.assign({}, defaults)
    const active = []
    function fallback() {
        return { rects: defaults, active: [], valid: false }
    }
    for (const key of keys) {
        const point = positions?.[key]
        if (!point) continue
        const box = key === "clock"
            ? (clockVisible ? rect(0, 0, Math.min(290, centerWidth), 116) : null)
            : defaults[key]
        if (!box) continue // dormant in private, minimal or compact mode
        const placed = fit(point, box, viewportWidth, viewportHeight)
        if (!placed || overlaps(placed, protectedCard)) return fallback()
        proposed[key] = placed
        active.push(key)
    }
    const names = Object.keys(proposed)
    for (let i = 0; i < names.length; ++i)
        for (let j = i + 1; j < names.length; ++j)
            if (overlaps(proposed[names[i]], proposed[names[j]])) return fallback()
    return { rects: proposed, active, valid: true }
}
