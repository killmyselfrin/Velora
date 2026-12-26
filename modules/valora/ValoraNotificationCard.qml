pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.modules.valora.config
import qs.modules.valora.services

ValoraSurface {
    id: root

    required property var notification
    property bool compact: false

    readonly property var styleConfig: ValoraConfig.style ?? ({})
    readonly property bool effectiveCompact: compact || Boolean(styleConfig.notificationCompact ?? false)
    readonly property real notificationScale: Math.min(1.15, Math.max(0.85, Number(styleConfig.notificationScale) || 1))
    readonly property int inset: Math.round((effectiveCompact ? 8 : 12) * notificationScale)
    readonly property bool singleLineHeader: effectiveCompact && width >= 320
    readonly property string title: String(notification.summary || notification.appName || qsTr("Notification"))
    readonly property string sender: String(notification.appName ?? "").trim()
    readonly property string sentAt: notification.time > 0
        ? Qt.formatTime(new Date(notification.time), ValoraConfig.barClock24Hour ? "HH:mm" : "h:mm AP") : ""
    readonly property int styleBodyLines: Math.max(1, Math.min(6, Number(styleConfig.notificationBodyLines ?? 4)))
    property int bodyLineLimit: effectiveCompact ? Math.min(2, styleBodyLines) : styleBodyLines
    readonly property bool criticalNotification: notification.urgency === "critical"
    readonly property string notificationIconSource: String(notification.image ?? "").length > 0
        ? String(notification.image)
        : String(notification.appIcon ?? "")

    // Measure the scaled content once. Multiplying the card again used to
    // crop the bottom action at 85% and leave a blank strip at 115%.
    implicitHeight: Math.ceil(content.implicitHeight + 2 * inset)
    surfaceRadius: Math.round((effectiveCompact ? 12 : 14) * notificationScale)
    raised: false
    showSheen: false
    border.color: criticalNotification
        ? ValoraTheme.critical
        : ValoraTheme.borderFaint
    color: criticalNotification
        ? Qt.rgba(ValoraTheme.critical.r, ValoraTheme.critical.g, ValoraTheme.critical.b, 0.06)
        : ValoraTheme.surfaceDeep
    clip: true

    Rectangle {
        anchors {
            left: parent.left
            top: parent.top
            bottom: parent.bottom
            leftMargin: 2
            topMargin: 10
            bottomMargin: 10
        }
        width: 3
        radius: 2
        color: root.criticalNotification ? ValoraTheme.critical : ValoraTheme.accent
        opacity: root.criticalNotification ? 1 : 0.50
    }

    ColumnLayout {
        id: content
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            margins: root.inset
        }
        spacing: root.effectiveCompact ? 5 : 7

        RowLayout {
            Layout.fillWidth: true
            spacing: root.effectiveCompact ? 8 : 10

            Rectangle {
                Layout.preferredWidth: Math.round((root.effectiveCompact ? 32 : 36) * root.notificationScale)
                Layout.preferredHeight: Layout.preferredWidth
                radius: root.effectiveCompact ? 9 : 10
                color: ValoraTheme.surfaceRaised
                border.width: 1
                border.color: root.criticalNotification ? ValoraTheme.critical : ValoraTheme.borderFaint
                clip: true

                ValoraAdaptiveIcon {
                    id: appIcon
                    anchors.centerIn: parent
                    iconSource: root.notificationIconSource
                    iconSize: root.effectiveCompact ? 20 : 22
                    fallbackColor: root.criticalNotification ? ValoraTheme.critical : ValoraTheme.textFaint
                    visible: root.notificationIconSource.length > 0
                }

                ValoraIcon {
                    anchors.centerIn: parent
                    visible: !appIcon.visible
                    text: root.criticalNotification ? "warning" : "notifications"
                    iconSize: root.effectiveCompact ? 17 : 19
                    fill: root.criticalNotification ? 1 : 0
                    symbolWeight: root.criticalNotification ? 560 : 390
                    color: root.criticalNotification ? ValoraTheme.critical : ValoraTheme.textFaint
                }
            }

            GridLayout {
                id: message
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                columns: root.singleLineHeader ? 2 : 1
                rowSpacing: 2
                columnSpacing: ValoraTheme.spacingSmall

                RowLayout {
                    Layout.maximumWidth: root.singleLineHeader ? Math.max(50, (root.width - 156) * 0.34) : Infinity
                    Layout.minimumWidth: 0
                    Layout.fillWidth: !root.singleLineHeader
                    visible: senderLabel.visible || urgency.visible
                    spacing: ValoraTheme.spacingTiny
                    Text {
                        id: senderLabel
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        visible: root.sender.length > 0 && root.sender !== root.title
                        text: root.sender
                        textFormat: Text.PlainText
                        color: ValoraTheme.textMuted
                        font.family: ValoraTheme.interfaceFont
                        font.pixelSize: Math.round(ValoraTheme.typeLabel * root.notificationScale)
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }
                    Text {
                        id: urgency
                        visible: root.criticalNotification
                        text: qsTr("Urgent")
                        color: ValoraTheme.critical
                        font.family: ValoraTheme.interfaceFont
                        font.pixelSize: ValoraTheme.typeCaption
                        font.weight: Font.DemiBold
                    }
                }

                Text {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.columnSpan: senderLabel.visible || urgency.visible ? 1 : message.columns
                    text: root.title
                    textFormat: Text.PlainText
                    color: ValoraTheme.text
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: Math.round(ValoraTheme.typeBody * root.notificationScale)
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Text {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.columnSpan: message.columns
                    visible: text.length > 0
                    text: root.notification.body
                    textFormat: Text.PlainText
                    color: ValoraTheme.textMuted
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: Math.round((root.effectiveCompact ? ValoraTheme.typeLabel : ValoraTheme.typeClock) * root.notificationScale)
                    lineHeight: 1.1
                    wrapMode: Text.Wrap
                    maximumLineCount: root.bodyLineLimit
                    elide: Text.ElideRight
                }
            }

            Text {
                visible: root.sentAt.length > 0 && root.width >= 340
                text: root.sentAt
                color: ValoraTheme.textMuted
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeCaption
            }

            ValoraIconButton {
                buttonSize: root.effectiveCompact ? 27 : 29
                iconSize: 14
                icon: "close"
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Close") + " · " + root.title
                Accessible.onPressAction: clicked()
                transparentIdle: true
                showSheen: false
                hoverScale: 1
                pressedScale: 1
                onClicked: ValoraNotifications.discardNotification(root.notification.notificationId)
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: root.notification.actions.length > 0
            spacing: 6

            Item { Layout.fillWidth: true }

            Repeater {
                model: root.notification.actions.slice(0, root.effectiveCompact ? 1 : 2)

                delegate: ValoraSurface {
                    id: actionButton
                    required property var modelData

                    Layout.minimumWidth: 0
                    Layout.preferredWidth: Math.max(72, actionLabel.implicitWidth + 20)
                    Layout.maximumWidth: Math.max(0, (content.width - 6) / Math.max(1, Math.min(root.notification.actions.length, root.effectiveCompact ? 1 : 2)))
                    Layout.preferredHeight: root.effectiveCompact ? 28 : 32
                    Accessible.role: Accessible.Button
                    Accessible.name: actionLabel.text
                    Accessible.onPressAction: invoke()
                    function invoke(): void {
                        ValoraNotifications.attemptInvokeAction(root.notification.notificationId, modelData.identifier)
                    }
                    surfaceRadius: 8
                    raised: false
                    showSheen: false
                    interactive: true
                    hovered: actionMouse.containsMouse || activeFocus
                    pressed: actionMouse.pressed
                    hoverScale: 1
                    pressedScale: 1
                    activeFocusOnTab: true
                    border.color: hovered ? ValoraTheme.borderStrong : ValoraTheme.borderFaint
                    color: hovered ? ValoraTheme.surfaceRaised : ValoraTheme.surfaceSubtle

                    Text {
                        id: actionLabel
                        anchors.centerIn: parent
                        width: Math.max(0, parent.width - 16)
                        elide: Text.ElideRight
                        horizontalAlignment: Text.AlignHCenter
                        text: actionButton.modelData.text
                        textFormat: Text.PlainText
                        color: actionButton.pressed || actionButton.hovered
                            ? ValoraTheme.text
                            : ValoraTheme.textMuted
                        font.family: ValoraTheme.interfaceFont
                        font.pixelSize: Math.round(ValoraTheme.typeLabel * root.notificationScale)
                        font.weight: Font.Medium

                        Behavior on color { ColorAnimation { duration: ValoraMotion.micro } }
                    }

                    MouseArea {
                        id: actionMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onPressed: actionButton.forceActiveFocus()
                        onClicked: actionButton.invoke()
                    }

                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            if (!event.isAutoRepeat) actionButton.invoke()
                            event.accepted = true
                        }
                    }
                }
            }
        }
    }
}
