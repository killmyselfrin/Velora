pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.modules.valora.config

Item {
    id: root

    readonly property var composition: ValoraConfig.sanitizeDesktopWidgetComposition(ValoraConfig.desktopWidgetComposition)

    implicitHeight: studioColumn.implicitHeight

    function commit(next): void {
        ValoraConfig.editGroup({ desktopWidgetComposition: ValoraConfig.sanitizeDesktopWidgetComposition(next) })
    }

    function moveWithin(zone: string, index: int, delta: int): void {
        const source = root.composition[zone]?.slice() ?? []
        const target = index + delta
        if (index < 0 || index >= source.length || target < 0 || target >= source.length)
            return
        const item = source.splice(index, 1)[0]
        source.splice(target, 0, item)
        const next = {
            primary: root.composition.primary.slice(),
            secondary: root.composition.secondary.slice()
        }
        next[zone] = source
        root.commit(next)
        Qt.callLater(root.focusRow, zone, target)
    }

    function moveAcross(zone: string, index: int): void {
        const otherZone = zone === "primary" ? "secondary" : "primary"
        const source = root.composition[zone]?.slice() ?? []
        if (index < 0 || index >= source.length)
            return
        const destination = root.composition[otherZone]?.slice() ?? []
        const item = source.splice(index, 1)[0]
        destination.push(item)
        const next = {
            primary: root.composition.primary.slice(),
            secondary: root.composition.secondary.slice()
        }
        next[zone] = source
        next[otherZone] = destination
        root.commit(next)
        Qt.callLater(root.focusRow, otherZone, destination.length - 1)
    }

    function focusRow(zone: string, index: int): void {
        const card = zone === "primary" ? primary : secondary
        card.rowAt(index)?.forceActiveFocus(Qt.OtherFocusReason)
    }

    function resetLayout(): void {
        root.commit(ValoraConfig.defaultDesktopWidgetComposition())
    }

    ColumnLayout {
        id: studioColumn

        width: parent.width
        spacing: 10

        ValoraSettingsSummary {
            Layout.fillWidth: true
            title: qsTr("Widget Layout")
            detail: qsTr("Move widgets between groups or change their order. Hidden widgets keep their place.")
            icon: "view_agenda"
            actions: ValoraSettingsAction {
                label: qsTr("Reset")
                icon: "restart_alt"
                onTriggered: root.resetLayout()
            }
        }

        GridLayout {
            id: zones
            Layout.fillWidth: true
            columns: width < 618 ? 1 : 2
            columnSpacing: 10
            rowSpacing: 10

            ZoneCard {
                id: primary
                Layout.fillWidth: true
                zone: "primary"
                title: qsTr("Primary rail")
                icon: "view_agenda"
                items: root.composition.primary
            }

            ZoneCard {
                id: secondary
                Layout.fillWidth: true
                zone: "secondary"
                title: qsTr("Secondary rail")
                icon: "view_sidebar"
                items: root.composition.secondary
            }
        }
    }

    component ZoneCard: ValoraSurface {
        id: zoneCard

        required property string zone
        required property string title
        required property string icon
        required property var items

        function rowAt(index: int): var { return rows.itemAt(index) }

        Layout.alignment: Qt.AlignTop
        Layout.preferredWidth: 1
        Layout.minimumWidth: 0
        Layout.preferredHeight: zoneColumn.implicitHeight + 24
        surfaceRadius: ValoraTheme.radius
        raised: false
        showSheen: false
        border.color: ValoraTheme.borderFaint

        idleColor: ValoraTheme.surfaceDeep
        showInnerRim: false

        ColumnLayout {
            id: zoneColumn

            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: 12
                leftMargin: 15
            }
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                ValoraIcon {
                    text: zoneCard.icon
                    iconSize: 16
                    color: ValoraTheme.accent
                }

                Text {
                    Layout.fillWidth: true
                    text: zoneCard.title
                    color: ValoraTheme.text
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: ValoraTheme.typeLabel
                    font.weight: Font.DemiBold
                }

                ValoraSurface {
                    implicitWidth: countLabel.implicitWidth + 14
                    implicitHeight: 24
                    surfaceRadius: 8
                    raised: false
                    showSheen: false
                    border.color: ValoraTheme.borderFaint

                    Text {
                        id: countLabel
                        anchors.centerIn: parent
                        text: String(zoneCard.items.length)
                        color: ValoraTheme.textMuted
                        font.family: ValoraTheme.interfaceFont
                        font.pixelSize: ValoraTheme.typeLabel
                        font.weight: Font.DemiBold
                    }
                }
            }

            Text {
                visible: zoneCard.items.length === 0
                Layout.fillWidth: true
                text: qsTr("This rail is empty")
                color: ValoraTheme.textMuted
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeLabel
            }

            Repeater {
                id: rows
                model: zoneCard.items

                delegate: ValoraSurface {
                    id: widgetRow

                    required property var modelData
                    required property int index

                    readonly property string widgetId: String(modelData)
                    readonly property bool shown: !!definition && ValoraConfig[definition.key]
                    readonly property var definition: ValoraDesktopWidgetRegistry.definition(widgetId)

                    Layout.fillWidth: true
                    Layout.preferredHeight: 46
                    activeFocusOnTab: true
                    Accessible.role: Accessible.ListItem
                    Accessible.name: definition?.title ?? widgetId
                    Accessible.description: qsTr("Up and down to reorder, left and right to move between groups")
                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
                            event.accepted = true
                            root.moveWithin(zoneCard.zone, index, event.key === Qt.Key_Up ? -1 : 1)
                        } else if ((event.key === Qt.Key_Right && zoneCard.zone === "primary")
                                || (event.key === Qt.Key_Left && zoneCard.zone === "secondary")) {
                            event.accepted = true
                            root.moveAcross(zoneCard.zone, index)
                        }
                    }
                    surfaceRadius: ValoraTheme.radiusSmall
                    raised: false
                    showSheen: false
                    border.color: activeFocus ? ValoraTheme.accent : ValoraTheme.borderFaint

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 11
                        anchors.rightMargin: 6
                        spacing: 8

                        ValoraIcon {
                            text: widgetRow.shown ? (widgetRow.definition?.icon ?? "widgets") : "visibility_off"
                            iconSize: 16
                            color: widgetRow.shown ? ValoraTheme.accent : ValoraTheme.textMuted
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0

                            Text {
                                Layout.fillWidth: true
                                text: widgetRow.definition?.title ?? widgetRow.widgetId
                                color: ValoraTheme.text
                                font.family: ValoraTheme.interfaceFont
                                font.pixelSize: ValoraTheme.typeClock
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                text: widgetRow.shown ? (widgetRow.definition?.detail ?? "") : qsTr("Hidden")
                                color: ValoraTheme.textMuted
                                font.family: ValoraTheme.interfaceFont
                                font.pixelSize: ValoraTheme.typeLabel
                                elide: Text.ElideRight
                            }
                        }

                        ValoraIconButton {
                            enabled: widgetRow.index > 0
                            opacity: enabled ? 1 : 0.30
                            buttonSize: 29
                            iconSize: 13
                            icon: "arrow_upward"
                            Accessible.name: qsTr("Move %1 up").arg(widgetRow.definition?.title ?? "")
                            transparentIdle: true
                            showSheen: false
                            hoverScale: 1
                            pressedScale: 1
                            onClicked: root.moveWithin(zoneCard.zone, widgetRow.index, -1)
                        }

                        ValoraIconButton {
                            enabled: widgetRow.index < zoneCard.items.length - 1
                            opacity: enabled ? 1 : 0.30
                            buttonSize: 29
                            iconSize: 13
                            icon: "arrow_downward"
                            Accessible.name: qsTr("Move %1 down").arg(widgetRow.definition?.title ?? "")
                            transparentIdle: true
                            showSheen: false
                            hoverScale: 1
                            pressedScale: 1
                            onClicked: root.moveWithin(zoneCard.zone, widgetRow.index, 1)
                        }

                        ValoraIconButton {
                            buttonSize: 29
                            iconSize: 13
                            icon: zones.columns === 1 ? "swap_vert"
                                : zoneCard.zone === "primary" ? "arrow_forward" : "arrow_back"
                            Accessible.name: qsTr("Move %1 to the other column").arg(widgetRow.definition?.title ?? "")
                            transparentIdle: true
                            showSheen: false
                            hoverScale: 1
                            pressedScale: 1
                            onClicked: root.moveAcross(zoneCard.zone, widgetRow.index)
                        }
                    }
                }
            }
        }
    }
}
