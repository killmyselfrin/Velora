pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

Item {
    id: root

    required property string identityText
    property url avatarSource
    required property string timeText
    required property string dateText

    property bool expanded: false
    property bool recording: false
    signal captureRequested()
    signal layoutRequested()
    signal launcherRequested()
    signal settingsRequested()

    property bool drawer: false
    readonly property bool singleRow: drawer && width >= 340
    readonly property bool compactHeader: !singleRow && width < 660
    readonly property bool iconSearch: singleRow || width < 300

    implicitHeight: headerLayout.implicitHeight + 2 * headerLayout.anchors.margins

    ValoraSurface {
        anchors.fill: parent
        visible: !root.drawer
        surfaceRadius: ValoraTheme.radiusLarge
        raised: true
        idleColor: ValoraTheme.surfaceRaised
        idleBorderColor: ValoraTheme.borderFaint
    }

    GridLayout {
        id: headerLayout
        anchors.fill: parent
        anchors.margins: root.singleRow ? 7 : ValoraTheme.spacing
        columnSpacing: ValoraTheme.spacingSmall
        rowSpacing: ValoraTheme.spacing
        columns: root.compactHeader ? 2 : 3

        RowLayout {
            Layout.row: 0
            Layout.column: 0
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: ValoraTheme.spacingSmall

            ValoraProfileAvatar {
                Layout.preferredWidth: 38
                Layout.preferredHeight: 38
                visible: root.width >= 270
                identity: root.identityText
                source: root.avatarSource
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 2

                Text {
                    font.family: ValoraTheme.interfaceFont
                    Layout.fillWidth: true
                    text: root.singleRow && root.identityText ? root.identityText : qsTr("Control Center")
                    textFormat: Text.PlainText
                    color: ValoraTheme.text
                    font.pixelSize: ValoraTheme.typeTitle
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }

                Text {
                    font.family: ValoraTheme.interfaceFont
                    Layout.fillWidth: true
                    text: root.singleRow ? root.dateText : root.identityText
                    textFormat: Text.PlainText
                    visible: text.length > 0
                    color: ValoraTheme.textMuted
                    font.pixelSize: ValoraTheme.typeLabel
                    elide: Text.ElideMiddle
                }
            }
        }

        ColumnLayout {
            visible: !root.singleRow
            Layout.row: 0
            Layout.column: 1
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            Layout.maximumWidth: Math.max(0, root.width * 0.44)
            spacing: 0

            Text {
                font.family: ValoraTheme.interfaceFont
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignRight
                elide: Text.ElideRight
                text: root.timeText
                color: ValoraTheme.text
                font.pixelSize: ValoraTheme.typeDisplay + (root.compactHeader ? 9 : 2)
                font.weight: Font.DemiBold
            }

            Text {
                font.family: ValoraTheme.interfaceFont
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignRight
                elide: Text.ElideRight
                text: root.dateText
                color: ValoraTheme.textMuted
                font.pixelSize: ValoraTheme.typeLabel
            }
        }

        RowLayout {
            objectName: "controlCenterActions"
            Layout.row: root.compactHeader ? 1 : 0
            Layout.column: root.compactHeader ? 0 : 2
            Layout.columnSpan: root.compactHeader ? 2 : 1
            Layout.fillWidth: root.compactHeader
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            spacing: ValoraTheme.spacingSmall

            ValoraSurface {
                id: searchButton
                objectName: "controlCenterSearch"
                Layout.fillWidth: root.compactHeader
                Layout.minimumWidth: 36
                Layout.preferredWidth: root.compactHeader || root.singleRow ? 36 : 210
                Layout.preferredHeight: 36
                surfaceRadius: ValoraTheme.radius
                interactive: true
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Search")
                Accessible.onPressAction: root.launcherRequested()
                hovered: searchMouse.containsMouse || activeFocus
                pressed: searchMouse.pressed
                activeFocusOnTab: true
                transparentIdle: root.iconSearch
                idleColor: ValoraTheme.surfaceSubtle
                ValoraHint { visible: root.iconSearch && searchButton.hovered; text: searchButton.Accessible.name }
                idleBorderColor: ValoraTheme.borderFaint
                hoverBorderColor: ValoraTheme.borderStrong

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: root.iconSearch ? 0 : ValoraTheme.spacing
                    anchors.rightMargin: root.iconSearch ? 0 : ValoraTheme.spacing
                    spacing: ValoraTheme.spacingSmall

                    ValoraIcon {
                        Layout.fillWidth: root.iconSearch
                        text: "search"
                        iconSize: 18
                        color: searchButton.hovered ? ValoraTheme.accent : ValoraTheme.textMuted
                    }

                    Text {
                        font.family: ValoraTheme.interfaceFont
                        visible: !root.iconSearch
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: qsTr("Search")
                        color: ValoraTheme.text
                        font.pixelSize: ValoraTheme.typeBody
                        elide: Text.ElideRight
                    }

                    Text {
                        font.family: ValoraTheme.interfaceFont
                        visible: !root.compactHeader && !root.singleRow
                        text: "SUPER + R"
                        color: ValoraTheme.textFaint
                        font.pixelSize: ValoraTheme.typeCaption
                    }
                }

                MouseArea {
                    id: searchMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onPressed: searchButton.forceActiveFocus()
                    onClicked: root.launcherRequested()
                }

                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                        if (!event.isAutoRepeat) root.launcherRequested()
                        event.accepted = true
                    }
                }
            }

            HeaderButton {
                objectName: "controlCenterCapture"
                visible: root.drawer
                icon: root.recording ? "stop_circle" : "screenshot_region"
                emphasized: root.recording
                emphasisColor: ValoraTheme.critical
                Accessible.name: root.recording ? qsTr("Stop recording") : qsTr("Screenshot or recording")
                onClicked: root.captureRequested()
            }

            HeaderButton {
                objectName: "controlCenterLayout"
                icon: root.expanded ? "close_fullscreen" : "open_in_full"
                Accessible.name: root.expanded ? qsTr("Compact controls") : qsTr("Expand controls")
                onClicked: root.layoutRequested()
            }

            HeaderButton {
                objectName: "controlCenterSettings"
                icon: "settings"
                Accessible.name: qsTr("Settings")
                onClicked: root.settingsRequested()
            }
        }
    }

    component HeaderButton: ValoraIconButton {
        id: action
        Layout.preferredWidth: 36
        Layout.preferredHeight: 36
        buttonSize: 36
        iconSize: 18
        transparentIdle: true
        showSheen: false
        ValoraHint { visible: action.pointerInside && !action.pressed; text: action.Accessible.name }
        Accessible.role: Accessible.Button
        Accessible.onPressAction: clicked()
    }
}
