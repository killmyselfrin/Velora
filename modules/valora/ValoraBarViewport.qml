pragma ComponentBehavior: Bound

import QtQuick

// Keep the outer controls at their natural size. Only a genuinely crowded
// row needs paging, for example after more tray items register at runtime.
Item {
    id: root

    default property alias modules: track.data
    required property real naturalWidth
    property bool alignRight: false
    readonly property real fit: Math.min(1, Math.max(0.9, width / Math.max(1, naturalWidth)))
    readonly property bool overflow: naturalWidth * fit > width + 0.5
    readonly property int gutter: overflow ? Math.min(24, Math.floor(width / 5)) : 0
    readonly property real last: Math.max(0, view.contentWidth - view.width)
    readonly property real offset: view.contentX

    function restoreEdge(): void {
        view.cancelFlick()
        view.contentX = alignRight ? last : 0
    }

    function page(direction: int): void {
        view.cancelFlick()
        view.contentX = Math.max(0, Math.min(last, view.contentX + direction * Math.max(32, view.width - 44)))
    }

    function reveal(item): void {
        if (!root.overflow || !item)
            return
        let parentItem = item
        while (parentItem && parentItem !== track)
            parentItem = parentItem.parent
        if (parentItem !== track)
            return
        const bounds = item.mapToItem(view.contentItem, Qt.rect(0, 0, item.width, item.height))
        if (bounds.left < view.contentX)
            view.contentX = Math.max(0, bounds.left)
        else if (bounds.right > view.contentX + view.width)
            view.contentX = Math.min(root.last, bounds.right - view.width)
    }

    onLastChanged: restoreEdge()
    onAlignRightChanged: restoreEdge()
    onVisibleChanged: if (visible) restoreEdge()

    Connections {
        target: root.Window.window
        enabled: root.visible && root.overflow
        function onActiveFocusItemChanged(): void {
            root.reveal(root.Window.window?.activeFocusItem)
        }
    }

    Flickable {
        id: view
        anchors.fill: parent
        anchors.leftMargin: root.gutter
        anchors.rightMargin: root.gutter
        contentWidth: track.width * track.scale
        contentHeight: height
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.HorizontalFlick
        interactive: root.overflow
        clip: root.overflow

        Item {
            id: track
            width: root.naturalWidth
            height: view.height
            transformOrigin: Item.Left
            scale: root.fit
        }
    }

    ValoraIconButton {
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        visible: root.overflow
        enabled: root.offset > 0.5
        icon: "chevron_left"
        buttonSize: root.gutter
        transparentIdle: true
        Accessible.name: qsTr("Scroll left")
        onClicked: root.page(-1)
    }

    ValoraIconButton {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        visible: root.overflow
        enabled: root.offset < root.last - 0.5
        icon: "chevron_right"
        buttonSize: root.gutter
        transparentIdle: true
        Accessible.name: qsTr("Scroll right")
        onClicked: root.page(1)
    }
}
