pragma ComponentBehavior: Bound

import QtQuick

// A short trail below the native caret. Never copy or measure a string,
// intercept keys, move the input, or instantiate a delegate per character.
Item {
    id: pulse
    objectName: "inputPulse"

    required property TextInput field
    readonly property bool allowed: field.activeFocus && field.visible && field.enabled
        && ValoraMotion.panelTransformEnabled
    readonly property bool playing: decay.running
    property real energy: 0
    property real head: 0
    property real tail: 0
    property real strokeY: 0

    anchors.fill: parent
    visible: allowed && energy > 0
    enabled: false
    Accessible.ignored: true
    clip: true

    function stop(): void {
        decay.stop()
        glide.stop()
        energy = 0
    }

    function requestPulse(): void {
        Qt.callLater(pulse.followCaret)
    }

    function followCaret(): void {
        if (!allowed || field.inputMethodComposing || width <= 0) return
        const rect = field.cursorRectangle
        const next = Math.max(1, Math.min(width - 1, rect.x))
        // Bound the stroke on paste, selection replacement and horizontal
        // scrolling. A burst retargets the existing stroke without flashing.
        const reach = 22 * ValoraMotion.strength
        const start = playing ? tail : next - 9 * ValoraMotion.strength
        tail = next + Math.max(-reach, Math.min(reach, start - next))
        head = next
        strokeY = Math.max(0, Math.min(height - 2, rect.y + rect.height + 1))
        glide.to = next
        glide.restart()
        energy = Math.min(1, 0.78 + 0.36 * energy)
        decay.restart()
    }

    onAllowedChanged: if (!allowed) stop()
    Connections {
        target: pulse.field
        enabled: pulse.allowed
        // The text engine may scroll the line after emitting textEdited.
        function onTextEdited(): void { pulse.requestPulse() }
    }

    Rectangle {
        x: Math.min(pulse.tail, pulse.head) - width * 0.5 + travel * 0.5
        y: pulse.strokeY
        readonly property real travel: Math.abs(pulse.head - pulse.tail)
        width: travel + 3 + 9 * pulse.energy * ValoraMotion.strength
        height: 2
        radius: 1
        color: ValoraTheme.accent
        opacity: pulse.energy
    }

    Rectangle {
        // The highlight blooms below the cursor and contracts into the
        // stroke. Even in secure fields this draws geometry only.
        x: pulse.head - width / 2
        y: Math.min(pulse.height - height, pulse.strokeY - height / 2 + 1)
        width: 3 + 4 * pulse.energy * ValoraMotion.strength
        height: width
        radius: width / 2
        color: ValoraTheme.accent
        opacity: pulse.energy
    }

    NumberAnimation {
        id: glide
        target: pulse
        property: "tail"
        duration: ValoraMotion.panelEnterDuration
        easing.type: ValoraMotion.easeEmphasized
    }
    NumberAnimation {
        id: decay
        target: pulse
        property: "energy"
        to: 0
        duration: Math.max(140, 2 * ValoraMotion.panelEnterDuration)
        easing.type: Easing.InQuad
    }
}
