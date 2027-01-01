pragma ComponentBehavior: Bound

import QtQuick

// Keep the full label and a comfortable hit area at every output scale.
// Only the strip scrolls, never the outer Settings page or its active editor.
Rectangle {
    id: root
    required property var labels
    required property int currentIndex
    signal chosen(int index)

    readonly property var preferredWidths: {
        const font = measure.font
        return labels.map(label => Math.max(66, Math.ceil(measure.advanceWidth(String(label))) + 24))
    }
    readonly property real preferredTotal: preferredWidths.reduce((sum, w) => sum + w, 0)
    readonly property real extraWidth: labels.length
        ? Math.max(0, flick.width - preferredTotal) / labels.length : 0
    readonly property bool overflowing: preferredTotal > flick.width + 0.5
    implicitHeight: 40
    color: ValoraTheme.surfaceDeep
    border.color: ValoraTheme.borderFaint
    border.width: 1
    radius: ValoraTheme.radius
    Accessible.role: Accessible.PageTabList

    FontMetrics {
        id: measure
        font.family: ValoraTheme.interfaceFont
        font.pixelSize: ValoraTheme.typeClock
        font.weight: Font.DemiBold
    }

    function reveal(index: int): void {
        const tab = items.itemAt(index)
        if (!tab) return
        const start = tab.x
        const end = start + tab.width
        const next = start < flick.contentX ? start
            : end > flick.contentX + flick.width ? end - flick.width : flick.contentX
        flick.contentX = Math.max(0, Math.min(Math.max(0, flick.contentWidth - flick.width), next))
    }

    function revealCurrent(): void {
        flick.cancelFlick()
        reveal(currentIndex)
    }

    function moveTo(index: int): void {
        if (!items.count) return
        const next = (index + items.count) % items.count
        const tab = items.itemAt(next)
        tab?.forceActiveFocus(Qt.TabFocusReason)
        root.reveal(next)
        root.chosen(next)
    }

    onCurrentIndexChanged: Qt.callLater(root.revealCurrent)
    onPreferredTotalChanged: Qt.callLater(root.revealCurrent)
    onWidthChanged: Qt.callLater(root.revealCurrent)

    Flickable {
        id: flick
        objectName: "settingsTabViewport"
        anchors.fill: parent
        anchors.margins: 3
        anchors.bottomMargin: root.overflowing ? 6 : 3
        contentWidth: Math.max(width, root.preferredTotal)
        contentHeight: height
        clip: true
        interactive: root.overflowing
        flickableDirection: Flickable.HorizontalFlick
        boundsBehavior: Flickable.StopAtBounds

        Item {
            id: strip
            width: flick.contentWidth
            height: flick.height

            ValoraSelectionHighlight {
                delegates: items
                currentIndex: root.currentIndex
            }

            Repeater {
                id: items
                model: root.labels
                delegate: Rectangle {
                    id: tab
                    required property string modelData
                    required property int index
                    readonly property bool selected: root.currentIndex === index
                    objectName: "settingsTab-" + index
                    x: root.preferredWidths.slice(0, index).reduce((sum, w) => sum + w, 0) + index * root.extraWidth
                    y: 0
                    height: strip.height
                    width: root.preferredWidths[index] + root.extraWidth
                    radius: ValoraTheme.radiusSmall
                    activeFocusOnTab: selected || activeFocus
                    color: pointer.hovered && !selected ? ValoraTheme.surfaceHover : "transparent"
                    border.width: activeFocus ? 2 : 0
                    border.color: ValoraTheme.accent
                    Accessible.role: Accessible.PageTab
                    Accessible.name: modelData
                    Accessible.selected: selected
                    Accessible.onPressAction: root.moveTo(index)
                    onActiveFocusChanged: if (activeFocus) root.reveal(index)
                    Keys.onSpacePressed: root.moveTo(index)
                    Keys.onReturnPressed: root.moveTo(index)
                    Keys.onEnterPressed: root.moveTo(index)
                    Keys.onLeftPressed: root.moveTo(index - 1)
                    Keys.onRightPressed: root.moveTo(index + 1)
                    Keys.onPressed: event => {
                        if (event.key !== Qt.Key_Home && event.key !== Qt.Key_End) return
                        root.moveTo(event.key === Qt.Key_Home ? 0 : items.count - 1)
                        event.accepted = true
                    }

                    Text {
                        id: label
                        objectName: "settingsTabLabel-" + tab.index
                        anchors.centerIn: parent
                        width: parent.width - 16
                        horizontalAlignment: Text.AlignHCenter
                        text: tab.modelData
                        textFormat: Text.PlainText
                        font.family: ValoraTheme.interfaceFont
                        font.pixelSize: ValoraTheme.typeClock
                        font.weight: tab.selected ? Font.DemiBold : Font.Medium
                        elide: Text.ElideRight
                        color: tab.selected ? ValoraTheme.text : ValoraTheme.textMuted
                    }
                    HoverHandler { id: pointer; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.moveTo(tab.index) }
                }
            }
        }

        // A regular mouse can reach the same offscreen tabs as touch and
        // touchpad scrolling. Do not steal the page's vertical wheel when all
        // labels already fit.
        WheelHandler {
            enabled: root.overflowing
            target: null
            onWheel: event => {
                const delta = event.pixelDelta.x || event.pixelDelta.y
                    || (event.angleDelta.x || event.angleDelta.y) * 0.5
                flick.cancelFlick()
                flick.contentX = Math.max(0, Math.min(flick.contentWidth - flick.width, flick.contentX - delta))
                event.accepted = true
            }
        }
    }

    Rectangle {
        visible: root.overflowing
        x: flick.x + flick.width * flick.visibleArea.xPosition
        y: root.height - 4
        width: Math.max(4, flick.width * flick.visibleArea.widthRatio)
        height: 2
        radius: 1
        color: ValoraTheme.accent
        opacity: 0.64
    }

    Component.onCompleted: Qt.callLater(root.revealCurrent)
}
