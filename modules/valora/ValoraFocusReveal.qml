pragma ComponentBehavior: Bound

import QtQuick

// Follow keyboard focus only within this surface. Settings owns the page
// scroll, while the drawer also reveals actions in its nested notifications.
QtObject {
    id: root

    required property Item boundary
    property int margin: ValoraTheme.spacing
    property bool nested: false
    readonly property Item focusedControl: boundary?.Window.window?.activeFocusItem ?? null
    onFocusedControlChanged: Qt.callLater(root.revealFocus)

    function revealFocus(): void {
        const control = root.focusedControl
        // A Loader can briefly inherit focus while the old page is destroyed.
        if (!boundary?.enabled || !control?.visible || control instanceof Loader)
            return
        const views = []
        let ancestor = control.parent
        while (ancestor) {
            if (ancestor instanceof Flickable)
                views.push(ancestor)
            if (ancestor === boundary)
                break
            ancestor = ancestor.parent
        }
        if (!ancestor || !views.length)
            return

        // Recalculate after scrolling each inner view. The position relative
        // to the next outer viewport may have changed.
        for (let index = nested ? 0 : views.length - 1; index < views.length; ++index) {
            const viewport = views[index]
            if (!nested && (viewport instanceof ListView || viewport instanceof GridView))
                return
            const top = control.mapToItem(viewport.contentItem, 0, 0).y
            const bottom = top + control.height
            const offset = viewport.contentY
            if (top >= offset && bottom <= offset + viewport.height)
                continue
            const next = top < offset ? top - margin : bottom + margin - viewport.height
            viewport.contentY = Math.max(viewport.originY, Math.min(next,
                viewport.originY + viewport.contentHeight - viewport.height))
        }
    }
}
