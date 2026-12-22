pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import Quickshell.Hyprland
import qs.modules.valora.config

// Mirror the active overview group without capturing any windows or wallpapers.
ValoraSurface {
    id: root

    readonly property int activeId: Math.max(1, Math.min(100, Hyprland.focusedMonitor?.activeWorkspace?.id ?? 1))
    readonly property int workspaceCount: Math.max(2, Math.min(12, ValoraConfig.overviewWorkspaceCount))
    readonly property int workspaceColumns: Math.max(1, Math.min(ValoraConfig.overviewColumns, workspaceCount))
    readonly property int groupStart: Math.floor((activeId - 1) / workspaceCount) * workspaceCount + 1
    readonly property int rowCount: Math.ceil(workspaceCount / workspaceColumns)

    implicitHeight: Math.max(186, rowCount * 22 + 32)
    surfaceRadius: ValoraTheme.radiusLarge
    showSheen: false
    raised: false

    RowLayout {
        anchors.fill: parent
        anchors.margins: ValoraTheme.spacingLarge
        spacing: ValoraTheme.spacingLarge

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: 420
            Grid {
                id: grid
                readonly property real cellWidth: Math.max(1, (width - spacing * (columns - 1)) / columns)
                readonly property real cellHeight: Math.max(1, (height - spacing * (root.rowCount - 1)) / root.rowCount)
                anchors.centerIn: parent
                width: Math.min(parent.width, 138 * columns)
                height: Math.min(parent.height, cellWidth * 9 / 16 * root.rowCount + spacing * (root.rowCount - 1))
                columns: root.workspaceColumns
                spacing: 5

                Repeater {
                    model: root.workspaceCount
                    delegate: Rectangle {
                        id: space
                        required property int index
                        readonly property int desktopId: root.groupStart + index
                        readonly property bool current: desktopId === root.activeId
                        width: grid.cellWidth
                        height: grid.cellHeight
                        radius: Math.min(ValoraTheme.radiusSmall, height / 4)
                        color: current ? ValoraTheme.accentSoft : ValoraTheme.surfaceSubtle
                        border.color: current ? ValoraTheme.accent : ValoraTheme.borderStrong
                        Text {
                            anchors.centerIn: parent
                            text: String(space.desktopId)
                            color: space.current ? ValoraTheme.accent : ValoraTheme.textMuted
                            font.family: ValoraTheme.interfaceFont
                            font.weight: Font.DemiBold
                            font.pixelSize: Math.min(13, parent.height * 0.72)
                        }
                    }
                }
            }
        }

        ColumnLayout {
            Layout.preferredWidth: Math.min(root.width * 0.36, 245)
            Layout.fillWidth: false
            spacing: ValoraTheme.spacing
            Text {
                Layout.fillWidth: true
                text: qsTr("%1 workspaces · %2 columns").arg(root.workspaceCount).arg(root.workspaceColumns)
                color: ValoraTheme.textMuted
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: 12
                wrapMode: Text.WordWrap
            }
            ValoraSurface {
                id: openButton
                Layout.fillWidth: true
                Layout.preferredHeight: 40
                active: true
                activeColor: ValoraTheme.accentSoft
                surfaceRadius: ValoraTheme.radius
                interactive: true
                hovered: actionMouse.containsMouse || activeFocus
                pressed: actionMouse.pressed
                showSheen: false
                activeFocusOnTab: true
                Accessible.role: Accessible.Button
                Accessible.name: openLabel.text
                Accessible.onPressAction: open()
                Keys.onReturnPressed: open()
                Keys.onEnterPressed: open()
                Keys.onSpacePressed: open()
                function open(): void { ValoraState.setPrimaryOpen("overview", true) }
                Text {
                    id: openLabel
                    anchors.centerIn: parent
                    width: parent.width - 12
                    text: qsTr("Open Spaces")
                    color: ValoraTheme.accent
                    font.family: ValoraTheme.interfaceFont
                    font.weight: Font.DemiBold
                    font.pixelSize: 12
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                }
                MouseArea {
                    id: actionMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: openButton.open()
                }
            }
        }
    }
}
