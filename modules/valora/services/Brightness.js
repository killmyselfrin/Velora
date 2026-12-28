// ddcutil names DRM connectors "card0-DP-1". Quickshell exposes "DP-1".
// Do not guess if two DRM cards expose a connector with the same short name.
function connectorBus(output, devices) {
    const exact = devices.filter(item => item.name === output)
    const matches = exact.length ? exact : devices.filter(item => item.name.replace(/^card\d+-/, "") === output)
    return matches.length === 1 ? matches[0].busNum : ""
}

function sample(data, ddc) {
    const first = String(data).trim().split(/\r?\n/)[0]
    let current, maximum
    if (ddc) {
        const match = first.match(/\bVCP\s+10\s+C\s+(\d+)\s+(\d+)\s*$/i)
        if (!match) return null
        current = Number(match[1])
        maximum = Number(match[2])
    } else {
        const fields = first.split(",")
        if (fields[1] !== "backlight" || !/^\d+$/.test(fields[2])) return null
        current = Number(fields[2])
        // brightnessctl -m includes a percentage between raw and max values.
        maximum = Number(fields[3]?.endsWith("%") ? fields[4] : fields[3])
    }
    if (!Number.isFinite(maximum) || maximum <= 0 || current < 0 || current > maximum) return null
    return { maximum, fraction: current / maximum }
}

function internalPanel(output) {
    return /^(eDP|LVDS|DSI)(?:-\d+)*$/i.test(output)
}

// No location lookup. The saved target remains unchanged in automatic mode.
// Use the full filter from 20:00 to 06:00, with two-hour ramps at each end.
function kelvin(target, automatic, minuteOfDay) {
    const wanted = Math.round(Math.max(1000, Math.min(10000, Number(target) || 5000)))
    if (!automatic) return wanted
    const night = Math.min(1, Math.max(0, (480 - minuteOfDay) / 120, (minuteOfDay - 1080) / 120))
    return Math.round(6500 + (wanted - 6500) * (0.3 + 0.7 * night))
}
