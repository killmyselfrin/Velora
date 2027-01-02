pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import QtQuick.Controls as Controls

import qs.modules.valora.services

ValoraSurface {
    id: root

    readonly property var notifications: ValoraNotifications.list.slice().reverse()
    readonly property bool compact: height < 148

    implicitHeight: 320
    // Match Valora Flow's shared quiet glass on the notification rail.
    surfaceRadius: ValoraTheme.radiusHero
    raised: false
    showSheen: true
    showInnerRim: true
    idleColor: notifications.length ? ValoraTheme.surfaceSubtle : ValoraTheme.surfaceRaised
    idleBorderColor: ValoraTheme.borderFaint
    clip: true
    showStateRail: false
    stateRailColor: ValoraNotifications.silent ? ValoraTheme.textFaint : ValoraTheme.accent
    stateRailOpacity: 0
    stateRailWidth: 2
    stateRailLength: 30

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: root.compact ? ValoraTheme.spacingTiny : ValoraTheme.spacing
        spacing: root.compact ? ValoraTheme.spacingTiny : ValoraTheme.spacingSmall

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: root.compact ? 28 : 32
            spacing: ValoraTheme.spacingSmall

            Text {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.leftMargin: ValoraTheme.spacingTiny
                font.family: ValoraTheme.interfaceFont
                text: qsTr("Notifications")
                color: ValoraTheme.text
                font.pixelSize: ValoraTheme.typeBody
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }

            ValoraSurface {
                visible: ValoraNotifications.unread > 0
                implicitWidth: unreadBadge.implicitWidth + ValoraTheme.spacing
                implicitHeight: 22
                surfaceRadius: ValoraTheme.radius
                active: true
                showSheen: false
                showInnerRim: false

                Row {
                    id: unreadBadge
                    anchors.centerIn: parent
                    spacing: ValoraTheme.spacingTiny
                    ValoraIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "mark_email_unread"
                        iconSize: 13
                        color: ValoraTheme.accent
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        font.family: ValoraTheme.interfaceFont
                        text: String(ValoraNotifications.unread)
                        Accessible.name: qsTr("%1 unread").arg(ValoraNotifications.unread)
                        color: ValoraTheme.accent
                        font.pixelSize: ValoraTheme.typeMicro
                        font.weight: Font.DemiBold
                    }
                }
            }

            ActionButton {
                icon: active ? "timer_off" : "timer"
                active: ValoraNotifications.focusActive
                tooltip: active ? qsTr("End focus") : qsTr("Focus for 25 minutes")
                onTriggered: {
                    if (active)
                        ValoraState.resetFocus()
                    else
                        ValoraState.toggleFocus()
                }
            }

            ActionButton {
                icon: ValoraNotifications.silent ? "notifications_off" : "notifications_active"
                active: ValoraNotifications.silent
                tooltip: ValoraNotifications.silent
                    ? qsTr("Resume notification popups")
                    : qsTr("Pause notification popups")
                onTriggered: ValoraNotifications.silent = !ValoraNotifications.silent
            }

            ActionButton {
                visible: enabled
                icon: "done_all"
                tooltip: qsTr("Mark all read")
                enabled: ValoraNotifications.unread > 0
                onTriggered: ValoraNotifications.markAllRead()
            }

            ActionButton {
                visible: enabled
                icon: "delete_sweep"
                tooltip: qsTr("Clear all notifications")
                enabled: ValoraNotifications.list.length > 0
                onTriggered: ValoraNotifications.discardAllNotifications()
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: ValoraTheme.divider
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            ListView {
                id: listView
                anchors.fill: parent
                clip: true
                spacing: ValoraTheme.spacingSmall
                model: root.notifications
                boundsBehavior: Flickable.StopAtBounds
                flickDeceleration: 2400
                Controls.ScrollBar.vertical: Controls.ScrollBar {
                    id: scrollBar
                    policy: listView.contentHeight > listView.height ? Controls.ScrollBar.AlwaysOn : Controls.ScrollBar.AlwaysOff
                    width: 7
                    padding: 1
                    background: null
                    contentItem: Rectangle {
                        implicitWidth: 5
                        radius: width / 2
                        color: scrollBar.pressed || scrollBar.hovered ? ValoraTheme.accent : ValoraTheme.borderStrong
                    }
                }

                delegate: Item {
                    id: centerEntry
                    required property var modelData
                    property bool entered: false

                    width: Math.max(0, listView.width - (scrollBar.visible ? scrollBar.width + ValoraTheme.spacingTiny : 0))
                    height: card.implicitHeight
                    opacity: entered || !ValoraMotion.panelMotionEnabled || !root.visible ? 1 : 0

                    Component.onCompleted: entered = true

                    Behavior on opacity {
                        enabled: ValoraMotion.panelMotionEnabled && root.visible
                        NumberAnimation { duration: ValoraMotion.standard; easing.type: ValoraMotion.easeStandard }
                    }

                    ValoraNotificationCard {
                        id: card
                        width: parent.width
                        notification: centerEntry.modelData
                        compact: true
                    }
                }
            }

            Item {
                id: quiet
                anchors.fill: parent
                visible: root.notifications.length === 0
                // Keep one line legible even when the drawer has very little height.
                readonly property bool inlineArt: height < 82
                readonly property real room: inlineArt ? Math.min(height, 58) : Math.min(134, height - caption.implicitHeight - ValoraTheme.spacingSmall)
                readonly property bool illustrated: room >= 34 && width >= (inlineArt ? caption.implicitWidth + 136 : 148)

                Item {
                    id: flight
                    visible: quiet.illustrated
                    width: 280
                    height: 128
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.horizontalCenterOffset: quiet.inlineArt ? -(caption.implicitWidth + ValoraTheme.spacingSmall) / 2 : 0
                    anchors.verticalCenterOffset: quiet.inlineArt ? 0 : -(caption.implicitHeight + ValoraTheme.spacingSmall) / 2
                    scale: Math.max(0, Math.min(quiet.width / width, quiet.room / height))

                    // Finish each arrival at the same perch. Hover can wake
                    // Vela later, without rendering an empty inbox at 60 Hz.
                    property real landing: 1
                    readonly property bool animate: visible && ValoraMotion.transformMotionEnabled
                    onAnimateChanged: {
                        if (animate) approach.restart()
                        else {
                            approach.stop()
                            landing = 1
                        }
                    }
                    NumberAnimation {
                        id: approach
                        target: flight
                        property: "landing"
                        from: 0
                        to: 1
                        duration: Math.min(1400, 6 * ValoraMotion.panelEnterDuration)
                        easing.type: Easing.InOutSine
                    }
                    PathInterpolator {
                        id: arc
                        progress: flight.landing
                        path: Path {
                            startX: 54; startY: 72
                            PathCubic { control1X: 86; control1Y: 66; control2X: 94; control2Y: 106; x: 123; y: 91 }
                            PathCubic { control1X: 149; control1Y: 82; control2X: 155; control2Y: 43; x: 174; y: 59 }
                        }
                    }

                    // A single, tapered loop behind Vela. The path is fixed in the
                    // scene graph, including while the wings move.
                    Shape {
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer
                        ShapePath {
                            strokeWidth: -1
                            fillGradient: LinearGradient {
                                x1: 8; y1: 0; x2: 172; y2: 0
                                GradientStop { position: 0; color: "transparent" }
                                GradientStop { position: 0.62; color: ValoraTheme.accentBlue }
                                GradientStop { position: 1; color: ValoraTheme.accent }
                            }
                            PathSvg { path: "M5 87 C68 45 100 118 119 95 C133 77 103 64 93 86 C80 115 131 128 165 82 C134 131 76 116 91 85 C102 60 136 78 120 96 C99 121 68 47 5 87 Z" }
                        }
                        opacity: 0.62 * flight.landing
                    }

                    ValoraDesktopVelaWidget {
                        id: restingVela
                        x: arc.x - width / 2
                        y: arc.y - height / 2
                        width: 124
                        height: 104
                        scale: 0.56 + 0.44 * flight.landing
                        rotation: 17 + 13 * Math.sin(2 * Math.PI * flight.landing)
                        airborne: approach.running && flight.landing < 0.79
                        flutter: approach.running
                        effort: 1 - flight.landing
                    }
                }

                Text {
                    id: caption
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: quiet.illustrated && !quiet.inlineArt ? (flight.height * flight.scale + ValoraTheme.spacingSmall) / 2 : 0
                    anchors.horizontalCenterOffset: quiet.illustrated && quiet.inlineArt ? (flight.width * flight.scale + ValoraTheme.spacingSmall) / 2 : 0
                    width: Math.min(implicitWidth, parent.width)
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    font.family: ValoraTheme.interfaceFont
                    text: qsTr("No notifications")
                    color: ValoraTheme.textMuted
                    font.pixelSize: ValoraTheme.typeLabel
                }
            }
        }
    }

    component ActionButton: ValoraIconButton {
        id: action

        property string tooltip: ""
        Accessible.name: tooltip
        ValoraHint {
            visible: action.visible && action.hovered
            text: action.tooltip
        }
        signal triggered()

        buttonSize: 28
        iconSize: 14
        emphasized: active
        transparentIdle: !active
        showSheen: false
        hoverScale: 1
        pressedScale: 1
        onClicked: action.triggered()
    }
}
