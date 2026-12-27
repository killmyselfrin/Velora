pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes

// This overlay has no input handlers. It only exists until the real page
// has opened. The mark lands on the measured Home icon, even after a drag.
Item {
    id: root
    required property real travel
    required property real progress
    required property bool moving
    required property Item mark
    required property Item leftPanel
    required property Item rightPanel

    readonly property real rise: Math.min(1, travel * 2.4)
    readonly property real depart: Math.min(1, progress / 0.96)
    readonly property real startY: height / 2 - 18
    readonly property real launch: Math.max(0, 1 - progress * 2.4)
    readonly property real sizeFactor: Math.min(1, width / 720, height / 440)
    property point destination: Qt.point(width / 2, startY)
    property rect railBounds
    property rect pageBounds
    property real breath: 0

    // Measure after the transform bindings have settled. A direct binding
    // to mapToItem can read last frame's scale if progress changes first.
    function measure(): void {
        if (!moving || progress === 0) return
        if (mark) destination = mark.mapToItem(root, mark.width / 2, mark.height / 2)
        if (leftPanel) railBounds = leftPanel.mapToItem(root, Qt.rect(0, 0, leftPanel.width, leftPanel.height))
        if (rightPanel) pageBounds = rightPanel.mapToItem(root, Qt.rect(0, 0, rightPanel.width, rightPanel.height))
    }

    onProgressChanged: Qt.callLater(root.measure)
    onMarkChanged: Qt.callLater(root.measure)
    onWidthChanged: Qt.callLater(root.measure)
    onHeightChanged: Qt.callLater(root.measure)

    Accessible.role: Accessible.ProgressBar
    Accessible.name: status.text

    NumberAnimation on breath {
        running: root.moving && root.progress === 0
        loops: Animation.Infinite
        from: 0
        to: Math.PI * 2
        duration: 2300
    }

    // Two pairs of tapering contour lines open out from the wing tips.
    // Only the transforms change on each frame. The paths stay tessellated.
    Item {
        x: root.width / 2
        y: root.startY
        opacity: root.moving ? root.rise * root.launch : 0
        scale: root.sizeFactor * (0.66 + root.rise * 0.34 + root.progress * 1.8)
        Repeater {
            model: 2
            delegate: Item {
                id: wing
                required property int index
                transform: Scale { xScale: wing.index ? 1 : -1 }
                rotation: (index ? 1 : -1) * (4 * Math.sin(root.breath) + (1 - root.rise) * 24)
                Shape {
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeWidth: 1.1
                        strokeColor: Qt.alpha(ValoraTheme.accent, 0.52)
                        fillColor: Qt.alpha(ValoraTheme.accent, 0.045)
                        PathSvg { path: "M48 -4 C96 -72 162 -30 257 -92 C215 -11 124 -6 76 -16" }
                    }
                    ShapePath {
                        strokeWidth: 0.9
                        strokeColor: Qt.alpha(ValoraTheme.accentBlue, 0.64)
                        fillColor: "transparent"
                        PathSvg { path: "M70 -1 C126 -36 195 -11 287 -86 M56 6 C124 -2 117 58 194 82 C134 86 90 43 90 23" }
                    }
                    ShapePath {
                        strokeWidth: 1.2
                        strokeColor: Qt.alpha(ValoraTheme.accentSecondary, 0.24)
                        fillColor: Qt.alpha(ValoraTheme.accentBlue, 0.044)
                        PathSvg { path: "M59 2 C160 -7 175 61 235 59 C177 96 107 1 59 2 Z" }
                    }
                }
                Repeater {
                    model: [Qt.point(257, -92), Qt.point(194, 82), Qt.point(287, -86)]
                    delegate: Rectangle {
                        required property point modelData
                        required property int index
                        x: modelData.x - width / 2
                        y: modelData.y - height / 2
                        width: index === 0 ? 5 : 3
                        height: width
                        radius: 1
                        rotation: 45
                        opacity: 0.78 + Math.sin(root.breath + index) * 0.2
                        color: index ? ValoraTheme.accentBlue : ValoraTheme.accent
                    }
                }
            }
        }
    }

    // The pair of strokes traces the two panel boundaries during handoff.
    Repeater {
        model: root.moving && root.progress > 0 ? 2 : 0
        delegate: Rectangle {
            required property int index
            readonly property rect bounds: index === 0 ? root.railBounds : root.pageBounds
            readonly property real t: Math.min(1, Math.max(0, (root.progress - 0.06 * index) * 1.25))
            visible: bounds.width > 0
            x: (1 - t) * (root.width / 2 - (index ? 0 : 44)) + t * bounds.x
            y: (1 - t) * (root.startY - 38) + t * bounds.y
            width: (1 - t) * 44 + t * bounds.width
            height: (1 - t) * 76 + t * bounds.height
            radius: ValoraTheme.radiusHero
            color: "transparent"
            border.width: 1.1
            border.color: index ? ValoraTheme.accentBlue : ValoraTheme.accent
            opacity: Math.sin(t * Math.PI) * 0.54
        }
    }

    ValoraDesktopVelaWidget {
        id: butterfly
        objectName: "settingsArrival"
        readonly property real t: root.mark ? root.depart : 0
        readonly property real arc: Math.sin(Math.PI * t)
        width: 118
        height: 104
        x: root.width / 2 + t * (root.destination.x - root.width / 2) - width / 2
        y: root.startY + t * (root.destination.y - root.startY)
            - 74 * root.sizeFactor * arc - height / 2
        opacity: Math.min(1, root.travel * 7) * (root.mark ? 1 : root.launch)
        scale: (1 - t) * root.sizeFactor * (0.6 + root.rise * 0.4) + t * 0.25
        rotation: root.moving ? -21 * arc : 0
        flutter: root.moving
        airborne: t > 0.02 && t < 0.96
        enabled: false
    }

    Text {
        id: status
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.startY + 68 * root.sizeFactor
        width: Math.min(280, root.width - 30)
        horizontalAlignment: Text.AlignHCenter
        text: qsTr("Opening settings…")
        font.family: ValoraTheme.interfaceFont
        font.pixelSize: 14
        font.weight: Font.Medium
        color: ValoraTheme.text
        opacity: Math.min(1, root.travel * 5) * root.launch
    }
}
