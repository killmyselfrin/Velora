// Window identities only. Never match titles, commands, document paths or regexes.
function appId(value) {
    if (typeof value !== "string") return ""
    const id = value.trim()
    return /^[A-Za-z0-9_А-Яа-яЁё][A-Za-z0-9_А-Яа-яЁё .+-]{0,95}$/.test(id) ? id : ""
}

// Only these native renderers expose a background plane. A window class
// must never become a file path, a command or a whole-window opacity rule.
function adapter(id) {
    switch (appId(id).toLowerCase().replace(/\.desktop$/, "")) {
    case "kitty": case "net.kovidgoyal.kitty": return "kitty"
    case "foot": case "footclient": return "foot"
    case "ghostty": case "com.mitchellh.ghostty": return "ghostty"
    case "alacritty": case "org.alacritty.alacritty": return "alacritty"
    case "rio": case "com.rioterm.rio": return "rio"
    case "wezterm": case "org.wezfurlong.wezterm": return "wezterm"
    default: return ""
    }
}

// Native UI controls are distinct from the writable adapters. These apps
// must never be passed to the config writer or persisted as background rules.
function guide(id) {
    switch (appId(id).toLowerCase().replace(/\.desktop$/, "")) {
    case "zen": case "zen browser": case "zen-browser": case "zen-browser-bin":
    case "app.zen_browser.zen": case "app.zen-browser.zen":
        return "zen"
    case "konsole": case "org.kde.konsole":
        return "konsole"
    default:
        return ""
    }
}

function capability(id) {
    return adapter(id) ? "automatic" : guide(id) ? "manual" : "unsupported"
}

function identity(id) {
    return adapter(id) || guide(id) || appId(id).toLowerCase()
}

function sanitize(value) {
    const result = []
    const seen = new Set()
    if (!Array.isArray(value)) return result
    for (const item of value) {
        const id = appId(item?.appId)
        if (!id || seen.has(identity(id)) || !Number.isInteger(item.percent)
                || item.percent < 0 || item.percent > 100) continue
        seen.add(identity(id))
        const rule = { appId: id, percent: item.percent }
        if (item.background === true && adapter(id)) rule.background = true
        result.push(rule)
        if (result.length === 64) break
    }
    return result
}

function indexOf(rules, id) {
    return rules.findIndex(rule => identity(rule.appId) === identity(id))
}

function updated(rules, job) {
    const index = indexOf(rules, job.appId)
    if (job.percent < 0) return rules.filter((_, i) => i !== index)
    const entry = { appId: job.appId, percent: job.percent, background: true }
    return index < 0 ? [entry].concat(rules) : rules.map((rule, i) => i === index ? entry : rule)
}

// Running windows have the compositor's actual class. Prefer it to a
// .desktop file's StartupWMClass, then its filename without the suffix.
function catalog(running, installed) {
    const seen = new Set()
    const apps = []
    for (const item of running.concat(installed)) {
        const entry = item.entry
        const id = appId(item.runningId) || appId(entry?.startupClass)
            || appId(String(entry?.id ?? "").replace(/\.desktop$/i, ""))
        if (!id || seen.has(identity(id))) continue
        seen.add(identity(id))
        const supported = adapter(id)
        apps.push({ appId: id, name: entry?.name || id, icon: entry?.icon || "",
            running: !!item.runningId, desktopId: String(entry?.id ?? ""), supported: !!supported, capability: capability(id) })
    }
    return apps
}

function matches(apps, query) {
    const key = query.trim().toLowerCase()
    const ranked = []
    for (const app of apps) {
        if (!key && !app.running && !app.supported && !guide(app.appId)) continue
        const name = app.name.toLowerCase()
        const id = app.appId.toLowerCase()
        const exact = !!key && (key === id || key === name || key === app.desktopId.toLowerCase()
            || ((adapter(key) || guide(key)) && identity(key) === identity(id)))
        if (!exact && !name.includes(key) && !id.includes(key)) continue
        const rank = exact ? 0 : (name.startsWith(key) || id.startsWith(key)) ? 2 : 4
        ranked.push({ app: app, rank: rank + (app.running ? 0 : 1) + (!key && !app.supported ? 5 : 0) })
    }
    ranked.sort((a, b) => a.rank - b.rank || a.app.name.localeCompare(b.app.name))
    const results = ranked.slice(0, 4).map(row => row.app)
    const literal = appId(query)
    if (literal && (!ranked.length || ((adapter(literal) || guide(literal)) && !ranked.some(row => row.rank <= 1))))
        results.push({ appId: literal, name: literal, icon: "", running: false, manual: true, supported: !!adapter(literal), capability: capability(literal) })
    return results
}
