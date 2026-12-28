pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

Item {
    id: root

    property var pageInfo: null
    property var displayedPageInfo: null
    property bool compact: false
    property int direction: 1

    implicitHeight: compact ? 54 : 62

    function syncImmediately(): void {
        headerSwap.stop()
        root.displayedPageInfo = root.pageInfo
        headerContent.opacity = 1
        headerTranslate.x = 0
    }

    onPageInfoChanged: {
        const animate = root.displayedPageInfo && ValoraMotion.transformMotionEnabled
        root.syncImmediately()
        if (animate) headerSwap.start()
    }
    Component.onCompleted: root.syncImmediately()

    Item {
        id: headerContent
        anchors.fill: parent
        opacity: 1

        transform: Translate {
            id: headerTranslate
            x: 0
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: root.compact ? ValoraTheme.panelPadding : 22
            anchors.rightMargin: root.compact ? ValoraTheme.panelPadding : 22
            spacing: ValoraTheme.spacing + 2

            ValoraSurface {
                Layout.preferredWidth: root.compact ? 32 : 38
                Layout.preferredHeight: root.compact ? 32 : 38
                surfaceRadius: ValoraTheme.radius
                active: false
                raised: false
                idleColor: ValoraTheme.accentSoft
                showSheen: false
                showInnerRim: false
                idleBorderColor: "transparent"

                ValoraIcon {
                    anchors.centerIn: parent
                    text: root.displayedPageInfo?.icon ?? "settings"
                    iconSize: root.compact ? 18 : 21
                    fill: 1
                    symbolWeight: 550
                    grade: 30
                    color: ValoraTheme.accent
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 2

                Text {
                    font.family: ValoraTheme.interfaceFont
                    Layout.fillWidth: true
                    text: root.displayedPageInfo?.name ?? qsTr("Settings")
                    color: ValoraTheme.text
                    font.pixelSize: root.compact ? ValoraTheme.typeTitle : ValoraTheme.typeDisplay
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }

                Text {
                    font.family: ValoraTheme.interfaceFont
                    Layout.fillWidth: true
                    text: root.displayedPageInfo?.subtitle ?? ""
                    color: ValoraTheme.textMuted
                    font.pixelSize: ValoraTheme.typeClock
                    elide: Text.ElideRight
                }
            }
        }
    }


    Rectangle {
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            leftMargin: root.compact ? ValoraTheme.panelPadding : 22
            rightMargin: root.compact ? ValoraTheme.panelPadding : 22
        }
        height: 1
        color: ValoraTheme.borderFaint
    }

    ParallelAnimation {
        id: headerSwap
        NumberAnimation {
            target: headerContent
            property: "opacity"
            from: 0.75
            to: 1
            duration: ValoraMotion.micro
            easing.type: ValoraMotion.easeStandard
        }
        NumberAnimation {
            target: headerTranslate
            property: "x"
            from: root.direction * 6
            to: 0
            duration: Math.min(170, ValoraMotion.standard)
            easing.type: ValoraMotion.easeEmphasized
        }
    }
}
