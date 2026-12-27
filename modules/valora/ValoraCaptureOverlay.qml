pragma ComponentBehavior: Bound

import QtQuick

// A live, transparent selection layer. Four dimmed rectangles leave the
// selected pixels untouched, including on fractional-scale outputs.
Item {
    id: root
    required property bool video
    required property bool sound
    required property bool canRecord
    signal entered()
    signal modeRequested(bool video)
    signal soundRequested()
    signal cancelled()
    signal fullRequested(bool keyboard)
    signal regionRequested(int x, int y, int w, int h)

    property point origin
    property point end
    property bool dragging: false
    readonly property int startX: Math.min(origin.x, end.x)
    readonly property int startY: Math.min(origin.y, end.y)
    // 4:2:0 encoders require even dimensions. Keep the readout and saved
    // rectangle aligned; never expand the crop into neighbouring content.
    readonly property int boxWidth: extent(origin.x, end.x)
    readonly property int boxHeight: extent(origin.y, end.y)
    readonly property bool compact: width < (video ? 560 : 448)
    readonly property color ink: video ? ValoraTheme.critical : ValoraTheme.accent
    readonly property color shade: Qt.rgba(0, 0, 0, dragging ? 0.47 : 0.25)

    function extent(a: int, b: int): int {
        const size = Math.abs(b - a)
        return root.video ? size - size % 2 : size
    }

    function pointAt(x: real, y: real): point {
        return Qt.point(Math.round(Math.min(width, Math.max(0, x))),
            Math.round(Math.min(height, Math.max(0, y))))
    }

    focus: true
    Keys.onEscapePressed: root.cancelled()
    Keys.onReturnPressed: if (!root.dragging) root.fullRequested(true)
    Keys.onEnterPressed: if (!root.dragging) root.fullRequested(true)

    Rectangle { width: root.width; height: root.dragging ? root.startY : root.height; color: root.shade }
    Item {
        visible: root.dragging
        x: root.startX
        y: root.startY
        width: root.boxWidth
        height: root.boxHeight

        Rectangle { anchors.right: parent.left; width: root.startX; height: parent.height; color: root.shade }
        Rectangle { anchors.left: parent.right; width: root.width - root.startX - parent.width; height: parent.height; color: root.shade }
        Rectangle { anchors.top: parent.bottom; x: -root.startX; width: root.width; height: root.height - root.startY - parent.height; color: root.shade }

        Rectangle {
            anchors.fill: parent
            anchors.margins: -1
            color: "transparent"
            border.color: root.ink
            border.width: 1
        }
        Repeater {
            model: 4
            delegate: Rectangle {
                required property int index
                x: (index % 2 ? root.boxWidth : 0) - 3
                y: (index > 1 ? root.boxHeight : 0) - 3
                width: 6; height: 6; radius: 2
                color: root.ink
            }
        }
        Rectangle {
            x: Math.max(4 - root.startX, Math.min(root.width - width - root.startX - 4, (root.boxWidth - width) / 2))
            y: root.startY > height + 12 ? -height - 9 : Math.min(root.height - root.startY - height - 4, root.boxHeight + 9)
            width: sizeLabel.implicitWidth + 20
            height: 28
            color: Qt.alpha(ValoraTheme.surfaceDeep, 0.97)
            radius: ValoraTheme.radiusSmall
            border.color: ValoraTheme.borderStrong
            Text {
                id: sizeLabel
                anchors.centerIn: parent
                text: root.boxWidth + " × " + root.boxHeight
                font.pixelSize: ValoraTheme.typeClock
                font.weight: Font.DemiBold
                color: ValoraTheme.text
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        hoverEnabled: true
        preventStealing: true
        cursorShape: Qt.CrossCursor
        onEntered: root.entered()
        onPressed: mouse => {
            if (mouse.button === Qt.RightButton) {
                root.cancelled()
                return
            }
            root.origin = root.pointAt(mouse.x, mouse.y)
            root.end = root.origin
            root.dragging = true
        }
        onPositionChanged: mouse => {
            if (root.dragging) root.end = root.pointAt(mouse.x, mouse.y)
        }
        onCanceled: root.dragging = false
        onReleased: mouse => {
            if (!root.dragging) return
            root.end = root.pointAt(mouse.x, mouse.y)
            root.dragging = false
            if (root.boxWidth >= 2 && root.boxHeight >= 2)
                root.regionRequested(root.startX, root.startY, root.boxWidth, root.boxHeight)
        }
    }

    component Tool: ValoraSurface {
        id: tool
        required property string label
        required property string symbol
        property color tint: ValoraTheme.accent
        signal triggered()

        width: root.compact ? 38 : content.implicitWidth + 24
        height: 38
        activeFocusOnTab: enabled
        Accessible.role: Accessible.Button
        Accessible.name: tool.label
        Accessible.onPressAction: tool.triggered()
        surfaceRadius: ValoraTheme.radius
        interactive: true
        transparentIdle: true
        activeColor: Qt.alpha(tint, 0.17)
        activeBorderColor: Qt.alpha(tint, 0.42)
        hovered: pointer.containsMouse || activeFocus
        pressed: pointer.pressed
        Keys.onSpacePressed: tool.triggered()
        Keys.onReturnPressed: tool.triggered()
        Keys.onEnterPressed: tool.triggered()

        Row {
            id: content
            anchors.centerIn: parent
            spacing: 7
            ValoraIcon {
                anchors.verticalCenter: parent.verticalCenter
                text: tool.symbol
                iconSize: 18
                width: 20
                height: 20
                clip: true
                color: tool.active ? tool.tint : ValoraTheme.textMuted
                fill: tool.active ? 1 : 0
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: !root.compact
                text: tool.label
                width: Math.max(0, Math.min(implicitWidth, (root.width - 80) / (root.video ? 4 : 3) - 51))
                elide: Text.ElideRight
                color: tool.active ? tool.tint : ValoraTheme.text
                font.pixelSize: ValoraTheme.typeClock
                font.weight: Font.DemiBold
            }
        }
        MouseArea {
            id: pointer
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: tool.triggered()
        }
    }

    ValoraSurface {
        id: tray
        visible: !root.dragging
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.min(72, Math.round(root.height * 0.08))
        width: tools.implicitWidth + 16
        height: 54
        raised: true
        surfaceRadius: ValoraTheme.radiusHero
        idleColor: Qt.alpha(ValoraTheme.surfaceDeep, 0.97)
        idleBorderColor: ValoraTheme.borderStrong
        transformOrigin: Item.Top
        Component.onCompleted: if (ValoraMotion.panelTransformEnabled) arrive.start()
        NumberAnimation {
            id: arrive
            target: tray
            property: "scale"
            from: 0.95
            to: 1
            duration: ValoraMotion.shortDuration
            easing.type: ValoraMotion.easeEmphasized
        }

        Row {
            id: tools
            anchors.centerIn: parent
            spacing: 4
            Tool {
                objectName: "capturePhoto"
                active: !root.video
                label: qsTr("Screenshot")
                symbol: "screenshot_region"
                onTriggered: root.modeRequested(false)
            }
            Tool {
                objectName: "captureVideo"
                visible: root.canRecord
                active: root.video
                tint: ValoraTheme.critical
                label: qsTr("Record")
                symbol: "fiber_manual_record"
                onTriggered: root.modeRequested(true)
            }
            Tool {
                objectName: "captureAudio"
                visible: root.video
                active: root.sound
                label: root.sound ? qsTr("System audio") : qsTr("No sound")
                symbol: root.sound ? "volume_up" : "volume_off"
                onTriggered: root.soundRequested()
            }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 1; height: 22
                color: ValoraTheme.borderStrong
            }
            Tool {
                objectName: "captureScreen"
                label: qsTr("Full screen")
                symbol: "desktop_windows"
                onTriggered: root.fullRequested(false)
            }
            ValoraIconButton {
                objectName: "captureClose"
                icon: "close"
                buttonSize: 38
                transparentIdle: true
                Accessible.name: qsTr("Cancel")
                onClicked: root.cancelled()
            }
        }
    }

    Rectangle {
        visible: !root.dragging
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: tray.y
        width: Math.min(root.width - 16, hint.implicitWidth + 28)
        height: 32
        radius: height / 2
        color: Qt.alpha(ValoraTheme.surfaceDeep, 0.96)
        border.color: ValoraTheme.borderStrong
        Text {
            id: hint
            anchors.centerIn: parent
            width: parent.width - 20
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: root.compact ? qsTr("Drag to select · Esc to cancel")
                : qsTr("Drag to select   ·   Enter for full screen   ·   Esc to cancel")
            color: ValoraTheme.text
            font.pixelSize: ValoraTheme.typeClock
            font.weight: Font.Medium
        }
    }
}
