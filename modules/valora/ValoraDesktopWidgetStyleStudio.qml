pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.modules.valora.config

// Static previews share the wallpaper and material with the running desktop.
// No extra MPRIS client, media artwork requests, clocks or hardware probes.
ColumnLayout {
    id: root
    property string wallpaperPreviewUrl: ""
    readonly property var kinds: Object.keys(ValoraConfig.defaultDesktopWidgetStyles())
    readonly property var styles: ValoraDesktopWidgetRegistry.faceStyles
    readonly property string sharedStyle: kinds.every(id => ValoraConfig.desktopWidgetStyle(id)
        === ValoraConfig.desktopWidgetStyle(kinds[0])) ? ValoraConfig.desktopWidgetStyle(kinds[0]) : ""
    readonly property bool narrow: width < 448
    spacing: ValoraTheme.spacing

    ValoraSettingsSummary {
        Layout.fillWidth: true
        title: qsTr("Match widget styles")
        detail: qsTr("Choose one look for the clock, player and system status or adjust each below.")
        icon: "style"
        actions: ValoraSettingsChoice {
            Accessible.name: qsTr("Match widget styles")
            model: root.styles.map(style => ({ label: style.title, value: style.key }))
            currentIndex: model.findIndex(option => option.value === root.sharedStyle)
            displayText: currentIndex < 0 ? qsTr("Custom") : currentText
            onActivated: index => {
                const next = ValoraConfig.defaultDesktopWidgetStyles()
                for (const id of root.kinds) next[id] = model[index].value
                ValoraConfig.editGroup({ desktopWidgetStyles: next })
            }
        }
    }

    Repeater {
        model: root.kinds
        delegate: ColumnLayout {
            id: section
            required property string modelData
            readonly property var widget: ValoraDesktopWidgetRegistry.definition(modelData)
            Layout.fillWidth: true
            spacing: ValoraTheme.spacingSmall

            RowLayout {
                Layout.fillWidth: true
                spacing: ValoraTheme.spacingSmall
                ValoraIcon { text: section.widget.icon; iconSize: 17; color: ValoraTheme.accent }
                Text {
                    Layout.fillWidth: true
                    text: section.widget.title
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: ValoraTheme.typeBody
                    font.weight: Font.DemiBold
                    color: ValoraTheme.text
                    elide: Text.ElideRight
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: width < 324 ? 1 : 3
                columnSpacing: ValoraTheme.spacingSmall
                rowSpacing: ValoraTheme.spacingSmall
                Repeater {
                    model: root.styles
                    delegate: ValoraStyleCard {
                        id: card
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.minimumWidth: 0
                        Layout.preferredHeight: 103
                        objectName: "widget-style-" + section.widget.id + "-" + modelData.key
                        selected: ValoraConfig.desktopWidgetStyle(section.widget.id) === modelData.key
                        title: modelData.title
                        detail: modelData.detail
                        compact: true
                        wallpaper: root.wallpaperPreviewUrl
                        Accessible.name: section.widget.title + " · " + title
                        onChosen: ValoraConfig.setDesktopWidgetStyle(section.widget.id, modelData.key)

                        ValoraWidgetSurface {
                            id: sample
                            readonly property bool classic: faceStyle === "classic"
                            anchors.centerIn: parent
                            width: Math.min(163, parent.width - 14)
                            height: 44
                            faceStyle: card.modelData.key
                            surfaceRadius: classic ? 12 : aurora ? 10 : 6
                            materialOpacity: ValoraConfig.desktopWidgetsOpacity
                            Accessible.ignored: true
                            Rectangle {
                                visible: sample.aurora
                                anchors.fill: parent
                                radius: parent.radius
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0; color: ValoraTheme.accentSoft }
                                    GradientStop { position: 1; color: "transparent" }
                                }
                            }
                            Loader {
                                anchors.centerIn: parent
                                sourceComponent: section.widget.id === "clock" ? clock
                                    : section.widget.id === "system" ? status : music
                            }

                            Component {
                                id: clock
                                Row {
                                    spacing: 9
                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: sample.classic && sample.width > 111
                                        width: 30; height: 30; radius: 15
                                        color: ValoraTheme.accentSoft
                                        Rectangle { x: 14; y: 7; width: 2; height: 9; color: ValoraTheme.accent; rotation: -48; transformOrigin: Item.Bottom }
                                        Rectangle { x: 14; y: 4; width: 2; height: 12; color: ValoraTheme.text; rotation: 56; transformOrigin: Item.Bottom }
                                    }
                                    Column {
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 2
                                        Line { visible: sample.classic; width: 31 }
                                        Text {
                                            text: "10:09"
                                            font.family: ValoraTheme.interfaceFont
                                            font.pixelSize: root.narrow || sample.classic ? 17 : 22
                                            font.weight: sample.aurora ? Font.DemiBold : Font.Normal
                                            color: sample.aurora ? ValoraTheme.accent : ValoraTheme.text
                                        }
                                        Line { width: sample.classic ? 44 : 39; color: ValoraTheme.textMuted }
                                    }
                                }
                            }

                            Component {
                                id: music
                                Row {
                                    spacing: 9
                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: sample.width > 79
                                        width: 28; height: width
                                        radius: sample.classic ? width / 2 : 5
                                        color: sample.faceStyle === "minimal" ? ValoraTheme.surfaceHover : ValoraTheme.accentSoft
                                        border.color: sample.classic ? ValoraTheme.accent : "transparent"
                                        ValoraIcon {
                                            anchors.centerIn: parent
                                            text: sample.classic ? "album" : "music_note"
                                            iconSize: 15; color: ValoraTheme.accent
                                        }
                                    }
                                    Column {
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 4
                                        Line { width: root.narrow ? 29 : 53; color: ValoraTheme.text }
                                        Line { width: root.narrow ? 19 : 32; color: ValoraTheme.textMuted }
                                        Row {
                                            spacing: 5
                                            ValoraIcon { text: "skip_previous"; fill: 1; iconSize: 10 }
                                            ValoraIcon { text: "play_arrow"; fill: 1; iconSize: 11; color: ValoraTheme.accent }
                                            ValoraIcon { text: "skip_next"; fill: 1; iconSize: 10 }
                                        }
                                    }
                                }
                            }

                            Component {
                                id: status
                                Grid {
                                    columns: sample.classic && sample.width > 95 ? 1 : 2
                                    columnSpacing: root.narrow ? 7 : 12
                                    rowSpacing: 4
                                    Repeater {
                                        model: ["wifi", "volume_up"]
                                        delegate: Row {
                                            required property string modelData
                                            spacing: 6
                                            ValoraIcon {
                                                text: modelData
                                                iconSize: 12
                                                color: sample.aurora ? ValoraTheme.accent : ValoraTheme.text
                                            }
                                            Line {
                                                visible: sample.width > 105
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: sample.classic ? 62 : 22
                                                color: modelData === "wifi" ? ValoraTheme.text : ValoraTheme.accent
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    component Line: Rectangle {
        height: 3
        radius: 1.5
        color: ValoraTheme.accent
    }
}
