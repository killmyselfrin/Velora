import QtQuick
import QtQuick.Timeline
import QtQuick.Particles

// Finite accent around Vela. The parent owns the reveal clock and unloads
// this component at the end of the entry, on dismissal or motion changes.
Item {
    id: root
    property real progress: 0
    property color accent: "transparent"
    property color secondary: "transparent"
    clip: true
    opacity: 0.66

    Rectangle {
        id: halo
        objectName: "velaRevealHalo"
        anchors.centerIn: parent
        width: 138
        height: width
        radius: width / 2
        color: "transparent"
        border.width: 1
        border.color: root.accent
        opacity: 0
    }
    Timeline {
        startFrame: 0
        endFrame: 100
        currentFrame: Math.max(0, Math.min(1, root.progress)) * 100
        enabled: true
        KeyframeGroup {
            target: halo
            property: "scale"
            Keyframe { frame: 0; value: 0.54 }
            Keyframe { frame: 45; value: 0.96; easing.type: Easing.OutCubic }
            Keyframe { frame: 100; value: 1.24 }
        }
        KeyframeGroup {
            target: halo
            property: "opacity"
            Keyframe { frame: 0; value: 0 }
            Keyframe { frame: 26; value: 0.48 }
            Keyframe { frame: 55; value: 0.28 }
            Keyframe { frame: 100; value: 0 }
        }
    }
    ParticleSystem { id: sparks; objectName: "velaRevealParticles"; running: true }
    Emitter {
        id: burst
        objectName: "velaRevealEmitter"
        system: sparks
        anchors.centerIn: parent
        width: 54
        height: 24
        emitRate: 0
        maximumEmitted: 20
        lifeSpan: 620
        lifeSpanVariation: 80
        velocity: AngleDirection { angle: 270; angleVariation: 160; magnitude: 54; magnitudeVariation: 26 }
        acceleration: AngleDirection { angle: 90; magnitude: 24 }
        // One burst; there is no ambient or repeating emission.
        Component.onCompleted: burst.burst(20)
    }
    ItemParticle {
        system: sparks
        fade: true
        delegate: Rectangle {
            width: 3
            height: width
            radius: width / 2
            color: root.secondary
        }
    }
}
