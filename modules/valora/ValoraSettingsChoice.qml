pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts

Controls.ComboBox {
    id: choiceCombo
    readonly property var selection: currentIndex < 0 ? null : model?.[currentIndex]
    implicitWidth: 152
    implicitHeight: 36
    wheelEnabled: false
    textRole: "label"
    hoverEnabled: true
    leftPadding: 12
    rightPadding: 34
    topPadding: 0
    bottomPadding: 0

    background: Rectangle {
        radius: ValoraTheme.radiusSmall
        color: choiceCombo.popup.visible || choiceCombo.activeFocus
            ? ValoraTheme.surfaceHover
            : ValoraTheme.surfaceDeep
        border.width: 1
        border.color: choiceCombo.popup.visible || choiceCombo.activeFocus
            ? ValoraTheme.accentBorder
            : choiceCombo.hovered ? ValoraTheme.borderStrong : ValoraTheme.borderFaint

        Behavior on color { ColorAnimation { duration: ValoraMotion.micro } }
        Behavior on border.color { ColorAnimation { duration: ValoraMotion.micro } }
    }

    contentItem: RowLayout {
        spacing: ValoraTheme.spacingSmall

        Rectangle {
            visible: String(choiceCombo.selection?.color ?? "").length > 0
            Layout.preferredWidth: 14
            Layout.preferredHeight: 14
            radius: 7
            color: choiceCombo.selection?.color ?? "transparent"
            border.width: 1
            border.color: ValoraTheme.borderStrong
        }

        ValoraIcon {
            visible: String(choiceCombo.selection?.icon ?? "").length > 0
            text: choiceCombo.selection?.icon ?? "tune"
            iconSize: 14
            color: ValoraTheme.accent
        }

        Text {
            font.family: ValoraTheme.interfaceFont
            Layout.fillWidth: true
            text: choiceCombo.displayText
            textFormat: Text.PlainText
            color: ValoraTheme.text
            font.pixelSize: 13
            font.weight: Font.Medium
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
    }

    indicator: ValoraIcon {
        x: choiceCombo.width - width - 11
        y: (choiceCombo.height - height) / 2
        text: choiceCombo.popup.visible ? "expand_less" : "expand_more"
        iconSize: 14
        color: choiceCombo.popup.visible ? ValoraTheme.accent : ValoraTheme.textMuted
    }

    delegate: Controls.ItemDelegate {
        id: optionDelegate
        required property var modelData
        required property int index

        width: choiceCombo.width - 8
        height: 38
        leftPadding: 10
        rightPadding: 10
        highlighted: choiceCombo.highlightedIndex === index

        background: Rectangle {
            radius: ValoraTheme.radiusSmall
            color: optionDelegate.highlighted
                ? ValoraTheme.surfaceHover
                : optionDelegate.index === choiceCombo.currentIndex
                    ? ValoraTheme.accentSoft
                    : "transparent"
        }

        contentItem: RowLayout {
            spacing: ValoraTheme.spacingSmall

            Rectangle {
                visible: String(optionDelegate.modelData?.color ?? "").length > 0
                Layout.preferredWidth: 14
                Layout.preferredHeight: 14
                radius: 7
                color: optionDelegate.modelData?.color ?? "transparent"
                border.width: 1
                border.color: ValoraTheme.borderStrong
            }

            ValoraIcon {
                visible: String(optionDelegate.modelData?.icon ?? "").length > 0
                text: optionDelegate.modelData?.icon ?? "tune"
                iconSize: 14
                color: optionDelegate.index === choiceCombo.currentIndex
                    ? ValoraTheme.accent : ValoraTheme.textMuted
            }

            Text {
                font.family: ValoraTheme.interfaceFont
                Layout.fillWidth: true
                text: String(optionDelegate.modelData?.label ?? "")
                textFormat: Text.PlainText
                color: ValoraTheme.text
                font.pixelSize: 12
                font.weight: optionDelegate.index === choiceCombo.currentIndex
                    ? Font.DemiBold : Font.Normal
                elide: Text.ElideRight
            }

            ValoraIcon {
                visible: optionDelegate.index === choiceCombo.currentIndex
                text: "check"
                iconSize: 13
                fill: 1
                color: ValoraTheme.accent
            }
        }
    }

    popup: Controls.Popup {
        y: choiceCombo.height + 4
        closePolicy: Controls.Popup.CloseOnEscape | Controls.Popup.CloseOnPressOutsideParent
        width: choiceCombo.width
        margins: 6
        padding: 4
        implicitHeight: Math.min(contentItem.implicitHeight + 8, 260)

        background: Rectangle {
            radius: ValoraTheme.radius
            color: Qt.alpha(ValoraTheme.surfaceRaised, 1)
            border.width: 1
            border.color: ValoraTheme.accentBorder
        }

        contentItem: ListView {
            clip: true
            implicitHeight: contentHeight
            model: choiceCombo.popup.visible ? choiceCombo.delegateModel : null
            currentIndex: choiceCombo.highlightedIndex
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            Controls.ScrollIndicator.vertical: Controls.ScrollIndicator {}
        }
    }
}
