// Compare imported profiles using the same aliases and modifier order as
// scripts/hyprland-sync.py. Keep the original display spelling in native.json.
function canonical(value) {
    const aliases = { META: "SUPER", WIN: "SUPER", CONTROL: "CTRL" }
    const order = ["SUPER", "CTRL", "ALT", "SHIFT"]
    const mods = []
    let key = ""
    for (const token of String(value ?? "").toUpperCase().split("+")) {
        const part = token.trim()
        if (!part) continue
        const name = aliases[part] ?? part
        if (order.includes(name)) mods.push(name)
        else key = name
    }
    return key ? order.filter(mod => mods.includes(mod)).concat([key]).join("+") : ""
}

function owner(bindings, excluded, value) {
    const combo = canonical(value)
    if (!combo) return ""
    return Object.keys(bindings).find(key => key !== excluded && !/^app\d+(Name|Command)$/.test(key)
        && canonical(bindings[key]) === combo) ?? ""
}

// XKB accepts named punctuation. Never write arbitrary event text as a
// Hyprland key name. Map a Russian letter to its physical ЙЦУКЕН key.
function keyName(key, text) {
    if (key >= Qt.Key_A && key <= Qt.Key_Z || key >= Qt.Key_0 && key <= Qt.Key_9)
        return String.fromCharCode(key)
    if (key >= Qt.Key_F1 && key <= Qt.Key_F35)
        return "F" + String(1 + key - Qt.Key_F1)
    switch (key) {
    case Qt.Key_Escape: return "Escape"
    case Qt.Key_Return:
    case Qt.Key_Enter: return "Return"
    case Qt.Key_Space: return "Space"
    case Qt.Key_Tab:
    case Qt.Key_Backtab: return "Tab"
    case Qt.Key_Backspace: return "Backspace"
    case Qt.Key_Delete: return "Delete"
    case Qt.Key_Insert: return "Insert"
    case Qt.Key_Home: return "Home"
    case Qt.Key_End: return "End"
    case Qt.Key_PageUp: return "Page_Up"
    case Qt.Key_PageDown: return "Page_Down"
    case Qt.Key_Left: return "Left"
    case Qt.Key_Right: return "Right"
    case Qt.Key_Up: return "Up"
    case Qt.Key_Down: return "Down"
    case Qt.Key_Print: return "Print"
    }
    const russian = "ЙЦУКЕНГШЩЗХЪФЫВАПРОЛДЖЭЯЧСМИТЬБЮЁ"
    const latin = "QWERTYUIOP[]ASDFGHJKL;'ZXCVBNM,.\u0060"
    const letter = String.fromCharCode(key).toUpperCase()
    const typed = String(text ?? "").toUpperCase()
    const candidate = russian.includes(letter) ? letter : typed
    if (candidate.length !== 1) return ""
    const index = russian.indexOf(candidate)
    const name = index < 0 ? candidate : latin[index]
    const punctuation = { ",": "comma", ".": "period", "/": "slash", ";": "semicolon",
        "'": "apostrophe", "[": "bracketleft", "]": "bracketright", "\\": "backslash",
        "-": "minus", "=": "equal", "\u0060": "grave", "+": "plus" }
    return /^[A-Z0-9]$/.test(name) ? name : punctuation[name] ?? ""
}

function fromEvent(event) {
    const key = keyName(event.key, event.text)
    if (!key) return ""
    const parts = []
    if (event.modifiers & Qt.MetaModifier) parts.push("SUPER")
    if (event.modifiers & Qt.ControlModifier) parts.push("CTRL")
    if (event.modifiers & Qt.AltModifier) parts.push("ALT")
    if (event.modifiers & Qt.ShiftModifier) parts.push("SHIFT")
    parts.push(key)
    return parts.join(" + ")
}
