pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

// A status, a short explanation and optional controls. Actions reflow below the
// copy on narrow panels, including when a translation needs more room.
ValoraSurface {
    id: root

    required property string title
    property string detail: ""
    property string icon: ""
    property Component artwork: null
    property Component actions: null
    property bool highlighted: false
    readonly property int inset: width < 500 ? 12 : 16
    readonly property bool stacked: actions !== null && width - 2 * inset - buttons.implicitWidth < 275

    implicitHeight: body.implicitHeight + 2 * inset
    surfaceRadius: ValoraTheme.radiusLarge
    raised: false
    showInnerRim: false
    showSheen: false
    idleColor: ValoraTheme.surfaceDeep
    idleBorderColor: highlighted || activeFocus ? ValoraTheme.accent : ValoraTheme.borderFaint

    function focusEditor(): void {
        const action = buttons.item?.primaryAction ?? buttons.item
        const target = action?.enabled && action.visible && action.activeFocusOnTab ? action : root
        target.forceActiveFocus(Qt.TabFocusReason)
    }

    GridLayout {
        id: body
        width: parent.width - 2 * root.inset
        anchors.centerIn: parent
        columns: root.stacked ? 1 : 2
        columnSpacing: 12
        rowSpacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 13
            Loader {
                active: root.artwork !== null || root.icon !== ""
                visible: active
                sourceComponent: root.artwork ?? symbol
                Component {
                    id: symbol
                    Rectangle {
                        implicitWidth: 40
                        implicitHeight: 40
                        radius: ValoraTheme.radius
                        color: ValoraTheme.accentSoft
                        ValoraIcon {
                            anchors.centerIn: parent
                            text: root.icon
                            iconSize: 22
                            color: ValoraTheme.accent
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                Text {
                    Layout.fillWidth: true
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: ValoraTheme.typeBody + 1
                    font.weight: Font.DemiBold
                    color: ValoraTheme.text
                    text: root.title
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                }
                Text {
                    Layout.fillWidth: true
                    visible: text !== ""
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: ValoraTheme.typeClock
                    color: ValoraTheme.textMuted
                    text: root.detail
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                }
            }
        }

        Loader {
            id: buttons
            active: root.actions !== null
            visible: active
            Layout.alignment: root.stacked ? Qt.AlignLeft : Qt.AlignRight
            Layout.maximumWidth: body.width
            sourceComponent: root.actions
        }
    }
}
