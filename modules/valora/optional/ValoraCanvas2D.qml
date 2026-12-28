pragma ComponentBehavior: Bound

import QtQuick
import QtCanvas2D 6.12

// Never import QtCanvas2D in the root module. Even an incompatible plugin
// must only fail this loader and leave the standard Qt Quick canvas alive.
Canvas2D {
    id: root
    property var draw: null
    property bool rendered: false
    property bool failed: false
    fillColor: "transparent"
    alphaBlending: true
    contextType: "2d"

    onPaint: {
        if (!draw || failed) return
        try {
            const ctx = getContext("2d")
            if (!ctx) return
            draw(ctx)
            rendered = true
        } catch (error) {
            failed = true
            console.warn("[Valora] Canvas2D unavailable, switching to Canvas:", String(error))
        }
    }
}
