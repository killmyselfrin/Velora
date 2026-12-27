pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.modules.valora.config

Item {
    id: root
    property int subpage: -1
    readonly property bool modulesOnly: subpage === 2

    property string moduleOrientation: ValoraConfig.barVertical ? "vertical" : "horizontal"
    readonly property string orientation: modulesOnly ? moduleOrientation
        : ValoraConfig.barVertical ? "vertical" : "horizontal"

    function controlTarget(group: string): var {
        return root.modulesOnly ? null : appearance.item?.controlTarget(group)
    }

    implicitHeight: studioColumn.implicitHeight

    ColumnLayout {
        id: studioColumn
        width: parent.width
        spacing: 10

        ValoraSurface {
            visible: root.modulesOnly
            Layout.fillWidth: true
            Layout.preferredHeight: 48
            surfaceRadius: ValoraTheme.radiusLarge
            raised: false
            showSheen: false
            showInnerRim: false
            idleColor: ValoraTheme.surfaceSubtle
            border.color: "transparent"

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 8

                Text {
                    Layout.leftMargin: 5
                    text: qsTr("Editing layout")
                    color: ValoraTheme.textFaint
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: 12
                    font.weight: Font.Medium
                }

                Item { Layout.fillWidth: true }

                Repeater {
                    model: [
                        { id: "horizontal", label: qsTr("Horizontal"), icon: "horizontal_rule" },
                        { id: "vertical", label: qsTr("Vertical"), icon: "more_vert" }
                    ]

                    delegate: ValoraSurface {
                        id: modeButton
                        required property var modelData

                        readonly property bool selected: root.orientation === String(modelData.id)

                        Layout.preferredWidth: modeRow.implicitWidth + 20
                        Layout.preferredHeight: 32
                        surfaceRadius: ValoraTheme.radius
                        raised: false
                        active: selected
                        transparentIdle: !selected
                        interactive: true
                        hovered: modeMouse.containsMouse || activeFocus
                        activeFocusOnTab: true
                        Accessible.role: Accessible.RadioButton
                        Accessible.name: modelData.label
                        Accessible.checked: selected
                        Accessible.onPressAction: choose()
                        Keys.onReturnPressed: choose()
                        Keys.onSpacePressed: choose()
                        Keys.onEnterPressed: choose()
                        function choose(): void { root.moduleOrientation = String(modelData.id) }
                        pressed: modeMouse.pressed
                        showSheen: false
                        showInnerRim: false
                        idleBorderColor: "transparent"
                        hoverBorderColor: "transparent"
                        activeBorderColor: "transparent"
                        activeColor: ValoraTheme.accentSoft

                        RowLayout {
                            id: modeRow
                            anchors.centerIn: parent
                            spacing: 6

                            ValoraIcon {
                                text: modeButton.modelData.icon
                                iconSize: 14
                                fill: modeButton.selected ? 1 : 0
                                color: modeButton.selected ? ValoraTheme.accent : ValoraTheme.textMuted
                            }

                            Text {
                                text: modeButton.modelData.label
                                color: modeButton.selected ? ValoraTheme.text : ValoraTheme.textMuted
                                font.family: ValoraTheme.interfaceFont
                                font.pixelSize: 12
                                font.weight: modeButton.selected ? Font.DemiBold : Font.Medium
                            }
                        }

                        MouseArea {
                            id: modeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: modeButton.choose()
                        }
                    }
                }
            }
        }

        Loader {
            active: root.subpage === 0
            visible: active
            Layout.fillWidth: true
            sourceComponent: ValoraBarStyles {}
        }

        Loader {
            active: root.subpage === 4
            visible: active
            Layout.fillWidth: true
            sourceComponent: ValoraWinterSettings {}
        }

        Loader {
            id: appearance
            active: root.subpage === 1
            visible: active
            Layout.fillWidth: true
            sourceComponent: ValoraBarAppearanceSettings {}
        }

        Loader {
            active: root.modulesOnly
            visible: active
            Layout.fillWidth: true
            sourceComponent: ValoraBarLayoutEditor { orientation: root.orientation }
        }
    }
}
