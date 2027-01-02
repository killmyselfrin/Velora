pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root

    property alias query: searchInput.text
    signal dismissed()
    property int currentIndex: 0
    property real maximumResultsHeight: 340
    readonly property bool active: searchInput.activeFocus || root.query.length > 0
    readonly property bool searching: root.query.trim().length > 0
    property bool indexed: false
    onSearchingChanged: if (searching) indexed = true
    readonly property var entries: indexed ? ValoraSettingsPageRegistry.searchEntries() : []
    readonly property var filteredEntries: root.searching ? root.filtered(root.query) : []

    implicitWidth: 300
    implicitHeight: 32
    z: 100

    function filtered(value: string): var {
        return ValoraSettingsPageRegistry.rankedSearch(root.entries, value)
    }

    function selectResult(index: int): void {
        root.currentIndex = Math.max(0, Math.min(root.filteredEntries.length - 1, index))
        if (root.filteredEntries.length > 0)
            resultsList.positionViewAtIndex(root.currentIndex, ListView.Contain)
    }

    onFilteredEntriesChanged: {
        root.currentIndex = 0
        Qt.callLater(root.rewindResults)
    }

    function rewindResults(): void {
        resultsList.positionViewAtBeginning()
    }

    function focusSearch(): void {
        searchInput.forceActiveFocus()
        searchInput.selectAll()
    }

    function beginSearch(text: string): void {
        searchInput.forceActiveFocus()
        searchInput.text = text
        searchInput.cursorPosition = text.length
        // The first printable key outside the field is forwarded here.
        searchPulse.requestPulse()
    }

    function clear(): void {
        root.query = ""
        root.currentIndex = 0
    }

    function dismiss(): void {
        root.clear()
        root.dismissed()
    }

    function activate(index: int): void {
        if (root.filteredEntries.length === 0)
            return
        const safeIndex = Math.max(0, Math.min(root.filteredEntries.length - 1, index))
        const entry = root.filteredEntries[safeIndex]
        root.dismiss()
        ValoraSettingsRouter.requestSearch(entry.section, entry.key)
    }

    ValoraSurface {
        id: searchBox
        anchors.fill: parent
        surfaceRadius: ValoraTheme.radius
        raised: false
        active: searchInput.activeFocus
        hovered: searchHover.containsMouse
        showSheen: false
        showInnerRim: false
        idleColor: ValoraTheme.surfaceSubtle
        hoverColor: ValoraTheme.surfaceHover
        idleBorderColor: ValoraTheme.borderFaint
        hoverBorderColor: ValoraTheme.borderStrong
        activeBorderColor: ValoraTheme.accent

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 11
            anchors.rightMargin: 8
            spacing: 8

            ValoraIcon {
                text: "search"
                iconSize: 17
                fill: searchInput.activeFocus ? 1 : 0
                color: searchInput.activeFocus ? ValoraTheme.accent : ValoraTheme.textMuted
                Behavior on color { ColorAnimation { duration: ValoraMotion.micro } }
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                TextInput {
                    id: searchInput
                    ValoraInputPulse { id: searchPulse; field: searchInput }
                    objectName: "settingsSearchInput"
                    anchors.fill: parent
                    verticalAlignment: TextInput.AlignVCenter
                    color: ValoraTheme.text
                    selectionColor: ValoraTheme.accentSoft
                    selectedTextColor: ValoraTheme.text
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: ValoraTheme.typeBody
                    clip: true
                    activeFocusOnTab: true
                    Accessible.name: qsTr("Search settings")
                    onTextChanged: root.currentIndex = 0

                    Keys.onPressed: event => {
                        if (inputMethodComposing || event.modifiers & Qt.ControlModifier) return
                        if (event.key === Qt.Key_PageDown || event.key === Qt.Key_PageUp) {
                            const step = Math.max(1, Math.floor(resultsList.height / 50))
                            root.selectResult(root.currentIndex + (event.key === Qt.Key_PageDown ? step : -step))
                            event.accepted = true
                        } else if (event.key === Qt.Key_Down && root.filteredEntries.length > 0) {
                            root.selectResult(root.currentIndex + 1)
                            event.accepted = true
                        } else if (event.key === Qt.Key_Up && root.filteredEntries.length > 0) {
                            root.selectResult(root.currentIndex - 1)
                            event.accepted = true
                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            root.activate(root.currentIndex)
                            event.accepted = true
                        } else if (event.key === Qt.Key_Escape) {
                            root.dismiss()
                            event.accepted = true
                        }
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.query.length === 0 && !searchInput.activeFocus
                    text: qsTr("Search settings")
                    color: ValoraTheme.textMuted
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: ValoraTheme.typeBody
                }
            }

            ValoraSurface {
                visible: root.query.length === 0
                Layout.preferredWidth: 40
                Layout.preferredHeight: 20
                surfaceRadius: ValoraTheme.radiusSmall
                raised: false
                showSheen: false
                showInnerRim: false
                idleColor: ValoraTheme.surfaceDeep
                idleBorderColor: "transparent"
                Text {
                    anchors.centerIn: parent
                    text: "Ctrl F"
                    color: ValoraTheme.textFaint
                    font.pixelSize: ValoraTheme.typeLabel
                    font.weight: Font.Medium
                }
            }

            ValoraIconButton {
                visible: root.query.length > 0
                buttonSize: 26
                iconSize: 14
                icon: "close"
                onClicked: { root.clear(); searchInput.forceActiveFocus() }
            }
        }

        MouseArea {
            id: searchHover
            anchors.fill: parent
            acceptedButtons: Qt.NoButton
            hoverEnabled: true
        }
    }

    ValoraSurface {
        id: resultsPanel
        visible: root.searching
        anchors {
            top: searchBox.bottom
            topMargin: 7
            left: parent.left
            right: parent.right
        }
        height: Math.max(0, Math.min(root.maximumResultsHeight, root.filteredEntries.length > 0 ? resultsList.contentHeight + 14 : 50))
        surfaceRadius: ValoraTheme.radius
        raised: true
        showSheen: false
        showInnerRim: false
        idleColor: Qt.alpha(ValoraTheme.backgroundElevated, 1)
        border.color: ValoraTheme.border
        clip: true
        z: 101
        opacity: root.searching ? 1 : 0
        transform: Translate {
            y: (resultsPanel.opacity - 1) * (ValoraMotion.transformMotionEnabled ? 5 : 0)
        }

        Behavior on opacity {
            NumberAnimation {
                duration: ValoraMotion.micro
                easing.type: ValoraMotion.easeStandard
            }
        }

        Text {
            visible: root.filteredEntries.length === 0
            anchors.centerIn: parent
            text: qsTr("No matching setting")
            color: ValoraTheme.textMuted
            font.pixelSize: 13
        }

        ListView {
            id: resultsList
            visible: root.filteredEntries.length > 0
            anchors.fill: parent
            anchors.margins: 7
            // A stable delegate pool keeps focus and ink in place as the
            // query changes. Index the current results even when counts tie.
            model: root.filteredEntries.length
            reuseItems: true
            spacing: 3
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            currentIndex: root.currentIndex
            keyNavigationEnabled: false

            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

            highlightFollowsCurrentItem: false
            highlight: ValoraSelectionHighlight {
                readonly property Item row: resultsList.currentItem
                leadingMark: true
                destination: row ? Qt.rect(row.x, row.y, row.width, row.height) : Qt.rect(0, 0, 0, 0)
            }

            delegate: FocusScope {
                id: resultRow
                required property int index
                readonly property var entry: root.filteredEntries[index] ?? ({})
                width: resultsList.width
                height: width < 440 ? 56 : 46
                activeFocusOnTab: true
                Accessible.role: Accessible.Button
                Accessible.name: (entry.label ?? "") + ", " + (entry.detail ?? "")
                Accessible.onPressAction: root.activate(resultRow.index)
                onActiveFocusChanged: { if (activeFocus) root.selectResult(index) }

                ValoraSurface {
                    anchors.fill: parent
                    surfaceRadius: ValoraTheme.radiusSmall
                    raised: false
                    active: resultRow.activeFocus
                    activeColor: "transparent"
                    activeBorderColor: ValoraTheme.accent
                    hovered: false
                    pressed: resultMouse.pressed
                    showSheen: false
                    showInnerRim: false
                    transparentIdle: true

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 9
                        spacing: 9

                        ValoraIcon {
                            text: resultRow.entry.icon ?? "tune"
                            iconSize: 14
                            fill: resultRow.index === root.currentIndex ? 1 : 0
                            color: resultRow.index === root.currentIndex ? ValoraTheme.accent : ValoraTheme.textMuted
                        }

                        GridLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            columns: resultRow.width < 440 ? 1 : 2
                            columnSpacing: ValoraTheme.spacing
                            rowSpacing: 2
                            Text {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: resultRow.entry.label ?? ""
                                color: ValoraTheme.text
                                font.family: ValoraTheme.interfaceFont
                                font.pixelSize: ValoraTheme.typeBody
                                font.weight: resultRow.index === root.currentIndex ? Font.DemiBold : Font.Medium
                                elide: Text.ElideRight
                            }
                            Text {
                                Layout.maximumWidth: resultRow.width * (parent.columns === 1 ? 0.7 : 0.36)
                                text: resultRow.entry.detail ?? ""
                                color: ValoraTheme.textMuted
                                font.family: ValoraTheme.interfaceFont
                                font.pixelSize: ValoraTheme.typeLabel
                                elide: Text.ElideRight
                            }
                        }

                        ValoraIcon {
                            text: "arrow_forward"
                            iconSize: 14
                            color: resultRow.index === root.currentIndex ? ValoraTheme.accent : ValoraTheme.textFaint
                            opacity: resultRow.index === root.currentIndex || resultMouse.containsMouse ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: ValoraMotion.micro } }
                        }
                    }
                }

                MouseArea {
                    id: resultMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    // Reflow and scrolling move rows under a stationary mouse.
                    // Only a press should take the selection from the keyboard.
                    onPressed: resultRow.forceActiveFocus()
                    onClicked: root.activate(resultRow.index)
                }

                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                        root.activate(resultRow.index)
                        event.accepted = true
                    }
                }
            }
        }
    }
}
