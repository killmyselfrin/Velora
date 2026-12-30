pragma ComponentBehavior: Bound

import QtQuick

// Move one backplate between items. The hit targets, focus and selected
// text stay in their final positions even when a key is held down.
Rectangle {
    id: root

    property Item strip: null
    readonly property Item selected: strip
        ? Array.from(strip.children).find(button => button.selected === true) ?? null : null
    property rect destination: selected ? Qt.rect(strip.x + selected.x, strip.y + selected.y,
        selected.width, selected.height) : Qt.rect(0, 0, 0, 0)
    property bool leadingMark: false
    property rect animatedBounds: destination
    readonly property rect bounds: ValoraMotion.panelTransformEnabled ? animatedBounds : destination
    readonly property bool valid: destination.width > 0 && destination.height > 0

    x: Math.round(bounds.x)
    y: Math.round(bounds.y)
    width: Math.max(0, Math.round(bounds.x + bounds.width) - x)
    height: Math.max(0, Math.round(bounds.y + bounds.height) - y)
    visible: valid
    radius: ValoraTheme.radiusSmall
    border.width: 1
    border.color: Qt.alpha(ValoraTheme.accent, ValoraTheme.accentBorder.a * 0.48)
    gradient: Gradient {
        orientation: root.leadingMark ? Gradient.Horizontal : Gradient.Vertical
        GradientStop { position: 0; color: ValoraTheme.accentSoft }
        GradientStop { position: 1; color: Qt.alpha(ValoraTheme.accentSecondary, ValoraTheme.accentSoft.a * 0.72) }
    }

    Behavior on animatedBounds {
        // A wrap to the other end of a list must not light up every item
        // in between. Skip travel on first layout or large vertical jumps.
        enabled: root.visible && root.valid && root.width > 0 && root.height > 0
            && ValoraMotion.panelTransformEnabled
            && Math.abs(root.destination.y - root.y) <= 2.5 * root.height
        PropertyAnimation {
            duration: ValoraMotion.panelEnterDuration
            easing.type: ValoraMotion.easeEmphasized
        }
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
