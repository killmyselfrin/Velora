pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland

import qs.modules.valora.config
import qs.modules.valora.services

Scope {
    id: root

    function openCentered(): void {
        const name = Hyprland.focusedMonitor?.name
        const screen = Quickshell.screens.find(item => item.name === name) ?? Quickshell.screens[0]
        if (screen)
            ValoraState.openDesktopMenu(screen, screen.width / 2, screen.height / 2)
    }

    function close(): void {
        ValoraState.setPrimaryOpen("desktopMenu", false)
    }

    function startWidgetEditing(): void {
        const screen = ValoraState.desktopMenuScreen ?? Quickshell.screens[0]
        if (!screen)
            return
        const id = ValoraState.desktopMenuWidgetId
        // Free placement is additive: the previous rail composition is saved.
        ValoraConfig.desktopWidgetsEnabled = true
        ValoraConfig.desktopWidgetsLayout = "free"
        ValoraState.beginWidgetEditing(String(screen.name), ValoraDesktopWidgetRegistry.definition(id) ? id : "")
    }

    Loader {
        active: ValoraState.desktopMenuOpen

        sourceComponent: PanelWindow {
            id: menuWindow

            screen: ValoraState.desktopMenuScreen ?? Quickshell.screens[0]
            readonly property string output: Quickshell.screens.length > 1 || Object.keys(ValoraConfig.wallpaperMonitors).length
                ? (screen?.name ?? "") : ""
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            exclusiveZone: 0
            WlrLayershell.namespace: "quickshell:valora-desktop-menu"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: ValoraState.desktopMenuOpen && !ValoraState.screenLocked
                ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: root.close()
            }

            ValoraSurface {
                id: menuCard
                property bool entered: false

                width: Math.max(1, Math.min(menuWindow.width - 24, 312))
                implicitHeight: Math.max(1, Math.min(menuWindow.height - 24, menuContent.implicitHeight + 22))
                x: Math.max(12, Math.min(ValoraState.desktopMenuX, menuWindow.width - width - 12))
                y: Math.max(12, Math.min(ValoraState.desktopMenuY, menuWindow.height - implicitHeight - 12))
                surfaceRadius: 15
                raised: true
                showSheen: false
                border.color: ValoraTheme.borderStrong
                clip: true
                opacity: entered ? 1 : 0

                Behavior on opacity {
                    NumberAnimation { duration: ValoraMotion.standard; easing.type: ValoraMotion.easeStandard }
                }

                Component.onCompleted: {
                    forceActiveFocus()
                    Qt.callLater(() => entered = true)
                }

                Rectangle {
                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                        leftMargin: 15
                        rightMargin: 15
                    }
                    height: 1
                    color: ValoraTheme.accent
                    opacity: 0.40
                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.AllButtons
                }

                Flickable {
                    id: scroll
                    anchors.fill: parent
                    anchors.margins: 11
                    boundsBehavior: Flickable.StopAtBounds
                    contentWidth: width
                    contentHeight: menuContent.implicitHeight
                    clip: true
                    Controls.ScrollBar.vertical: Controls.ScrollBar { policy: Controls.ScrollBar.AsNeeded }
                    ValoraFocusReveal { boundary: scroll; margin: 4 }

                    ColumnLayout {
                        id: menuContent
                        width: scroll.width - (scroll.contentHeight > scroll.height ? 10 : 0)
                        spacing: menuWindow.height < 390 ? 2 : 5

                        Entry {
                            icon: "widgets"
                            label: qsTr("Edit widgets")
                            Accessible.description: qsTr("Position, size and visibility")
                            onTriggered: root.startWidgetEditing()
                        }

                        Entry {
                            icon: ValoraActionRegistry.icon("wallpaper")
                            label: qsTr("Wallpaper gallery")
                            detail: ValoraConfig.wallpaperPathForScreen(menuWindow.screen?.name).split("/").pop() || ""
                            Accessible.description: qsTr("Browse and preview backgrounds")
                            onTriggered: ValoraState.openWallpaperMenu(menuWindow.output, false)
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 5

                            ValoraActionButton {
                                Layout.fillWidth: true
                                dense: true
                                icon: "casino"
                                label: qsTr("Random")
                                onTriggered: {
                                    ValoraWallpapers.randomFromCurrentFolder(menuWindow.output)
                                    root.close()
                                }
                            }

                            ValoraActionButton {
                                Layout.fillWidth: true
                                dense: true
                                icon: "folder_open"
                                label: qsTr("From file…")
                                onTriggered: ValoraState.openWallpaperMenu(menuWindow.output, true)
                            }
                        }

                        Separator {}

                        Entry {
                            icon: ValoraActionRegistry.icon("dropShelf")
                            label: ValoraActionRegistry.label("dropShelf")
                            detail: ValoraDropShelf.items.length ? String(ValoraDropShelf.items.length) : ""
                            Accessible.description: ValoraDropShelf.items.length > 0
                                ? qsTr("%1 items ready").arg(ValoraDropShelf.items.length)
                                : qsTr("Temporary files and drops")
                            onTriggered: {
                                const pointX = ValoraState.desktopMenuX
                                const pointY = ValoraState.desktopMenuY
                                const target = menuWindow.screen?.name ?? ""
                                root.close()
                                ValoraDropShelf.showOnScreen([], pointX, pointY, target)
                            }
                        }

                        Entry {
                            icon: "view_quilt"
                            label: qsTr("Workspaces")
                            Accessible.description: qsTr("Number of desktops and overview grid")
                            onTriggered: ValoraSettingsRouter.request("desktop", "")
                        }

                        Entry {
                            icon: ValoraActionRegistry.icon("controlCenter")
                            label: ValoraActionRegistry.label("controlCenter")
                            Accessible.description: qsTr("Network, audio, privacy and notifications")
                            onTriggered: ValoraState.setPrimaryOpen("controlCenter", true)
                        }

                        Entry {
                            icon: "settings"
                            label: qsTr("Settings")
                            Accessible.description: qsTr("Configure Valora")
                            onTriggered: ValoraSettingsRouter.request("home", "")
                        }

                        Separator {}

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 5

                            ValoraActionButton {
                                Layout.fillWidth: true
                                icon: "refresh"
                                label: qsTr("Reload config")
                                Accessible.description: qsTr("Reload Hyprland and Valora")
                                onTriggered: {
                                    root.close()
                                    ValoraSession.reloadDesktop()
                                }
                            }

                            ValoraActionButton {
                                Layout.fillWidth: true
                                icon: ValoraActionRegistry.icon("session")
                                label: ValoraActionRegistry.label("session")
                                selected: true
                                onTriggered: ValoraState.setPrimaryOpen("session", true)
                            }
                        }
                    }
                }

                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Escape) {
                        event.accepted = true
                        root.close()
                    } else if ([Qt.Key_Right, Qt.Key_Left, Qt.Key_Up, Qt.Key_Down].includes(event.key)) {
                        event.accepted = true
                        const control = menuCard.Window.window?.activeFocusItem ?? menuCard
                        const forward = event.key === Qt.Key_Right || event.key === Qt.Key_Down
                        control.nextItemInFocusChain(forward)?.forceActiveFocus(Qt.TabFocusReason)
                    }
                }
            }
        }
    }

    IpcHandler {
        target: "valoraDesktop"
        function toggle(): void { ValoraState.desktopMenuOpen ? root.close() : root.openCentered() }
        function open(): void { root.openCentered() }
        function close(): void { root.close() }
    }

    component Separator: Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        Layout.topMargin: 2
        Layout.bottomMargin: 2
        color: ValoraTheme.borderFaint
    }

    component Entry: ValoraActionButton {
        id: entry

        property string detail: ""

        Layout.fillWidth: true
        Layout.preferredHeight: 34
        idleColor: "transparent"
        alignLeft: true
        trailingInset: metadata.visible ? metadata.width + 6 : 0
        border.color: activeFocus ? ValoraTheme.accent : "transparent"

        Text {
            id: metadata
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width * 0.39
            visible: entry.detail.length > 0 && parent.width > 245
            horizontalAlignment: Text.AlignRight
            text: entry.detail
            textFormat: Text.PlainText
            elide: Text.ElideMiddle
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: ValoraTheme.typeLabel
            color: ValoraTheme.textMuted
        }
    }
}
