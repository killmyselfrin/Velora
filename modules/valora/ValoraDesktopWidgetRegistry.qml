pragma Singleton

import QtQuick

// Single declarative catalog for native desktop widgets. Runtime rendering,
// Widget Studio and future persisted composition all consume the same IDs.
QtObject {
    id: root

    readonly property var widgetIds: ["clock", "context", "system", "motto", "vela", "calendar", "weather", "timer"]

    // Reserve the largest face of each player. Shrinking a face around a
    // normalized position always keeps it inside the same reserved space.
    function faceHeight(id: string, compact: bool): real {
        const heights = { clock: 154, context: 176, system: 122, motto: 40 }
        return (compact ? heights[id] : undefined) ?? root.definition(id)?.freeHeight ?? 120
    }

    // Used only on new outputs and on explicit reset. A first drag stores
    // this whole arrangement so moving one widget never jumps its neighbours.
    function initialLayout(width: real, height: real, config): var {
        const result = config.defaultDesktopWidgetFreePlacements()
        if (width <= 0 || height <= 0)
            return result
        const compact = config.desktopWidgetsCompact || width < 1280
        const edge = compact ? 12 : 28
        const gap = compact ? 6 : 12
        const side = config.barVertical ? config.barHeight + 26 : 0
        const left = Math.max(edge, config.barRight ? 0 : side)
        const right = Math.max(edge, config.barRight ? side : 0)
        const bar = config.barVertical ? 0 : config.barHeight + (compact ? 8 : 18)
        const top = Math.max(edge, config.barBottom ? 0 : bar)
        const bottom = Math.max(edge, config.barBottom ? bar : 0, config.dockEnabled ? config.dockHeight + 4 : 0)
        const room = height - top - bottom
        const columns = width >= 1000
            ? [["clock", "context"], ["vela", "timer"], ["calendar", "weather", "system", "motto"]]
            : config.desktopWidgetVela
                ? [["clock", "context", "timer", "motto"], ["vela", "calendar", "weather", "system"]]
                : [["clock", "context", "timer"], ["calendar", "weather", "system", "motto"]]
        const stacks = columns.map(ids => {
            const faces = ids.map(id => root.definition(id)).filter(face => config[face.key])
            return {
                faces: faces,
                width: Math.max(0, ...faces.map(face => face.freeWidth)),
                height: faces.reduce((sum, face) => sum + root.faceHeight(face.id, compact), 0),
                spacing: gap * Math.max(0, faces.length - 1)
            }
        })
        const zoom = config.desktopWidgetsScale
        const across = stacks.reduce((sum, stack) => sum + stack.width, 0)
        const fit = Math.min(zoom, (width - left - right - gap * (stacks.length - 1)) / Math.max(1, across),
            ...stacks.map(stack => (room - stack.spacing) / Math.max(1, stack.height)))
        const size = Math.max(0.65, fit / zoom)
        const scale = size * zoom
        const middle = (left + stacks[0].width * scale + width - right - stacks[stacks.length - 1].width * scale) / 2
        const fraction = (v, span) => Math.max(0, Math.min(1, v / Math.max(1, span)))
        stacks.forEach((stack, index) => {
            const align = index / (stacks.length - 1)
            let y = top + Math.max(0, room - stack.spacing - stack.height * scale) * align
            for (const face of stack.faces) {
                const w = face.freeWidth * scale
                const h = root.faceHeight(face.id, compact) * scale
                const x = align === 0 ? left : align === 1 ? width - right - w : middle - w / 2
                result[face.id] = { x: fraction(x, width - w), y: fraction(y, height - h), size: size }
                y += h + gap
            }
        })
        return result
    }

    // One persistent style key per existing widget slot. Each alternative
    // is a lightweight presentation of the same services, not another widget
    // instance or backend.
    readonly property var faceStyles: [
        { key: "classic", title: qsTr("Classic"), detail: qsTr("Original glass card") },
        { key: "minimal", title: qsTr("Minimal"), detail: qsTr("Quiet typography") },
        { key: "aurora", title: qsTr("Aurora"), detail: qsTr("Soft violet glow") }
    ]

    readonly property var widgets: ({
        clock: {
            id: "clock",
            key: "desktopWidgetClock",
            source: "ValoraDesktopClockWidget.qml",
            freeWidth: 420,
            freeHeight: 190,
            icon: "schedule",
            title: qsTr("Clock and date"),
            detail: qsTr("Large time with a restrained secondary label"),
            preferredZone: "primary"
        },
        context: {
            id: "context",
            key: "desktopWidgetContext",
            source: "ValoraDesktopContextWidget.qml",
            freeWidth: 420,
            freeHeight: 360,
            icon: "music_note",
            title: qsTr("Media player"),
            detail: qsTr("Appears when a player is open. Always visible in Free layout."),
            preferredZone: "primary"
        },
        system: {
            id: "system",
            key: "desktopWidgetSystem",
            source: "ValoraDesktopSystemWidget.qml",
            freeWidth: 278,
            freeHeight: 142,
            icon: "monitor_heart",
            title: qsTr("System status"),
            detail: qsTr("Network, audio level and host status"),
            preferredZone: "secondary"
        },
        vela: {
            id: "vela", key: "desktopWidgetVela",
            source: "ValoraDesktopVelaWidget.qml",
            freeWidth: 236, freeHeight: 138, icon: "flutter_dash",
            title: qsTr("Vela"), detail: qsTr("A butterfly in flight or at rest with reduced motion"),
            preferredZone: "primary"
        },
        calendar: {
            id: "calendar", key: "desktopWidgetCalendar",
            source: "ValoraDesktopCalendarWidget.qml",
            freeWidth: 288, freeHeight: 140, icon: "calendar_month",
            title: qsTr("Calendar"), detail: qsTr("Today and the week ahead"),
            preferredZone: "secondary"
        },
        weather: {
            id: "weather", key: "desktopWidgetWeather",
            source: "ValoraDesktopWeatherWidget.qml",
            freeWidth: 270, freeHeight: 88, icon: "partly_cloudy_day",
            title: qsTr("Weather"), detail: qsTr("Temperature in your selected city"),
            preferredZone: "secondary"
        },
        timer: {
            id: "timer", key: "desktopWidgetTimer",
            source: "ValoraDesktopTimerWidget.qml",
            freeWidth: 264, freeHeight: 86, icon: "timer",
            title: qsTr("Focus timer"), detail: qsTr("Start or pause a 25-minute session"),
            preferredZone: "primary"
        },
        motto: {
            id: "motto",
            key: "desktopWidgetMotto",
            source: "ValoraDesktopMottoWidget.qml",
            freeWidth: 278,
            freeHeight: 46,
            icon: "spa",
            title: qsTr("Quiet motto"),
            detail: qsTr("A small ambient motto card"),
            preferredZone: "secondary"
        }
    })

    readonly property var layouts: [
        { key: "balanced", icon: "space_dashboard", title: qsTr("Balanced"), detail: qsTr("Clock left, status right") },
        { key: "left", icon: "align_horizontal_left", title: qsTr("Left rail"), detail: qsTr("Keep the composition together on the left") },
        { key: "right", icon: "align_horizontal_right", title: qsTr("Right rail"), detail: qsTr("Keep the composition together on the right") },
        { key: "free", icon: "dashboard_customize", title: qsTr("Free layout"), detail: qsTr("Position each widget freely") }
    ]

    function definition(id: string): var {
        const normalized = String(id ?? "").trim()
        return root.widgets[normalized] ?? null
    }

    function definitions(): var {
        return root.widgetIds.map(id => root.widgets[id])
    }

    function idsForZone(zone: string): var {
        const normalized = String(zone ?? "").trim()
        return root.widgetIds.filter(id => root.widgets[id]?.preferredZone === normalized)
    }

    function configKey(id: string): string {
        return root.definition(id)?.key ?? ""
    }

    function sourceFor(id: string, style: string): string {
        const known = root.definition(id)
        if (!known)
            return ""
        if (style === "minimal" || style === "aurora") {
            switch (id) {
            case "clock": return "ValoraDesktopClockStyles.qml"
            case "context": return "ValoraDesktopMediaStyles.qml"
            case "system": return "ValoraDesktopSystemStyles.qml"
            }
        }
        return known.source
    }

    function source(id: string): string {
        return root.definition(id)?.source ?? ""
    }
}
