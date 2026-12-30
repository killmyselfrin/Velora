pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

RowLayout {
    id: root

    property string queryText: ""

    signal queryEdited(string text)
    signal clearRequested()
    signal settingsRequested()
    signal escapeRequested()
    signal selectionMoveRequested(int delta)
    signal submitRequested()
    signal inputFocused()

    function focusSearch(): void {
        searchInput.forceActiveFocus()
    }

    implicitHeight: 48
    spacing: ValoraTheme.spacing

    ValoraSurface {
        Layout.fillWidth: true
        Layout.preferredHeight: 48
        surfaceRadius: ValoraTheme.radiusLarge
        raised: false
        active: searchInput.activeFocus
        showSheen: false
        showInnerRim: false
        idleColor: ValoraTheme.surface
        activeColor: ValoraTheme.surface
        idleBorderColor: ValoraTheme.borderStrong
        activeBorderColor: ValoraTheme.accentBorder

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: ValoraTheme.panelPadding + 1
            anchors.rightMargin: ValoraTheme.spacing + 1
            spacing: ValoraTheme.spacing

            ValoraIcon {
                text: "search"
                iconSize: 19
                fill: searchInput.activeFocus ? 1 : 0
                symbolWeight: searchInput.activeFocus ? 540 : 430
                color: searchInput.activeFocus ? ValoraTheme.accent : ValoraTheme.textMuted
            }

            TextInput {
                id: searchInput
                onActiveFocusChanged: if (activeFocus) root.inputFocused()
                font.family: ValoraTheme.interfaceFont

                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumWidth: 0
                verticalAlignment: TextInput.AlignVCenter
                selectByMouse: true
                activeFocusOnTab: true
                Accessible.name: qsTr("Search Valora")
                color: ValoraTheme.text
                selectionColor: ValoraTheme.accentSoft
                selectedTextColor: ValoraTheme.text
                font.pixelSize: ValoraTheme.typeBody + 1
                clip: true
                text: root.queryText

                Text {
                    font.family: ValoraTheme.interfaceFont
                    anchors.verticalCenter: parent.verticalCenter
                    visible: searchInput.text.length === 0
                    width: parent.width
                    elide: Text.ElideRight
                    text: qsTr("Search apps and Valora")
                    color: ValoraTheme.textMuted
                    font.pixelSize: ValoraTheme.typeBody
                }

                onTextEdited: {
                    if (root.queryText !== text)
                        root.queryEdited(text)
                }

                Keys.onPressed: event => {
                    if (searchInput.inputMethodComposing)
                        return
                    if (event.key === Qt.Key_Escape) {
                        root.escapeRequested()
                        event.accepted = true
                    } else if (event.key === Qt.Key_Down) {
                        root.selectionMoveRequested(1)
                        event.accepted = true
                    } else if (event.key === Qt.Key_Up) {
                        root.selectionMoveRequested(-1)
                        event.accepted = true
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        if (!event.isAutoRepeat) root.submitRequested()
                        event.accepted = true
                    }
                }
            }

            ValoraIconButton {
                id: clear
                visible: searchInput.text.length > 0
                buttonSize: 30
                iconSize: 16
                icon: "close"
                transparentIdle: true
                showSheen: false
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Clear search")
                Accessible.onPressAction: clicked()
                onClicked: {
                    root.clearRequested()
                    root.focusSearch()
                }
                ValoraHint { visible: clear.visible && clear.hovered; text: clear.Accessible.name }
            }

            Rectangle {
                Layout.preferredHeight: 20
                Layout.preferredWidth: 1
                color: ValoraTheme.border
            }

            ValoraIconButton {
                id: settings
                buttonSize: 32
                iconSize: 18
                icon: "settings"
                transparentIdle: true
                showSheen: false
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Open Settings")
                Accessible.onPressAction: clicked()
                onClicked: root.settingsRequested()
                ValoraHint { visible: settings.visible && settings.hovered; text: settings.Accessible.name }
            }
        }
    }
}
