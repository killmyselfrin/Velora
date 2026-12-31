pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.modules.valora.config
import qs.modules.valora.services

Item {
    id: root

    property var screen
    property string pickerMode: ""
    property int tileColumns: 2
    property bool drawer: false
    property bool condensed: false
    readonly property bool compactRows: drawer || condensed
    property bool showTileLabels: true
    property Component sceneControls
    readonly property bool pickerOpen: root.pickerMode.length > 0
    readonly property var brightnessMonitor: ValoraDisplay.getMonitorForScreen(screen)
    readonly property real brightnessValue: ValoraDisplay.compositeValue(screen)
    readonly property var tileLayout: ValoraQuickControlRegistry.sanitizeLayout(
        ValoraConfig.quickControlTiles
    )

    implicitHeight: content.implicitHeight

    function togglePicker(mode: string): void {
        if (mode === "wifi" || mode === "bluetooth") {
            root.pickerMode = ""
            ValoraState.showRadioPicker(mode, root.screen?.name ?? "", ValoraConfig.barHeight)
            return
        }
        root.pickerMode = root.pickerMode === mode ? "" : mode
    }

    Component.onCompleted: ValoraPerformance.refreshGameMode()

    ColumnLayout {
        id: content
        anchors {
            left: parent.left
            right: parent.right
        }
        spacing: ValoraTheme.spacingSmall

        Loader {
            active: !root.pickerOpen && !root.drawer
            visible: active
            sourceComponent: root.sceneControls
            Layout.fillWidth: true
            Layout.preferredHeight: visible ? implicitHeight : 0
        }

        ValoraSurface {
            visible: !root.pickerOpen && (ValoraConfig.quickSliderBrightness || ValoraConfig.quickSliderVolume || ValoraConfig.quickSliderMic)
            Layout.fillWidth: true
            Layout.preferredHeight: visible ? sliderStack.implicitHeight + 2 * ValoraTheme.spacingSmall : 0
            surfaceRadius: ValoraTheme.radiusLarge
            raised: false
            showSheen: false
            showInnerRim: false
            idleColor: ValoraTheme.surfaceContainerLow
            idleBorderColor: ValoraTheme.borderFaint
            clip: true
            showStateRail: false

            ColumnLayout {
                id: sliderStack
                anchors {
                    left: parent.left
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                    leftMargin: ValoraTheme.spacingSmall
                    rightMargin: ValoraTheme.spacingSmall
                }
                spacing: Math.max(1, ValoraTheme.spacingTiny - 1)

                ControlSlider {
                    Layout.fillWidth: true
                    visible: ValoraConfig.quickSliderBrightness
                    available: !!root.brightnessMonitor?.ready
                    unavailableText: qsTr("Brightness unavailable")
                    icon: ValoraDisplay.gamma === 100 ? "brightness_medium" : "wb_twilight"
                    title: ValoraDisplay.gamma === 100 ? qsTr("Brightness") : qsTr("Gamma")
                    displayText: !available ? "—" : ValoraDisplay.gamma === 100
                        ? Math.round((root.brightnessMonitor?.brightness ?? 0.5) * 100) + "%"
                        : Math.round(ValoraDisplay.gamma) + "%"
                    contextText: root.brightnessMonitor?.name ?? ""
                    liveValue: root.brightnessValue
                    onValueChangedByUser: value => ValoraDisplay.setComposite(root.screen, value)
                }

                ControlSlider {
                    Layout.fillWidth: true
                    visible: ValoraConfig.quickSliderVolume
                    available: ValoraAudio.ready
                    unavailableText: qsTr("No output device")
                    muted: ValoraAudio.muted
                    icon: ValoraAudio.volumeIcon
                    iconEnabled: available
                    title: qsTr("Volume")
                    displayText: ValoraAudio.volumePercent
                    contextText: ValoraAudio.sinkName
                    liveValue: ValoraAudio.volume
                    pickerEnabled: available || ValoraAudio.outputDevices.length > 0
                    pickerActive: root.pickerMode === "output"
                    onValueChangedByUser: value => ValoraAudio.setVolume(value)
                    onIconTriggered: ValoraAudio.toggleMute()
                    onPickerTriggered: root.togglePicker("output")
                }

                ControlSlider {
                    Layout.fillWidth: true
                    visible: ValoraConfig.quickSliderMic
                    available: ValoraAudio.microphoneReady
                    unavailableText: qsTr("No input device")
                    muted: ValoraAudio.microphoneMuted
                    icon: !available || ValoraAudio.microphoneMuted ? "mic_off" : "mic"
                    iconEnabled: available
                    title: qsTr("Microphone")
                    displayText: Math.round(ValoraAudio.microphoneVolume * 100) + "%"
                    contextText: ValoraAudio.sourceName
                    liveValue: ValoraAudio.microphoneVolume
                    pickerEnabled: available || ValoraAudio.inputDevices.length > 0
                    pickerActive: root.pickerMode === "input"
                    onValueChangedByUser: value => ValoraAudio.setMicrophoneVolume(value)
                    onIconTriggered: ValoraAudio.toggleMicrophoneMute()
                    onPickerTriggered: root.togglePicker("input")
                }
            }
        }

        GridLayout {
            id: toggleGrid
            visible: !root.pickerOpen
            Layout.fillWidth: true
            readonly property bool detailedDrawer: root.compactRows && root.showTileLabels && root.width >= 368
            // Only group a leading pair. A custom order must retain both its
            // reading order and its keyboard order, even with a radio removed.
            readonly property int utilities: root.tileLayout.length - 2
            readonly property bool splitRows: detailedDrawer && ValoraQuickControlRegistry.groupedRadios(root.tileLayout)
            columns: splitRows ? 2 * utilities
                : detailedDrawer ? 2
                : root.compactRows ? Math.max(1, Math.min(root.tileLayout.length, Math.floor((root.width + columnSpacing) / (58 + columnSpacing))))
                : Math.min(Math.max(1, root.tileColumns), Math.max(1, Math.floor((root.width + columnSpacing) / (176 + columnSpacing))))
            uniformCellWidths: true
            columnSpacing: ValoraTheme.spacingSmall
            rowSpacing: ValoraTheme.spacingSmall

            // Disabled MouseAreas cannot explain a missing adapter. Observe
            // pointer position on the grid without making the tile clickable.
            HoverHandler {
                id: gridHover
                readonly property Item underPointer: hovered
                    ? toggleGrid.childAt(point.position.x, point.position.y) : null
            }

            Repeater {
                model: root.tileLayout

                delegate: ValoraQuickControlTile {
                    id: tile
                    required property var modelData

                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.minimumWidth: 0
                    Layout.columnSpan: toggleGrid.splitRows ? (showMenu ? toggleGrid.utilities : 2) : 1
                    iconOnly: root.compactRows && (!toggleGrid.detailedDrawer || (toggleGrid.splitRows && !showMenu))
                    tileId: String(modelData)
                    unavailableHover: !enabled && gridHover.underPointer === tile
                    onPickerRequested: mode => root.togglePicker(mode)
                }
            }
        }

        Loader {
            active: root.pickerOpen
            visible: active
            Layout.fillWidth: true
            Layout.preferredHeight: implicitHeight
            sourceComponent: ValoraDevicePicker {
                mode: root.pickerMode
                onModeRequested: mode => root.togglePicker(mode)
                onCloseRequested: root.pickerMode = ""
            }
        }
    }

    component ControlSlider: ValoraSurface {
        id: control

        required property string icon
        required property string title
        required property bool available
        required property string unavailableText
        property string displayText: ""
        property string contextText: ""
        property real liveValue: 0
        property bool iconEnabled: false
        property bool muted: false
        property bool pickerEnabled: false
        property bool pickerActive: false
        signal valueChangedByUser(real value)
        signal iconTriggered()
        signal pickerTriggered()

        readonly property real clampedLiveValue: Math.max(0, Math.min(1, Number(liveValue) || 0))
        readonly property bool rowHovered: valueSlider.hovered
            || (control.iconEnabled && (iconButton.hovered || iconButton.activeFocus))
            || (control.pickerEnabled && pickerButton.hovered)

        ValoraHint {
            visible: control.visible && root.compactRows && (control.rowHovered || valueSlider.activeFocus)
            delay: valueSlider.activeFocus ? 0 : 450
            text: control.title + (!control.available ? " · " + control.unavailableText
                : control.width < 260 ? " · " + control.displayText : "")
                + (control.contextText ? " · " + control.contextText : "")
        }
        implicitHeight: root.compactRows ? 32 : 42
        surfaceRadius: ValoraTheme.radius
        transparentIdle: true
        showSheen: false
        showInnerRim: false
        hovered: control.rowHovered && !control.pickerActive
        active: control.pickerActive
        hoverColor: ValoraTheme.surfaceHover
        activeColor: ValoraTheme.accentSoft
        hoverBorderColor: "transparent"
        activeBorderColor: "transparent"
        showStateRail: false
        stateRailWidth: 2
        stateRailLength: 22
        stateRailOpacity: 0.82

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: ValoraTheme.spacingSmall
            anchors.rightMargin: ValoraTheme.spacingSmall
            spacing: ValoraTheme.spacingSmall + 1

            Item {
                Layout.preferredWidth: 30
                Layout.preferredHeight: 30
                Layout.alignment: Qt.AlignVCenter

                ValoraIcon {
                    visible: !control.iconEnabled
                    anchors.centerIn: parent
                    text: control.icon
                    iconSize: 18
                    color: ValoraTheme.textMuted
                }

                ValoraIconButton {
                    id: iconButton
                    visible: control.iconEnabled
                    anchors.centerIn: parent
                    buttonSize: 30
                    iconSize: 18
                    icon: control.icon
                    Accessible.role: Accessible.Button
                    Accessible.name: control.title + " · " + (control.muted ? qsTr("Unmute") : qsTr("Mute"))
                    Accessible.onPressAction: clicked()
                    emphasized: control.rowHovered && !control.pickerActive
                    transparentIdle: true
                    showSheen: false
                    hoverScale: 1
                    pressedScale: 1
                    onClicked: control.iconTriggered()
                }
            }

            ColumnLayout {
                visible: !root.compactRows && control.available
                Layout.preferredWidth: control.width < 340 ? 100 : 128
                Layout.alignment: Qt.AlignVCenter
                spacing: 0

                RowLayout {
                    Layout.fillWidth: true
                    spacing: ValoraTheme.spacingSmall

                    Text {
                        Layout.fillWidth: true
                        text: control.title
                        color: control.pickerActive ? ValoraTheme.accent : ValoraTheme.textMuted
                        font.pixelSize: ValoraTheme.typeMicro
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }

                    Text {
                        text: control.displayText
                        color: control.rowHovered || control.pickerActive ? ValoraTheme.text : ValoraTheme.textFaint
                        font.pixelSize: ValoraTheme.typeCaption
                        font.weight: Font.DemiBold
                    }
                }

                Text {
                    Layout.fillWidth: true
                    visible: control.contextText.length > 0
                    text: control.contextText
                    color: ValoraTheme.textFaint
                    font.pixelSize: ValoraTheme.typeCaption
                    elide: Text.ElideRight
                }
            }

            Text {
                visible: !control.available
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: control.unavailableText
                Accessible.name: control.title + " · " + text
                color: ValoraTheme.textMuted
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeClock
                elide: Text.ElideRight
            }

            ValoraSlider {
                id: valueSlider
                visible: control.available
                enabled: control.available
                Layout.fillWidth: true
                Layout.minimumWidth: Math.min(118, Math.max(48, control.width - 236))
                Layout.preferredHeight: 24
                Accessible.name: control.title
                Accessible.description: (control.muted ? qsTr("Muted") + " · " : "") + control.displayText
                fillColor: control.muted ? ValoraTheme.textMuted : ValoraTheme.accent
                from: 0
                to: 1
                stepSize: 0.01
                trackHeight: root.compactRows ? 16 : 7
                handleSize: root.compactRows ? 16 : 14
                value: control.clampedLiveValue
                showHandle: root.compactRows || control.rowHovered || activeFocus || control.pickerActive
                onMoved: value => control.valueChangedByUser(value)
            }

            Text {
                visible: root.compactRows && control.width >= 260 && control.available
                Layout.preferredWidth: 42
                horizontalAlignment: Text.AlignRight
                color: control.rowHovered || valueSlider.activeFocus ? ValoraTheme.text : ValoraTheme.textMuted
                font.family: ValoraTheme.interfaceFont
                font.weight: Font.DemiBold
                font.pixelSize: ValoraTheme.typeClock
                text: control.displayText
                elide: Text.ElideRight
            }

            Item {
                visible: root.compactRows && !control.pickerEnabled && (ValoraConfig.quickSliderVolume || ValoraConfig.quickSliderMic)
                Layout.preferredWidth: 28
            }

            ValoraIconButton {
                id: pickerButton
                visible: control.pickerEnabled
                Layout.preferredWidth: control.pickerEnabled ? 28 : 0
                Layout.preferredHeight: 28
                buttonSize: 28
                iconSize: 16
                icon: "expand_more"
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Devices") + " · " + control.title + (control.contextText ? " · " + control.contextText : "")
                Accessible.onPressAction: clicked()
                emphasized: control.pickerActive
                transparentIdle: true
                showSheen: false
                rotation: pickerButton.transformMotionAllowed && control.pickerActive ? 180 : 0
                onClicked: control.pickerTriggered()

                Behavior on rotation {
                    enabled: pickerButton.transformMotionAllowed
                    NumberAnimation { duration: ValoraMotion.micro; easing.type: ValoraMotion.easeStandard }
                }
            }
        }
    }
}
