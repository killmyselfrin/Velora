pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import qs.modules.valora.config

Item {
    id: root

    readonly property var widgets: ValoraDesktopWidgetRegistry.definitions()
    readonly property var layouts: ValoraDesktopWidgetRegistry.layouts

    property string highlightedControl: ""

    function reveal(item): void {
        if (!item)
            return
        const top = item.mapToItem(studioColumn, 0, 0).y + studioColumn.y
        if (top < list.contentY || top + item.height > list.contentY + list.height)
            list.contentY = Math.max(0, Math.min(top - ValoraTheme.spacing, list.contentHeight - list.height))
    }

    function goTo(control: string): void {
        highlightedControl = control
        Qt.callLater(() => {
            if (root.highlightedControl !== control)
                return
            const index = root.widgets.findIndex(widget => widget.key === control)
            const item = index >= 0 ? choices.itemAt(index)
                : control === "desktopWidgetComposition" ? positions
                : control === "desktopWidgetsLayout" ? layoutsSection
                : control === "desktopWidgetsScale" || control === "desktopWidgetsOpacity" ? sliders
                : master
            root.reveal(item)
            pulse.restart()
        })
    }

    Timer {
        id: pulse
        interval: 1300
        onTriggered: root.highlightedControl = ""
    }

    Flickable {
        id: list
        anchors.fill: parent
        contentWidth: width
        contentHeight: studioColumn.implicitHeight + 40
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickDeceleration: 2600

        ScrollBar.vertical: ScrollBar {
            policy: ScrollBar.AsNeeded
            width: 4
            contentItem: Rectangle {
                implicitWidth: 4
                radius: 2
                color: ValoraTheme.accent
                opacity: 0.42
            }
        }

        Column {
            id: studioColumn

            y: 16
            width: Math.min(parent.width - 40, 900)
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 12

            GridLayout {
                id: master
                width: parent.width
                columns: width < 540 ? 1 : 2
                columnSpacing: 10
                rowSpacing: 8

                ToggleRow {
                    settingKey: "desktopWidgetsEnabled"
                    icon: "widgets"
                    title: qsTr("Desktop widget layer")
                    detail: qsTr("Show all enabled widgets above the wallpaper")
                }
                ToggleRow {
                    settingKey: "desktopWidgetsCompact"
                    icon: "compress"
                    title: qsTr("Compact")
                    detail: qsTr("Smaller spacing")
                }
            }

            GridLayout {
                width: parent.width
                columns: master.columns
                columnSpacing: 10
                rowSpacing: 6

                Repeater {
                    id: choices
                    model: root.widgets

                    delegate: ToggleRow {
                        required property var modelData
                        settingKey: modelData.key
                        icon: modelData.icon
                        title: modelData.title
                        detail: modelData.detail
                        showVela: modelData.id === "vela"
                    }
                }
            }

            GridLayout {
                id: sliders
                columns: width < 540 ? 1 : 2
                width: parent.width
                columnSpacing: 10

                StudioSlider {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    highlighted: root.highlightedControl === "desktopWidgetsScale"
                    title: qsTr("Widget scale")
                    detail: qsTr("Resize the complete desktop composition")
                    value: ValoraConfig.desktopWidgetsScale
                    minimum: 0.75
                    maximum: 1.25
                    step: 0.05
                    onUserChanged: value => ValoraConfig.desktopWidgetsScale = value
                }

                StudioSlider {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    highlighted: root.highlightedControl === "desktopWidgetsOpacity"
                    title: qsTr("Surface opacity")
                    detail: qsTr("Blend widgets softly into the wallpaper")
                    value: ValoraConfig.desktopWidgetsOpacity
                    minimum: 0.45
                    maximum: 1.0
                    step: 0.05
                    onUserChanged: value => ValoraConfig.desktopWidgetsOpacity = value
                }
            }

            Column {
                id: layoutsSection
                width: parent.width
                spacing: 9

                Text {
                    text: qsTr("COMPOSITION")
                    color: ValoraTheme.textMuted
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    font.letterSpacing: 1.2
                }

                GridLayout {
                    width: parent.width
                    columns: width >= 820 ? 4 : width >= 400 ? 2 : 1
                    columnSpacing: 8
                    rowSpacing: 8

                    Repeater {
                        model: root.layouts

                        delegate: ValoraSurface {
                            id: layoutOption

                            required property var modelData

                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            Layout.preferredHeight: 72
                            activeFocusOnTab: true
                            Accessible.role: Accessible.RadioButton
                            Accessible.name: modelData.title
                            Accessible.description: modelData.detail
                            Accessible.checked: active
                            Accessible.onPressAction: choose()
                            function choose(): void { ValoraConfig.desktopWidgetsLayout = modelData.key }
                            Keys.onSpacePressed: choose()
                            Keys.onReturnPressed: choose()
                            Keys.onEnterPressed: choose()
                            onActiveFocusChanged: if (activeFocus) root.reveal(layoutOption)
                            surfaceRadius: 11
                            active: ValoraConfig.desktopWidgetsLayout === modelData.key
                            interactive: true
                            hovered: layoutMouse.containsMouse || activeFocus
                            pressed: layoutMouse.pressed
                            showSheen: false
                            hoverScale: 1
                            pressedScale: 1
                            border.color: layoutOption.active
                                ? ValoraTheme.accentBorder
                                : layoutOption.hovered ? ValoraTheme.borderStrong : ValoraTheme.borderFaint

                            Rectangle {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                width: 3
                                height: layoutOption.active ? 26 : layoutOption.hovered ? 15 : 8
                                radius: 2
                                color: ValoraTheme.accent
                                opacity: layoutOption.active ? 1 : layoutOption.hovered ? 0.42 : 0
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 13
                                anchors.rightMargin: 12
                                spacing: 10

                                ValoraIcon {
                                    text: layoutOption.modelData.icon
                                    iconSize: 17
                                    fill: layoutOption.active ? 1 : 0
                                    color: layoutOption.active ? ValoraTheme.accent : ValoraTheme.textMuted
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1

                                    Text {
                                        Layout.fillWidth: true
                                        text: layoutOption.modelData.title
                                        color: ValoraTheme.text
                                        font.pixelSize: 12
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: layoutOption.modelData.detail
                                        color: ValoraTheme.textMuted
                                        font.pixelSize: 10
                                        wrapMode: Text.WordWrap
                                        maximumLineCount: 2
                                        elide: Text.ElideRight
                                    }
                                }
                            }

                            MouseArea {
                                id: layoutMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: layoutOption.choose()
                            }
                        }
                    }
                }
            }

            Loader {
                id: positions
                width: parent.width
                sourceComponent: ValoraConfig.desktopWidgetsLayout === "free" ? freeEditor : railEditor
                Component { id: railEditor; ValoraDesktopWidgetLayoutStudio {} }
                Component { id: freeEditor; ValoraFreeWidgetStudio {} }
            }

            ValoraDesktopWidgetStyleStudio {
                width: parent.width
                height: implicitHeight
            }
        }
    }

    component ToggleRow: ValoraSurface {
        id: toggleRow
        required property string settingKey
        required property string icon
        required property string title
        required property string detail
        property bool showVela: false
        readonly property bool checked: Boolean(ValoraConfig[settingKey])
        readonly property bool highlighted: root.highlightedControl === settingKey

        function toggle(): void {
            ValoraConfig[settingKey] = !checked
        }

        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.preferredHeight: 68
        surfaceRadius: ValoraTheme.radius
        active: highlighted
        showSheen: false
        showStateRail: false
        interactive: true
        hovered: toggleMouse.containsMouse || activeFocus
        pressed: toggleMouse.pressed
        hoverScale: 1
        pressedScale: 1
        border.color: activeFocus || highlighted ? ValoraTheme.accent : ValoraTheme.borderFaint
        activeFocusOnTab: true
        Accessible.role: Accessible.CheckBox
        Accessible.name: title
        Accessible.description: detail
        Accessible.checked: checked
        Accessible.onPressAction: toggle()
        Keys.onSpacePressed: toggle()
        Keys.onReturnPressed: toggle()
        Keys.onEnterPressed: toggle()
        onActiveFocusChanged: if (activeFocus) root.reveal(toggleRow)
        onHoveredChanged: if (showVela && hovered && ValoraMotion.transformMotionEnabled) flutterTimer.restart()

        Timer { id: flutterTimer; interval: 1200 }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            spacing: 10
            ValoraIcon {
                visible: !toggleRow.showVela
                Layout.preferredWidth: 26
                text: toggleRow.icon
                iconSize: 20
                fill: toggleRow.checked ? 1 : 0
                color: toggleRow.checked ? ValoraTheme.accent : ValoraTheme.textMuted
            }
            Loader {
                visible: active
                active: toggleRow.showVela
                Layout.preferredWidth: 26
                Layout.preferredHeight: 24
                sourceComponent: ValoraDesktopVelaWidget {
                    enabled: false
                    flutter: flutterTimer.running || toggleRow.highlighted
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Text {
                    Layout.fillWidth: true
                    text: toggleRow.title
                    color: ValoraTheme.text
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Text {
                    Layout.fillWidth: true
                    text: toggleRow.detail
                    color: ValoraTheme.textMuted
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: 11
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }
            }
            ValoraSwitch {
                checked: toggleRow.checked
                enabled: false
                opacity: 1
            }
        }
        MouseArea {
            id: toggleMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: toggleRow.toggle()
        }
    }

    component StudioSlider: ValoraSurface {
        id: sliderCard
        property bool highlighted: false

        required property string title
        required property string detail
        required property real value
        required property real minimum
        required property real maximum
        required property real step

        signal userChanged(real value)

        Layout.preferredHeight: 88
        active: highlighted
        surfaceRadius: 12
        raised: false
        showSheen: false
        border.color: studioSlider.hovered || studioSlider.activeFocus ? ValoraTheme.borderStrong : ValoraTheme.borderFaint

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 11
            spacing: 6

            RowLayout {
                Layout.fillWidth: true

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: sliderCard.title
                        color: ValoraTheme.text
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }

                    Text {
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        text: sliderCard.detail
                        color: ValoraTheme.textMuted
                        font.pixelSize: 10
                    }
                }

                ValoraSurface {
                    implicitWidth: valueLabel.implicitWidth + 16
                    implicitHeight: 24
                    surfaceRadius: 8
                    raised: false
                    showSheen: false
                    border.color: ValoraTheme.borderFaint

                    Text {
                        id: valueLabel
                        anchors.centerIn: parent
                        text: Math.round(sliderCard.value * 100) + "%"
                        color: ValoraTheme.accent
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }
                }
            }

            ValoraSlider {
                id: studioSlider
                Layout.fillWidth: true
                Layout.preferredHeight: 20
                from: sliderCard.minimum
                to: sliderCard.maximum
                value: sliderCard.value
                stepSize: sliderCard.step
                onMoved: nextValue => sliderCard.userChanged(Number(nextValue.toFixed(2)))
            }
        }
    }
}
