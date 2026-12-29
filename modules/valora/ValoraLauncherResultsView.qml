pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

Flickable {
    id: root

    property var results: []
    property string hint: ""
    property int selectedIndex: -1
    property string mode: "app"
    property bool browsing: false
    property real viewportBudget: Infinity
    readonly property int gap: ValoraTheme.spacingTiny
    readonly property int visibleRows: Math.max(1, Math.min(results.length, Math.floor((viewportBudget + gap) / (44 + gap))))
    readonly property int rowHeight: Math.max(44, Math.min(52, Math.floor((viewportBudget + gap) / visibleRows) - gap))
    readonly property int fittedHeight: results.length === 0 ? 100 : visibleRows * (rowHeight + gap) - gap

    signal selectionHovered(int index)
    signal activateRequested(int index)

    implicitHeight: resultsColumn.implicitHeight
    contentHeight: resultsColumn.height
    contentWidth: width
    clip: true
    flickableDirection: Flickable.VerticalFlick
    boundsBehavior: Flickable.StopAtBounds

    function reveal(index: int): void {
        const row = rows.itemAt(index);
        if (!row || height <= 0)
            return;
        const top = row.mapToItem(contentItem, 0, 0).y;
        const bottom = top + row.height;
        if (top < contentY || row.height > height)
            contentY = Math.max(0, Math.min(top, contentHeight - height));
        else if (bottom > contentY + height)
            contentY = Math.max(0, Math.min(bottom - height, contentHeight - height));
    }

    function revealSelected(): void {
        reveal(selectedIndex)
    }

    onHeightChanged: Qt.callLater(root.revealSelected)
    onResultsChanged: contentY = 0

    ColumnLayout {
        id: resultsColumn
        width: root.width
        spacing: root.gap

        Repeater {
            id: rows
            // Reuse the same rows while typing. Recreating the complete
            // model replayed each entrance fade on every character.
            model: root.results.length

            delegate: ResultRow {
                required property int index

                Layout.fillWidth: true
                resultData: root.results[index] ?? ({})
                rowIndex: index
                selected: index === root.selectedIndex
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 100
            visible: root.results.length === 0

            Column {
                anchors.centerIn: parent
                width: parent.width
                spacing: ValoraTheme.spacingSmall

                ValoraSurface {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 40
                    height: 40
                    surfaceRadius: ValoraTheme.radiusLarge
                    raised: false
                    showSheen: false
                    showInnerRim: false
                    idleColor: ValoraTheme.surfaceSubtle
                    idleBorderColor: ValoraTheme.borderFaint

                    ValoraIcon {
                        anchors.centerIn: parent
                        text: root.mode === "calculator" ? "calculate" : root.mode === "command" ? "terminal"
                            : root.mode === "clipboard" ? "content_paste" : "search_off"
                        iconSize: 20
                        color: ValoraTheme.textFaint
                    }
                }

                Text {
                    font.family: ValoraTheme.interfaceFont
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: qsTr("No results")
                    visible: root.mode === "app" || root.mode === "action"
                    color: ValoraTheme.text
                    font.pixelSize: ValoraTheme.typeBody
                    font.weight: Font.DemiBold
                }

                Text {
                    font.family: ValoraTheme.interfaceFont
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: root.hint || (root.mode === "calculator" ? qsTr("Enter an expression, for example 24 × 7")
                        : root.mode === "command" ? qsTr("Enter a terminal command")
                        : root.mode === "clipboard" ? qsTr("No matching clipboard entries")
                        : qsTr("Try a shorter search or another tab"))
                    color: ValoraTheme.textMuted
                    font.pixelSize: ValoraTheme.typeClock
                }
            }
        }
    }

    component ResultRow: ValoraSurface {
        id: row

        required property var resultData
        required property int rowIndex
        property bool revealed: false
        Component.onCompleted: Qt.callLater(() => row.revealed = true)
        opacity: revealed || !root.browsing || !ValoraMotion.panelMotionEnabled ? 1 : 0
        Behavior on opacity {
            enabled: root.browsing && ValoraMotion.panelMotionEnabled && row.visible
            SequentialAnimation {
                PauseAnimation { duration: Math.min(5, row.rowIndex) * 18 }
                NumberAnimation { duration: ValoraMotion.shortDuration; easing.type: Easing.OutQuad }
            }
        }
        property bool selected: false

        Layout.preferredHeight: root.rowHeight
        Layout.minimumWidth: 0
        Accessible.role: Accessible.ListItem
        Accessible.name: String(resultData?.name ?? "")
        Accessible.description: String(resultData?.comment ?? "")
        Accessible.selected: selected
        Accessible.onPressAction: root.activateRequested(rowIndex)
        activeColor: ValoraTheme.accent
        pressedColor: selected ? ValoraTheme.accent : ValoraTheme.surfacePressed
        surfaceRadius: ValoraTheme.radius
        active: selected
        hovered: resultMouse.containsMouse || activeFocus
        pressed: resultMouse.pressed
        interactive: true
        transparentIdle: !selected && !hovered
        showSheen: false
        showInnerRim: false
        hoverScale: 1
        pressedScale: 1
        activeFocusOnTab: true
        showStateRail: false
        stateRailWidth: 3
        stateRailLength: 24
        stateRailOpacity: 1

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: ValoraTheme.spacingSmall
            anchors.rightMargin: ValoraTheme.panelPadding
            spacing: ValoraTheme.spacing + 1
            transform: Translate {
                x: row.selected && ValoraMotion.panelTransformEnabled ? 3 : 0
                Behavior on x {
                    enabled: ValoraMotion.panelTransformEnabled
                    NumberAnimation { duration: ValoraMotion.micro; easing.type: Easing.OutCubic }
                }
            }

            ValoraSurface {
                Layout.preferredWidth: 36
                Layout.preferredHeight: 36
                surfaceRadius: ValoraTheme.radiusSmall
                idleColor: row.selected ? Qt.alpha(ValoraTheme.onAccent, 0.12) : ValoraTheme.surfaceContainerHigh
                idleBorderColor: "transparent"
                showSheen: false
                showInnerRim: false

                Loader {
                    anchors.centerIn: parent
                    width: 28
                    height: 28
                    sourceComponent: {
                        if (row.resultData?.iconType === "system")
                            return systemIcon;
                        if (row.resultData?.iconType === "material")
                            return materialIcon;
                        if (row.resultData?.iconType === "text")
                            return textIcon;
                        return fallbackIcon;
                    }
                }

                Component {
                    id: systemIcon
                    ValoraAdaptiveIcon {
                        anchors.centerIn: parent
                        iconSource: String(row.resultData?.iconName ?? "")
                        iconSize: 25
                        fallbackColor: row.selected ? ValoraTheme.onAccent : ValoraTheme.textMuted
                    }
                }

                Component {
                    id: materialIcon
                    ValoraIcon {
                        anchors.centerIn: parent
                        text: String(row.resultData?.iconName ?? "apps")
                        iconSize: 21
                        fill: row.selected ? 1 : 0
                        symbolWeight: row.selected ? 540 : 430
                        color: row.selected ? ValoraTheme.onAccent : ValoraTheme.textMuted
                    }
                }

                Component {
                    id: textIcon
                    Text {
                        font.family: ValoraTheme.interfaceFont
                        anchors.centerIn: parent
                        text: String(row.resultData?.iconName ?? "")
                        textFormat: Text.PlainText
                        color: row.selected ? ValoraTheme.onAccent : ValoraTheme.text
                        font.pixelSize: 15
                    }
                }

                Component {
                    id: fallbackIcon
                    ValoraIcon {
                        anchors.centerIn: parent
                        text: "apps"
                        iconSize: 17
                        color: ValoraTheme.textMuted
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: Math.max(1, ValoraTheme.spacingTiny - 2)

                Text {
                    font.family: ValoraTheme.interfaceFont
                    Layout.fillWidth: true
                    text: String(row.resultData?.name ?? "")
                    textFormat: Text.PlainText
                    color: row.selected ? ValoraTheme.onAccent : ValoraTheme.text
                    font.pixelSize: ValoraTheme.typeBody
                    font.weight: row.selected ? Font.DemiBold : Font.Medium
                    elide: Text.ElideRight
                }

                Text {
                    font.family: ValoraTheme.interfaceFont
                    Layout.fillWidth: true
                    text: String(row.resultData?.comment || row.resultData?.type || "")
                    textFormat: Text.PlainText
                    visible: text.length > 0 && root.mode !== "clipboard"
                    color: row.selected ? ValoraTheme.onAccent : ValoraTheme.textMuted
                    font.pixelSize: ValoraTheme.typeLabel
                    elide: Text.ElideRight
                }
            }

            ValoraIcon {
                visible: row.selected && row.width >= 260 && !verb.visible
                text: "keyboard_return"
                color: ValoraTheme.onAccent
                iconSize: 17
            }

            Text {
                id: verb
                font.family: ValoraTheme.interfaceFont
                text: String(row.resultData?.verb ?? "")
                visible: text.length > 0 && row.width >= 320 && (root.mode === "action" || root.mode === "command")
                Layout.maximumWidth: row.width * 0.25
                elide: Text.ElideRight
                textFormat: Text.PlainText
                color: row.selected ? ValoraTheme.onAccent : ValoraTheme.textFaint
                font.pixelSize: ValoraTheme.typeCaption
                font.weight: Font.DemiBold
                font.letterSpacing: 0.4
            }
        }

        MouseArea {
            id: resultMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPressed: row.forceActiveFocus()
            onPositionChanged: if (containsMouse && !root.moving) root.selectionHovered(row.rowIndex)
            onClicked: root.activateRequested(row.rowIndex)
        }

        onActiveFocusChanged: if (activeFocus) {
            root.selectionHovered(rowIndex)
            root.reveal(rowIndex)
        }

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                if (!event.isAutoRepeat) root.activateRequested(row.rowIndex)
                event.accepted = true;
            }
        }
    }
}
