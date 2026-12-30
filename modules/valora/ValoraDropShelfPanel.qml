import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland

import qs.modules.valora.services

Scope {
    id: root

    readonly property var focusedScreen: Quickshell.screens.find(screen => screen.name === Hyprland.focusedMonitor?.name)
        ?? Quickshell.screens[0]
    readonly property var targetScreen: Quickshell.screens.find(screen => screen.name === ValoraDropShelf.targetScreenName)
        ?? root.focusedScreen

    PanelWindow {
        id: shelfWindow

        visible: ValoraDropShelf.open
        screen: root.targetScreen
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        implicitWidth: Math.min(484, Math.max(220, (screen?.width ?? 520) - 36))
        implicitHeight: 266

        anchors {
            top: true
            left: true
        }

        margins {
            left: Math.max(18, Math.min((shelfWindow.screen?.width ?? 1920) - implicitWidth - 18,
                ValoraDropShelf.positionX - implicitWidth / 2))
            top: Math.max(18, Math.min((shelfWindow.screen?.height ?? 1080) - implicitHeight - 18,
                ValoraDropShelf.positionY - implicitHeight - 32))
        }

        WlrLayershell.namespace: "quickshell:valora-dropshelf"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        onVisibleChanged: {
            if (visible) {
                shelfPanel.entered = false
                Qt.callLater(() => shelfPanel.entered = true)
            } else {
                shelfPanel.entered = false
            }
        }

        DropArea {
            anchors.fill: parent
            keys: ["text/uri-list"]
            onEntered: drag => drag.accepted = drag.hasUrls
            onDropped: drop => {
                if (!drop.hasUrls) {
                    drop.accepted = false
                    return
                }
                drop.accepted = ValoraDropShelf.addItems(drop.urls)
            }
        }

        ValoraSurface {
            id: shelfPanel
            focus: true
            Keys.onEscapePressed: ValoraDropShelf.hide()
            property bool entered: false

            anchors.fill: parent
            surfaceRadius: ValoraTheme.radiusHero
            raised: true
            showSheen: false
            idleBorderColor: ValoraTheme.borderStrong
            opacity: entered ? 1 : 0

            Behavior on opacity {
                NumberAnimation { duration: ValoraMotion.standard; easing.type: ValoraMotion.easeStandard }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: ValoraTheme.panelPadding + 1
                spacing: ValoraTheme.spacingSmall + 2

                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    spacing: ValoraTheme.spacing

                    ValoraSurface {
                        Layout.preferredWidth: 32
                        Layout.preferredHeight: 32
                        surfaceRadius: ValoraTheme.radius
                        active: true
                        raised: false
                        showSheen: false
                        showInnerRim: false

                        ValoraIcon {
                            anchors.centerIn: parent
                            text: "shelves"
                            iconSize: 17
                            fill: 1
                            symbolWeight: 540
                            color: ValoraTheme.accent
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: qsTr("Drop Shelf")
                        color: ValoraTheme.text
                        font.family: ValoraTheme.interfaceFont
                        font.pixelSize: ValoraTheme.typeBody
                        font.weight: Font.DemiBold
                    }

                    ValoraSurface {
                        Layout.maximumWidth: shelfWindow.width * 0.58
                        implicitWidth: itemCount.implicitWidth + ValoraTheme.spacingLarge
                        implicitHeight: 24
                        surfaceRadius: ValoraTheme.radiusSmall
                        transparentIdle: true
                        showSheen: false
                        showInnerRim: false

                        Text {
                            id: itemCount
                            width: Math.min(implicitWidth, parent.width - 12)
                            elide: Text.ElideRight
                            anchors.centerIn: parent
                            text: ValoraDropShelf.message || qsTr("%1 items").arg(ValoraDropShelf.items.length)
                            color: ValoraTheme.textFaint
                            font.family: ValoraTheme.interfaceFont
                            font.pixelSize: ValoraTheme.typeClock
                            font.weight: Font.Medium
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: ValoraTheme.borderFaint
                }

                ListView {
                    id: shelfList

                    Layout.fillWidth: true
                    Layout.preferredHeight: 148
                    orientation: ListView.Horizontal
                    spacing: ValoraTheme.spacingSmall + 2
                    clip: true
                    model: ValoraDropShelf.open ? ValoraDropShelf.items : []
                    boundsBehavior: Flickable.StopAtBounds
                    flickDeceleration: 2500

                    delegate: ValoraDropShelfItem {
                        required property string modelData
                        required property int index

                        entryPath: modelData
                        itemIndex: index
                        onOpenRequested: path => ValoraDropShelf.openPath(path)
                        onRevealRequested: path => ValoraDropShelf.revealPath(path)
                        onCopyRequested: path => ValoraDropShelf.copyPaths([path])
                        onRemoveRequested: index => ValoraDropShelf.removeAt(index)
                    }

                    Column {
                        anchors.centerIn: parent
                        visible: ValoraDropShelf.items.length === 0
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
                                text: "move_to_inbox"
                                iconSize: 23
                                color: ValoraTheme.textFaint
                            }
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: qsTr("Drop files here")
                            color: ValoraTheme.textMuted
                            font.family: ValoraTheme.interfaceFont
                            font.pixelSize: ValoraTheme.typeClock
                            font.weight: Font.Medium
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: ValoraTheme.spacingSmall

                    ValoraActionButton {
                        Layout.fillWidth: true
                        label: qsTr("Copy")
                        icon: "content_copy"
                        emphasized: true
                        enabled: ValoraDropShelf.items.length > 0
                        onTriggered: ValoraDropShelf.copyPaths(ValoraDropShelf.items)
                    }
                    ValoraActionButton {
                        Layout.fillWidth: true
                        label: qsTr("Clear")
                        icon: "delete_sweep"
                        enabled: ValoraDropShelf.items.length > 0
                        onTriggered: ValoraDropShelf.clear()
                    }
                    ValoraActionButton {
                        Layout.fillWidth: true
                        label: qsTr("Close")
                        icon: "close"
                        onTriggered: ValoraDropShelf.hide()
                    }
                }
            }
        }
    }

    IpcHandler {
        target: "dropShelf"
        function open(): void { ValoraDropShelf.open = true }
        function close(): void { ValoraDropShelf.hide() }
        function clear(): void { ValoraDropShelf.clear() }
        function copyAll(): void { ValoraDropShelf.copyPaths(ValoraDropShelf.items) }
    }
}
