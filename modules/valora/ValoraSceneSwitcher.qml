pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.modules.valora.services

Item {
    id: root

    property string activationSource: "control-center"
    property bool showAutoSwitch: true
    signal chosen(string sceneId)

    function choose(sceneId: string): void {
        ValoraScenes.activate(sceneId, root.activationSource)
        root.chosen(sceneId)
    }

    implicitHeight: 54

    ValoraSurface {
        anchors.fill: parent
        surfaceRadius: ValoraTheme.radiusHero
        raised: false
        showSheen: false
        active: ValoraScenes.autoSceneActive
        activeColor: ValoraTheme.surface
        idleBorderColor: ValoraTheme.borderFaint
        activeBorderColor: ValoraTheme.accentBorder
        showStateRail: ValoraScenes.autoSceneActive
        stateRailWidth: 3
        stateRailLength: 24
        stateRailOpacity: 0.72

        ValoraSelectionHighlight {
            delegates: choices
            currentIndex: ValoraScenes.catalog.findIndex(scene => scene.id === ValoraScenes.activeSceneId)
            radius: ValoraTheme.radius
        }

        RowLayout {
            anchors.fill: parent
            anchors.margins: ValoraTheme.spacingTiny
            spacing: Math.max(2, ValoraTheme.spacingSmall - 1)

            Repeater {
                id: choices
                model: ValoraScenes.catalog

                delegate: ValoraSurface {
                    id: sceneButton
                    required property var modelData

                    readonly property bool selected: ValoraScenes.activeSceneId === modelData.id

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1
                    Layout.minimumWidth: 0
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: modelData.label
                    Accessible.checked: selected
                    Accessible.onPressAction: root.choose(sceneButton.modelData.id)
                    ValoraHint {
                        visible: sceneButton.visible && sceneLabel.truncated && sceneButton.hovered
                        text: sceneButton.modelData.label
                    }
                    surfaceRadius: ValoraTheme.radius
                    active: selected
                    raised: false
                    showSheen: false
                    showInnerRim: false
                    transparentIdle: true
                    interactive: true
                    hovered: sceneMouse.containsMouse || activeFocus
                    pressed: sceneMouse.pressed
                    hoverScale: 1
                    pressedScale: 1
                    activeFocusOnTab: true
                    idleBorderColor: ValoraTheme.borderFaint
                    hoverBorderColor: ValoraTheme.borderStrong
                    activeColor: "transparent"
                    activeBorderColor: ValoraTheme.accent
                    border.width: activeFocus ? 2 : 0

                    Column {
                        anchors.centerIn: parent
                        width: parent.width
                        spacing: 2

                        ValoraIcon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: sceneButton.modelData.icon
                            iconSize: 16
                            fill: sceneButton.selected ? 1 : 0
                            symbolWeight: sceneButton.selected ? 560 : 430
                            color: sceneButton.selected ? ValoraTheme.accent : ValoraTheme.textMuted
                        }

                        Text {
                            id: sceneLabel
                            width: parent.width - 4
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: sceneButton.modelData.label
                            color: sceneButton.selected ? ValoraTheme.text : ValoraTheme.textMuted
                            font.family: ValoraTheme.interfaceFont
                            font.pixelSize: ValoraTheme.typeLabel
                            font.weight: sceneButton.selected ? Font.DemiBold : Font.Medium
                        }
                    }

                    MouseArea {
                        id: sceneMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onPressed: sceneButton.forceActiveFocus()
                        onClicked: root.choose(sceneButton.modelData.id)
                    }

                    Keys.onPressed: event => {
                        if (event.isAutoRepeat) return
                        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                            root.choose(sceneButton.modelData.id)
                            event.accepted = true
                        }
                    }
                }
            }

            ValoraIconButton {
                id: autoSwitch
                visible: root.showAutoSwitch
                Layout.preferredWidth: 34
                Layout.preferredHeight: 34
                buttonSize: 34
                iconSize: 15
                icon: ValoraScenes.autoSwitchEnabled ? "auto_mode" : "motion_photos_off"
                Accessible.role: Accessible.CheckBox
                Accessible.name: qsTr("Automatic scene switching")
                Accessible.checked: ValoraScenes.autoSwitchEnabled
                Accessible.onPressAction: ValoraScenes.setAutoSwitch(!ValoraScenes.autoSwitchEnabled)
                ValoraHint {
                    visible: autoSwitch.visible && autoSwitch.hovered
                    text: qsTr("Automatic scene switching") + " · "
                        + (ValoraScenes.autoSwitchEnabled ? qsTr("On") : qsTr("Off"))
                }
                emphasized: ValoraScenes.autoSwitchEnabled
                transparentIdle: !ValoraScenes.autoSwitchEnabled
                showSheen: false
                hoverScale: 1
                pressedScale: 1
                onClicked: ValoraScenes.setAutoSwitch(!ValoraScenes.autoSwitchEnabled)
            }
        }
    }
}
