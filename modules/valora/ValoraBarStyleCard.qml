pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import qs.modules.valora.config
import qs.modules.valora.services

ValoraSurface {
    id: tile
    required property var preset
    required property var layout
    required property bool selected
    required property bool atBottom
    signal chosen()

    readonly property bool centered: preset.id === "halo" || preset.id === "orbit"
    readonly property bool panel: preset.surface === "panel" || preset.id === "mosaic"
    readonly property bool segments: preset.group === "segmented" || preset.group === "separated"
    readonly property color ink: ValoraTheme.text
    readonly property color material: Qt.alpha(ValoraTheme.background, preset.opacity)
    readonly property string wall: ValoraConfig.wallpaperPath || ValoraPaths.defaultWallpaperPath
    objectName: "bar-style-" + preset.id
    surfaceRadius: ValoraTheme.radiusLarge
    active: selected
    interactive: true
    activeFocusOnTab: true
    hovered: pointer.containsMouse || activeFocus
    pressed: pointer.pressed
    idleColor: ValoraTheme.surfaceDeep
    activeColor: ValoraTheme.accentSoft
    idleBorderColor: ValoraTheme.borderFaint
    border.color: activeFocus || active ? ValoraTheme.accent : hovered ? ValoraTheme.borderStrong : ValoraTheme.borderFaint
    showSheen: false
    showInnerRim: false
    Accessible.role: Accessible.RadioButton
    Accessible.checked: selected
    Accessible.name: preset.label
    Accessible.description: preset.detail
    Accessible.onPressAction: chosen()
    Keys.onSpacePressed: chosen()
    Keys.onEnterPressed: chosen()
    Keys.onReturnPressed: chosen()

    Rectangle {
        id: rounding
        anchors.fill: miniature
        radius: ValoraTheme.radius
        layer.enabled: true
        visible: false
    }

    Item {
        id: miniature
        anchors { top: parent.top; left: parent.left; right: parent.right; margins: 7 }
        height: parent.height - 71
        layer.enabled: true
        layer.effect: MultiEffect { maskEnabled: true; maskSource: rounding }

        Image {
            anchors.fill: parent
            source: ValoraWallpapers.isVideo(tile.wall) ? ValoraWallpapers.generatedVideoPosterUrl(tile.wall)
                : ValoraPaths.fileUrl(tile.wall)
            sourceSize: Qt.size(550, 265)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
        Rectangle {
            anchors.fill: parent
            color: Qt.alpha(ValoraTheme.background, tile.hovered ? 0.06 : 0.22)
        }
        Rectangle {
            id: miniatureBar
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width - (tile.centered ? (tile.preset.id === "orbit" ? 56 : 34) : tile.panel ? 0 : 14)
            height: Math.round(tile.preset.height / 2.2)
            y: tile.atBottom ? parent.height - height - inset : inset
            readonly property int inset: tile.panel ? 0 : 7
            radius: Math.min(height / 2, tile.preset.radius / 2)
            color: tile.preset.background && (tile.panel || tile.centered) ? tile.material : "transparent"
            Repeater {
                model: ["left", "center", "right"]
                delegate: Rectangle {
                    id: zone
                    required property string modelData
                    required property int index
                    readonly property var items: tile.layout[modelData] ?? []
                    readonly property real limit: (miniatureBar.width - 6) * (index === 1 ? 0.28 : 0.34)
                    readonly property bool filled: tile.preset.group === "pills" && tile.preset.background
                    visible: items.length > 0
                    width: Math.min(limit, icons.implicitWidth + 9)
                    height: miniatureBar.height - (tile.panel ? 4 : 0)
                    x: index === 0 ? 2 : index === 1 ? (miniatureBar.width - width) / 2 : miniatureBar.width - width - 2
                    y: (miniatureBar.height - height) / 2
                    radius: miniatureBar.radius
                    color: filled ? tile.material : "transparent"
                    Row {
                        id: icons
                        anchors.centerIn: parent
                        scale: Math.min(1, (zone.width - 5) / Math.max(1, implicitWidth))
                        spacing: tile.preset.spacing * 0.52
                        Repeater {
                            model: zone.items
                            delegate: Rectangle {
                                id: symbol
                                required property string modelData
                                readonly property bool clock: modelData === "clock"
                                readonly property bool spaces: modelData === "workspaces"
                                readonly property bool player: modelData === "context"
                                height: zone.height - 3
                                width: clock ? 32 : spaces ? 24 : player ? 26 : tile.segments ? 14 : 11
                                color: tile.segments ? Qt.alpha(ValoraTheme.surfaceRaised, 0.98) : "transparent"
                                radius: Math.min(height / 2, tile.preset.radius / 3)
                                Loader {
                                    anchors.centerIn: parent
                                    sourceComponent: symbol.spaces ? dots : symbol.clock ? time
                                        : symbol.player ? track : glyph
                                }
                                Component {
                                    id: time
                                    Text {
                                        text: "12:48"
                                        font.family: ValoraTheme.interfaceFont
                                        font.weight: Font.DemiBold
                                        font.pixelSize: 9
                                        color: tile.ink
                                    }
                                }
                                Component {
                                    id: dots
                                    Row {
                                        spacing: 2
                                        Repeater {
                                            model: 4
                                            Rectangle {
                                                required property int index
                                                width: index === 1 ? 7 : 3
                                                height: 3
                                                radius: 2
                                                color: index === 1 ? ValoraTheme.accent : ValoraTheme.textMuted
                                            }
                                        }
                                    }
                                }
                                Component {
                                    id: track
                                    Row {
                                        spacing: 2
                                        height: 11
                                        Repeater {
                                            model: [3, 7, 10, 4, 8, 5]
                                            Rectangle {
                                                required property int modelData
                                                width: 2
                                                height: modelData
                                                y: (11 - height) / 2
                                                radius: 1
                                                color: ValoraTheme.accent
                                            }
                                        }
                                    }
                                }
                                Component {
                                    id: glyph
                                    ValoraIcon {
                                        text: ValoraBarModuleRegistry.definition(symbol.modelData)?.icon ?? "circle"
                                        iconSize: 10
                                        color: symbol.modelData === "control" ? ValoraTheme.accent : tile.ink
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Text {
        id: label
        anchors { top: miniature.bottom; topMargin: 6; left: parent.left; leftMargin: 12; right: status.left; rightMargin: 4 }
        text: tile.preset.label
        color: tile.selected ? ValoraTheme.accent : ValoraTheme.text
        font.family: ValoraTheme.interfaceFont
        font.weight: Font.DemiBold
        font.pixelSize: 14
        elide: Text.ElideRight
    }
    ValoraIcon {
        id: status
        visible: tile.selected
        anchors { verticalCenter: label.verticalCenter; right: parent.right; rightMargin: 11 }
        text: "check_circle"
        fill: 1
        color: ValoraTheme.accent
        iconSize: 17
    }
    Text {
        id: description
        anchors { top: label.bottom; topMargin: 2; left: label.left; right: parent.right; rightMargin: 10 }
        text: tile.preset.detail
        color: ValoraTheme.textMuted
        font.family: ValoraTheme.interfaceFont
        font.pixelSize: 11
        wrapMode: Text.Wrap
        maximumLineCount: 2
        elide: Text.ElideRight
    }
    MouseArea {
        id: pointer
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: tile.chosen()
    }
    ValoraHint { visible: tile.hovered && description.truncated; text: description.text }
}
