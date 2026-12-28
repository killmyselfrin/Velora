pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

ValoraSurface {
    id: root

    property string wallpaperPreviewUrl: ""
    readonly property int rows: Math.ceil(group.workspaceCount / group.columns)
    readonly property bool narrow: width < 470
    implicitHeight: content.implicitHeight + 24
    surfaceRadius: ValoraTheme.radiusLarge
    idleColor: ValoraTheme.surfaceDeep
    showSheen: false
    showInnerRim: false
    raised: false

    ValoraOverviewGroup { id: group }

    GridLayout {
        id: content
        width: Math.max(0, parent.width - 24)
        anchors.centerIn: parent
        columns: root.narrow ? 1 : 2
        columnSpacing: 18
        rowSpacing: 10

        ValoraPreviewFrame {
            Layout.fillWidth: true
            Layout.preferredWidth: 450
            Layout.preferredHeight: Math.max(128, Math.min(186, 58 * root.rows + 24), 22 * root.rows + 20)
            wallpaper: root.wallpaperPreviewUrl
            shade: 0.39

            Grid {
                id: grid
                columns: group.columns
                spacing: 4
                anchors.centerIn: parent
                width: Math.max(1, Math.min(parent.width - 20, 148 * columns))
                height: Math.max(1, Math.min(parent.height - 20, root.rows * 78))

                Repeater {
                    model: group.workspaceIds
                    delegate: Rectangle {
                        id: space
                        required property int modelData
                        readonly property bool current: modelData === group.activeWorkspaceId
                        readonly property int windows: group.workspaceForId(modelData)?.toplevels?.values.length ?? 0
                        width: (grid.width - grid.spacing * (group.columns - 1)) / group.columns
                        height: (grid.height - grid.spacing * (root.rows - 1)) / root.rows
                        radius: Math.min(ValoraTheme.radiusSmall, height / 4)
                        color: current ? ValoraTheme.accent : Qt.alpha(ValoraTheme.surface, 0.84)
                        border.color: current ? ValoraTheme.accent : ValoraTheme.borderStrong
                        Accessible.role: Accessible.StaticText
                        Accessible.name: qsTr("Workspace %1").arg(modelData) + " · " + qsTr("%1 windows").arg(windows)

                        Row {
                            anchors.centerIn: parent
                            spacing: 6
                            Text {
                                text: String(space.modelData)
                                color: space.current ? ValoraTheme.accentInk : ValoraTheme.text
                                font.family: ValoraTheme.interfaceFont
                                font.weight: Font.DemiBold
                                font.pixelSize: ValoraTheme.typeClock
                            }
                            Repeater {
                                model: Math.min(Math.max(0, Math.floor((space.width - 40) / 10)), 4, space.windows)
                                delegate: Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 4
                                    height: 4
                                    radius: 2
                                    color: space.current ? ValoraTheme.accentInk : ValoraTheme.accent
                                }
                            }
                        }
                    }
                }
            }
        }

        GridLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 217
            columns: root.narrow ? 2 : 1
            columnSpacing: 6
            rowSpacing: 10

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                Text {
                    Layout.fillWidth: true
                    text: qsTr("Workspace %1").arg(group.activeWorkspaceId)
                    color: ValoraTheme.text
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: ValoraTheme.typeBody
                    font.weight: Font.DemiBold
                    wrapMode: Text.Wrap
                }
                Text {
                    Layout.fillWidth: true
                    text: qsTr("%1 workspaces · %2 columns").arg(group.workspaceCount).arg(group.columns)
                    color: ValoraTheme.textMuted
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: ValoraTheme.typeClock
                    wrapMode: Text.Wrap
                }
            }
            ValoraSettingsAction {
                Layout.fillWidth: !root.narrow
                icon: "view_quilt"
                label: qsTr("Open Spaces")
                onTriggered: ValoraState.setPrimaryOpen("overview", true)
            }
        }
    }
}
