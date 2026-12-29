pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.modules.valora.config

ValoraSurface {
    id: root

    required property string entryPath
    required property int itemIndex

    readonly property string fileUrl: ValoraPaths.fileUrl(root.entryPath)
    readonly property bool imageLike: /\.(png|jpe?g|webp|bmp|gif)$/i.test(root.entryPath)
    readonly property string fileName: root.entryPath.split("/").pop() || root.entryPath

    signal openRequested(string path)
    signal revealRequested(string path)
    signal removeRequested(int index)
    signal copyRequested(string path)

    width: 141
    height: 144
    surfaceRadius: ValoraTheme.radiusLarge
    raised: false
    active: root.Drag.active
    interactive: true
    hovered: pointer.hovered || actionRow.hovered
    pressed: openTap.pressed
    showSheen: false
    hoverScale: 1
    pressedScale: 1
    idleColor: ValoraTheme.surfaceDeep
    hoverColor: ValoraTheme.surfaceRaised
    pressedColor: ValoraTheme.surfacePressed
    activeColor: ValoraTheme.surfaceRaised
    idleBorderColor: ValoraTheme.borderFaint
    hoverBorderColor: ValoraTheme.borderStrong
    pressedBorderColor: ValoraTheme.borderStrong
    activeBorderColor: ValoraTheme.accentBorder
    showStateRail: true
    stateRailColor: ValoraTheme.accent
    stateRailOpacity: root.Drag.active ? 1 : root.hovered ? 0.42 : 0.16
    stateRailWidth: 2
    stateRailLength: Math.max(34, height - 2 * ValoraTheme.spacing)

    Drag.active: fileDrag.active
    Drag.dragType: Drag.Automatic
    Drag.mimeData: ({ "text/uri-list": root.fileUrl })
    Drag.supportedActions: Qt.CopyAction
    Drag.proposedAction: Qt.CopyAction

    component FileAction: ValoraIconButton {
        required property string label
        Layout.fillWidth: true
        buttonSize: 28
        iconSize: 15
        transparentIdle: true
        showSheen: false
        Accessible.role: Accessible.Button
        Accessible.name: label
        Accessible.onPressAction: clicked()
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: ValoraTheme.spacingSmall + 2
        spacing: ValoraTheme.spacingSmall - 1

        ValoraSurface {
            id: preview

            Layout.fillWidth: true
            Layout.preferredHeight: 76
            surfaceRadius: ValoraTheme.radiusSmall
            active: fileDrag.active
            raised: false
            showSheen: false
            showInnerRim: false
            idleColor: ValoraTheme.surfaceSubtle
            activeColor: ValoraTheme.surfaceSubtle
            idleBorderColor: ValoraTheme.borderFaint
            activeBorderColor: ValoraTheme.accentBorder
            clip: true

            Image {
                id: previewImage

                anchors.fill: parent
                source: root.imageLike ? root.fileUrl : ""
                sourceSize: Qt.size(300, 180)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                visible: root.imageLike && status === Image.Ready
            }

            ValoraIcon {
                anchors.centerIn: parent
                visible: !previewImage.visible
                text: root.entryPath.endsWith("/") ? "folder" : "draft"
                iconSize: 24
                fill: pointer.hovered ? 1 : 0
                symbolWeight: pointer.hovered ? 520 : 430
                color: pointer.hovered ? ValoraTheme.accent : ValoraTheme.textMuted

                Behavior on color {
                    ColorAnimation { duration: ValoraMotion.micro }
                }
            }

            // The ListView owns delegate geometry. A file drag must never
            // write the position of a delegate, even after cancellation.
            DragHandler { id: fileDrag; target: null }
            HoverHandler {
                id: pointer
                cursorShape: fileDrag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            }
            TapHandler {
                id: openTap
                onDoubleTapped: root.openRequested(root.entryPath)
            }
        }

        Text {
            Layout.fillWidth: true
            text: root.fileName
            color: ValoraTheme.text
            textFormat: Text.PlainText
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: ValoraTheme.typeClock
            font.weight: Font.Medium
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideMiddle
        }

        RowLayout {
            id: actionRow
            property bool hovered: openButton.hovered || revealButton.hovered || copyButton.hovered || removeButton.hovered

            Layout.fillWidth: true
            Layout.preferredHeight: 28
            spacing: 0

            FileAction {
                id: openButton
                label: qsTr("Open")
                icon: "open_in_new"
                onClicked: root.openRequested(root.entryPath)
            }

            FileAction {
                id: revealButton
                label: qsTr("Parent folder")
                icon: "folder_open"
                onClicked: root.revealRequested(root.entryPath)
            }

            FileAction {
                id: copyButton
                label: qsTr("Copy")
                icon: "content_copy"
                onClicked: root.copyRequested(root.entryPath)
            }

            FileAction {
                id: removeButton
                label: qsTr("Remove from shelf")
                icon: "close"
                onClicked: root.removeRequested(root.itemIndex)
            }
        }
    }
}
