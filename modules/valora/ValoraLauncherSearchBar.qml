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
        transparentIdle: true
        activeColor: "transparent"
        activeBorderColor: "transparent"

        Rectangle {
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width - 8
            height: 1
            color: ValoraTheme.border
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: searchInput.activeFocus ? parent.width : 0
                height: 1
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "transparent" }
                    GradientStop { position: 0.34; color: ValoraTheme.accent }
                    GradientStop { position: 0.68; color: ValoraTheme.accentBlue }
                    GradientStop { position: 1; color: "transparent" }
                }
                Behavior on width {
                    enabled: ValoraMotion.panelTransformEnabled && root.visible
                    NumberAnimation { duration: ValoraMotion.panelEnterDuration; easing.type: ValoraMotion.easeEmphasized }
                }
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: ValoraTheme.spacingSmall
            anchors.rightMargin: ValoraTheme.spacingTiny
            spacing: ValoraTheme.panelPadding

            ValoraIcon {
                text: "search"
                iconSize: 23
                fill: searchInput.activeFocus ? 1 : 0
                symbolWeight: searchInput.activeFocus ? 540 : 430
                color: searchInput.activeFocus ? ValoraTheme.accent : ValoraTheme.textMuted
            }

            TextInput {
                id: searchInput
                ValoraInputPulse { field: searchInput }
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
                font.pixelSize: ValoraTheme.typeTitle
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
                    font.pixelSize: ValoraTheme.typeTitle - 1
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
