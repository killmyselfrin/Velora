// Window identities only. Never match titles, commands, document paths or regexes.
function appId(value) {
    if (typeof value !== "string") return ""
    const id = value.trim()
    return /^[A-Za-z0-9_А-Яа-яЁё][A-Za-z0-9_А-Яа-яЁё .+-]{0,95}$/.test(id) ? id : ""
}

function sanitize(value) {
    const result = []
    const seen = new Set()
    if (!Array.isArray(value)) return result
    for (const item of value) {
        const id = appId(item?.appId)
        if (!id || seen.has(id.toLowerCase()) || !Number.isInteger(item.percent)
                || item.percent < 0 || item.percent > 70) continue
        seen.add(id.toLowerCase())
        result.push({ appId: id, percent: item.percent })
        if (result.length === 64) break
    }
    return result
}

function indexOf(rules, id) {
    return rules.findIndex(rule => rule.appId.toLowerCase() === id.toLowerCase())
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
        if (!id || seen.has(id.toLowerCase())) continue
        seen.add(id.toLowerCase())
        apps.push({ appId: id, name: entry?.name || id, icon: entry?.icon || "",
            running: !!item.runningId, desktopId: String(entry?.id ?? "") })
    }
    return apps
}

function matches(apps, query) {
    const key = query.trim().toLowerCase()
    const ranked = []
    for (const app of apps) {
        if (!key && !app.running) continue
        const name = app.name.toLowerCase()
        const id = app.appId.toLowerCase()
        const exact = !!key && (key === id || key === name || key === app.desktopId.toLowerCase())
        if (!exact && !name.includes(key) && !id.includes(key)) continue
        const rank = exact ? 0 : (name.startsWith(key) || id.startsWith(key)) ? 2 : 4
        ranked.push({ app: app, rank: rank + (app.running ? 0 : 1) })
    }
    ranked.sort((a, b) => a.rank - b.rank || a.app.name.localeCompare(b.app.name))
    const results = ranked.slice(0, 4).map(row => row.app)
    const literal = appId(query)
    if (literal && !ranked.some(row => row.rank <= 1))
        results.push({ appId: literal, name: literal, icon: "", running: false, manual: true })
    return results
}
