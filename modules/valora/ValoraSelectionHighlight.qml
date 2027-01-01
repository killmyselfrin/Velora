pragma ComponentBehavior: Bound

import QtQuick

// Move one backplate between items. The hit targets, focus and selected
// text stay in their final positions even when a key is held down.
Rectangle {
    id: root

    // Read the model index once. Searching the delegates' selected flags can
    // briefly return null while the old and new buttons update in sequence.
    property Repeater delegates: null
    property int currentIndex: -1
    readonly property Item strip: delegates?.parent ?? null
    readonly property Item selected: delegates && currentIndex >= 0 && currentIndex < delegates.count
        ? delegates.itemAt(currentIndex) : null
    property rect destination: selected ? Qt.rect(strip.x + selected.x, strip.y + selected.y,
        selected.width, selected.height) : Qt.rect(0, 0, 0, 0)
    property bool leadingMark: false
    property bool motionAllowed: ValoraMotion.panelTransformEnabled
    // Narrow markers have two edges. Let the trailing edge settle a little
    // later, bounded to half a marker even on a long workspace jump.
    property int stretchAxis: 0
    readonly property bool horizontal: stretchAxis === Qt.Horizontal
    readonly property bool capsule: horizontal || stretchAxis === Qt.Vertical
    property color ink: ValoraTheme.accent
    property rect bounds: Qt.rect(0, 0, 0, 0)
    property real tail: 0
    property int previousIndex: -1
    readonly property real stretch: {
        if (!capsule || !motionAllowed || !visible) return 0
        const limit = Math.min(12, (horizontal ? bounds.width : bounds.height) * 0.5) * ValoraMotion.strength
        const delta = tail - (horizontal ? bounds.x : bounds.y)
        return Math.max(-limit, Math.min(delta, limit))
    }
    readonly property bool valid: destination.width > 0 && destination.height > 0

    // Cancelling a transition must commit its endpoint. Merely disabling a
    // Behavior lets a rapid opt-out/opt-in replay the abandoned animation.
    function settle(): void {
        slide.stop()
        follow.stop()
        bounds = destination
        tail = horizontal ? destination.x : destination.y
        previousIndex = currentIndex
    }

    onMotionAllowedChanged: if (!motionAllowed) settle()
    onVisibleChanged: if (!visible) settle()
    onDestinationChanged: {
        // Initial layout, changes of orientation and long list wraps snap.
        // Adjustments to an already moving compact tab keep its momentum.
        const layoutOnly = delegates && previousIndex === currentIndex && !slide.running
        const distant = !capsule && Math.abs(destination.y - bounds.y) > 2.5 * bounds.height
        const crossAxis = capsule && (horizontal ? destination.y !== bounds.y : destination.x !== bounds.x)
        if (!visible || !motionAllowed || bounds.width <= 0 || bounds.height <= 0
            || destination.width <= 0 || destination.height <= 0
            || layoutOnly || distant || crossAxis) {
            settle()
            return
        }
        previousIndex = currentIndex
        slide.to = destination
        slide.restart()
        if (capsule) {
            follow.to = horizontal ? destination.x : destination.y
            if (!follow.running) follow.start()
        }
    }

    x: Math.round(bounds.x + (horizontal ? Math.min(0, stretch) : 0))
    y: Math.round(bounds.y + (horizontal ? 0 : Math.min(0, stretch)))
    width: Math.max(0, Math.round(bounds.x + bounds.width + (horizontal ? Math.max(0, stretch) : 0)) - x)
    height: Math.max(0, Math.round(bounds.y + bounds.height + (horizontal ? 0 : Math.max(0, stretch))) - y)
    visible: valid
    radius: capsule ? Math.min(width, height) / 2 : ValoraTheme.radiusSmall
    border.width: capsule ? 0 : 1
    border.color: Qt.alpha(ValoraTheme.accent, ValoraTheme.accentBorder.a * 0.48)
    gradient: Gradient {
        orientation: root.leadingMark ? Gradient.Horizontal : Gradient.Vertical
        GradientStop { position: 0; color: root.capsule ? root.ink : ValoraTheme.accentSoft }
        GradientStop { position: 1; color: root.capsule ? root.ink : Qt.alpha(ValoraTheme.accentSecondary, ValoraTheme.accentSoft.a * 0.72) }
    }

    PropertyAnimation {
        id: slide
        target: root
        property: "bounds"
        duration: ValoraMotion.panelEnterDuration
        easing.type: ValoraMotion.easeEmphasized
    }

    SpringAnimation {
        id: follow
        target: root
        property: "tail"
        spring: ValoraMotion.response * 0.68
        damping: ValoraMotion.resistance
        epsilon: 0.15
    }

    Rectangle {
        anchors.left: parent.left
        anchors.leftMargin: 3
        anchors.verticalCenter: parent.verticalCenter
        visible: root.leadingMark
        width: 3
        height: Math.round(root.height * 0.46)
        radius: 2
        color: ValoraTheme.accent
    }
}
