// Hyprland reports the active refresh rate as a number and advertised
// modes as strings, sometimes rounded to a different precision.
function parse(value) {
    const m = String(value ?? "").trim().match(/^([1-9]\d{1,4})x([1-9]\d{1,4})@(\d{1,4}(?:\.\d+)?)\s*(?:Hz)?$/i)
    if (!m || Number(m[3]) <= 0) return null
    const resolution = m[1] + "x" + m[2]
    return { width: Number(m[1]), height: Number(m[2]), resolution: resolution,
        rate: Number(m[3]), mode: resolution + "@" + m[3] }
}

function sameRate(first, second) {
    // Match differing print precision without merging 59.94 and 60 Hz.
    return Math.abs(first - second) < 0.015
}

function current(monitor) {
    if (!monitor) return null
    const raw = parse(monitor.width + "x" + monitor.height + "@" + monitor.refreshRate)
    if (!raw) return null
    const listed = (monitor.availableModes ?? []).map(parse).filter(item =>
        item && item.resolution === raw.resolution && sameRate(item.rate, raw.rate))
    listed.sort((a, b) => Math.abs(a.rate - raw.rate) - Math.abs(b.rate - raw.rate))
    return listed[0] ?? raw
}

function options(monitor) {
    if (!monitor) return []
    const all = (monitor.availableModes ?? []).map(parse).filter(Boolean)
    const active = current(monitor)
    if (active) all.unshift(active)
    const groups = []
    for (const option of all) {
        let group = groups.find(g => g.resolution === option.resolution)
        if (!group) {
            group = { resolution: option.resolution, width: option.width, height: option.height, rates: [] }
            groups.push(group)
        }
        if (!group.rates.some(item => sameRate(item.rate, option.rate))) group.rates.push(option)
    }
    for (const group of groups) group.rates.sort((a, b) => b.rate - a.rate)
    return groups.sort((a, b) => b.width * b.height - a.width * a.height)
}

function nearest(group, rate) {
    if (!group?.rates.length) return null
    return group.rates.reduce((best, item) =>
        Math.abs(item.rate - rate) < Math.abs(best.rate - rate) ? item : best)
}

function supported(monitor, mode) {
    if (mode === "preferred") return true
    const requested = parse(mode)
    if (!requested) return false
    const group = options(monitor).find(g => g.resolution === requested.resolution)
    return !!group && group.rates.some(item => sameRate(item.rate, requested.rate))
}

function formatRate(rate) {
    return String(Number(Number(rate).toFixed(3)))
}

function position(monitor) {
    return Math.round(monitor.x) + "x" + Math.round(monitor.y)
}

// Work in compositor logical pixels. A rotated output changes the extent
// of the arrangement, and connectors to the left of the origin have negative x.
function arrangement(monitors, selected, draft, timing) {
    const items = monitors.map(monitor => {
        const editing = monitor.name === selected && draft && timing
        const current = editing ? draft : monitor
        const width = editing ? timing.width : monitor.width
        const height = editing ? timing.height : monitor.height
        const rotated = Number(current.transform) % 2 === 1
        const scale = Number(current.scale) || 1
        return {
            name: monitor.name,
            x: Number(editing && !current.automatic ? current.x : monitor.x) || 0,
            y: Number(editing && !current.automatic ? current.y : monitor.y) || 0,
            width: Math.round((rotated ? height : width) / scale),
            height: Math.round((rotated ? width : height) / scale)
        }
    })
    if (!items.length) return { x: 0, y: 0, width: 1, height: 1, items }
    const x = Math.min(...items.map(item => item.x))
    const y = Math.min(...items.map(item => item.y))
    return { x, y, items,
        width: Math.max(...items.map(item => item.x + item.width)) - x,
        height: Math.max(...items.map(item => item.y + item.height)) - y }
}

function isOutput(name) {
    return typeof name === "string" && /^[A-Za-z0-9_.:-]{1,80}$/.test(name)
        && !["__proto__", "constructor", "prototype"].includes(name)
}

// Connector names can be reused by an entirely different screen. Do not
// persist serial numbers or send the previous screen's rules to a replacement.
function sameDisplay(monitor, profile) {
    return !!monitor && !!profile && monitor.name === profile.name
        && (!profile.make || profile.make === monitor.make)
        && (!profile.model || profile.model === monitor.model)
}

function editable(monitor) {
    return !!monitor && isOutput(monitor.name) && !monitor.disabled
        && (!monitor.mirrorOf || monitor.mirrorOf === "none") && !!current(monitor)
}

// Keep the requested frequency separate from the closest available timing.
// Switching back to a higher resolution must not silently adopt a fallback.
function draft(monitor, live, profile) {
    if (!live || !monitor) return null
    const active = parse(live.mode)
    if (!active) return null
    return Object.assign({}, live, { make: monitor.make, model: monitor.model,
        resolution: active.resolution, targetRate: active.rate,
        automatic: sameDisplay(monitor, profile) && profile.position === "auto",
        x: Math.round(monitor.x), y: Math.round(monitor.y) })
}

function request(draft, timing) {
    if (!draft || !timing) return null
    return config(Object.assign({}, draft, { mode: timing.mode,
        position: draft.automatic ? "auto" : draft.x + "x" + draft.y }))
}

function equivalent(a, b) {
    if (!a || !b || a.name !== b.name) return false
    const m = parse(a.mode)
    const n = parse(b.mode)
    return !!m && !!n && m.resolution === n.resolution && sameRate(m.rate, n.rate)
        && a.scale === b.scale && a.transform === b.transform && a.vrr === b.vrr
        && a.bitdepth === b.bitdepth && a.position === b.position
}

function config(value) {
    if (!value || !isOutput(value.name)) return null
    const mode = value.mode === "preferred" ? "preferred" : parse(value.mode)?.mode
    const pos = String(value.position ?? "auto")
    const scale = Number(value.scale ?? 1)
    const transform = Number(value.transform ?? 0)
    const vrr = Number(value.vrr ?? -1)
    const bitdepth = Number(value.bitdepth ?? 8)
    if (!mode || (pos !== "auto" && !/^-?\d{1,6}x-?\d{1,6}$/.test(pos))
            || !Number.isFinite(scale) || scale < 0.5 || scale > 4
            || !Number.isInteger(transform) || transform < 0 || transform > 7
            || !Number.isInteger(vrr) || vrr < -1 || vrr > 3
            || ![8, 10].includes(bitdepth)) return null
    return { name: value.name, mode, position: pos, scale, transform, vrr, bitdepth }
}

function matches(monitor, config) {
    if (!monitor || !config || monitor.name !== config.name || monitor.disabled) return false
    const active = current(monitor)
    const mode = parse(config.mode)
    if (!active || (config.mode !== "preferred" && (!mode || mode.resolution !== active.resolution
            || !sameRate(active.rate, mode.rate)))) return false
    if (!Number.isFinite(monitor.scale) || Math.abs(monitor.scale - config.scale) > 0.005
            || monitor.transform !== config.transform)
        return false
    if (config.position !== "auto" && config.position !== position(monitor)) return false
    // vrr is an instantaneous state, not the configured fullscreen policy.
    const fmt = String(monitor.currentFormat ?? "")
    if (/101010|2101010/.test(fmt) && config.bitdepth !== 10) return false
    if (/8888/.test(fmt) && config.bitdepth !== 8) return false
    return true
}
