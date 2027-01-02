pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

Item {
    id: root

    property var pageInfo: null
    property var displayedPageInfo: null
    property bool compact: false
    property int direction: 1

    readonly property bool tight: width < 500
    readonly property int inset: Math.min(22, Math.max(8, compact ? ValoraTheme.panelPadding : 22))
    implicitHeight: Math.max(compact ? 58 : 66, headerLayout.implicitHeight + (tight ? 16 : 20))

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
            id: headerLayout
            anchors.fill: parent
            anchors.leftMargin: root.inset
            anchors.rightMargin: root.inset
            anchors.topMargin: root.tight ? 8 : 10
            anchors.bottomMargin: root.tight ? 8 : 10
            spacing: ValoraTheme.spacing + 2

            ValoraSurface {
                visible: root.width >= 300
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
                spacing: 3

                Text {
                    Layout.fillWidth: true
                    visible: !root.tight && text !== ""
                    text: root.displayedPageInfo?.group ?? ""
                    textFormat: Text.PlainText
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: ValoraTheme.typeLabel
                    font.letterSpacing: 0.6
                    font.weight: Font.DemiBold
                    color: ValoraTheme.textMuted
                    elide: Text.ElideRight
                }

                Text {
                    id: title
                    objectName: "settingsHeaderTitle"
                    font.family: ValoraTheme.interfaceFont
                    Layout.fillWidth: true
                    text: root.displayedPageInfo?.name ?? qsTr("Settings")
                    color: ValoraTheme.text
                    font.pixelSize: root.compact ? ValoraTheme.typeTitle : ValoraTheme.typeDisplay
                    font.weight: Font.DemiBold
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }

                Text {
                    id: subtitle
                    objectName: "settingsHeaderSubtitle"
                    font.family: ValoraTheme.interfaceFont
                    Layout.fillWidth: true
                    text: root.displayedPageInfo?.subtitle ?? ""
                    textFormat: Text.PlainText
                    visible: text !== ""
                    color: ValoraTheme.textMuted
                    font.pixelSize: ValoraTheme.typeClock
                    wrapMode: Text.Wrap
                    maximumLineCount: root.tight ? 3 : 2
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
            leftMargin: root.inset
            rightMargin: root.inset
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
