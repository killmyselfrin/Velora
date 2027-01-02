pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes

// The two ribbons on each side hinge independently. Only their transforms
// change in flight, so each outline can stay in the scene graph.
Item {
    id: root
    implicitWidth: 154
    implicitHeight: 138

    property bool compact: false
    property bool flutter: false
    property bool airborne: false
    property bool resting: false
    property bool gliding: false
    property real effort: 0
    property real tilt: 0
    property real beat: 0
    property real fold: 0
    property real trailingFold: 0
    // A desktop flight already owns a frame clock. Reuse it instead of
    // scheduling a second animation driver for the wings on every output.
    property bool externalClock: false
    property bool motionAllowed: true
    readonly property bool moving: visible && motionAllowed && ValoraMotion.transformMotionEnabled
    readonly property bool animating: moving && (flutter || greeting.running)
    readonly property bool localClockRunning: strokes.running
    readonly property bool greetingActive: greeting.running

    // A caller can acknowledge a discrete UI event without keeping the
    // mascot awake. Ignore hidden/reduced-motion instances and active flight.
    function wake(reason: string): void {
        if (!root.moving || !root.enabled || root.airborne)
            return
        greeting.reason = reason === "return" ? "return" : "hover"
        greeting.restart()
    }

    onMovingChanged: {
        if (!moving) {
            greeting.stop()
            settle.stop()
            fold = trailingFold = 0
        }
    }
    readonly property color tip: ValoraTheme.accent
    readonly property color base: ValoraTheme.accentBlue
    readonly property color highlight: Qt.tint(tip, Qt.rgba(ValoraTheme.text.r, ValoraTheme.text.g, ValoraTheme.text.b, 0.62))
    readonly property color shade: Qt.tint(base, Qt.rgba(ValoraTheme.background.r, ValoraTheme.background.g, ValoraTheme.background.b, 0.32))
    Accessible.name: qsTr("Vela")
    Accessible.role: Accessible.Graphic

    HoverHandler {
        id: pointer
        enabled: root.moving && !root.airborne && root.enabled
        onHoveredChanged: if (hovered) root.wake("hover")
    }
    Timer {
        id: greeting
        property string reason: "hover"
        interval: reason === "return" ? 850 : 1150
    }

    function advanceStroke(frameSeconds: real): void {
        if (!root.animating || !Number.isFinite(frameSeconds) || frameSeconds <= 0)
            return
        const dt = Math.min(frameSeconds, 0.05)
        const hz = !root.airborne ? (greeting.running && greeting.reason === "return" ? 2.35 : 1.75)
            : root.resting ? 0.55 : 3.8 + 2.4 * root.effort
        root.beat = (root.beat + dt * hz * 2 * Math.PI) % (2 * Math.PI)
        const stroke = (1 - Math.cos(root.beat)) / 2
        const target = !root.airborne ? (greeting.running && greeting.reason === "return" ? 38 : 52) * stroke : root.resting ? 34 + stroke * 12
            : root.gliding ? 10 : 4 + 73 * stroke
        root.fold += (target - root.fold) * (1 - Math.exp(-dt * 55))
        root.trailingFold += (root.fold - root.trailingFold) * (1 - Math.exp(-dt * 27))
    }

    onAnimatingChanged: {
        if (animating) {
            settle.stop()
        } else if (root.moving) {
            settle.restart()
        } else {
            root.fold = root.trailingFold = 0
        }
    }

    FrameAnimation {
        id: strokes
        running: root.animating && !root.externalClock
        onTriggered: root.advanceStroke(frameTime)
    }

    ParallelAnimation {
        id: settle
        NumberAnimation { target: root; property: "fold"; to: 0; duration: 180; easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "trailingFold"; to: 0; duration: 240; easing.type: Easing.OutCubic }
    }

    Item {
        id: mark
        anchors.centerIn: parent
        width: 200
        height: 160
        scale: Math.min(root.width / width, root.height / height)
        rotation: pointer.hovered ? 10 * (pointer.point.position.x / Math.max(1, root.width) - 0.5)
            : greeting.running && greeting.reason === "return" ? -5 : 0
        Behavior on rotation {
            enabled: root.moving
            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }

        Repeater {
            model: 2
            delegate: Item {
                id: half
                required property int index
                readonly property int side: index ? 1 : -1
                x: mark.width / 2
                width: mark.width / 2
                height: mark.height
                transform: Scale { xScale: half.side }

                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    transform: Rotation {
                        origin.y: 80
                        axis { x: 0; y: 1; z: 0 }
                        angle: half.side * Math.min(80 - Math.abs(root.tilt), root.fold) + root.tilt
                    }
                    ShapePath {
                        strokeWidth: -1
                        fillGradient: LinearGradient {
                            x1: 5; y1: 92; x2: 95; y2: 10
                            GradientStop { position: 0; color: root.base }
                            GradientStop { position: 0.55; color: root.tip }
                            GradientStop { position: 1; color: root.highlight }
                        }
                        PathSvg { path: "M3 92 C6 50 47 48 95 10 C83 38 85 62 57 69 Q20 76 3 92 Z" }
                    }
                    ShapePath {
                        strokeWidth: -1
                        fillColor: root.shade
                        PathSvg { path: "M3 92 Q9 70 44 57 Q72 46 95 10 C73 71 36 56 3 92 Z" }
                    }
                }
                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    transform: Rotation {
                        origin.y: 80
                        axis { x: 0; y: 1; z: 0 }
                        angle: half.side * Math.min(75 - Math.abs(root.tilt), root.trailingFold) + root.tilt
                    }
                    ShapePath {
                        strokeWidth: -1
                        fillGradient: LinearGradient {
                            x1: 56; y1: 84; x2: 28; y2: 150
                            GradientStop { position: 0; color: root.tip }
                            GradientStop { position: 1; color: root.base }
                        }
                        PathSvg { path: "M4 100 C22 77 73 65 62 92 C55 111 29 102 41 150 C29 145 1 123 12 110 Q18 102 48 89 C36 86 14 92 4 100 Z" }
                    }
                    ShapePath {
                        strokeWidth: -1
                        fillColor: root.shade
                        PathSvg { path: "M4 100 C22 77 73 65 62 92 Q58 102 47 108 C65 85 31 81 4 100 Z" }
                    }
                }
            }
        }
    }
}
