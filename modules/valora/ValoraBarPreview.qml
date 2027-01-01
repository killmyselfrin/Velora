pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.modules.valora.config

ValoraPreviewFrame {
    id: root

    property string orientation: ValoraConfig.barVertical ? "vertical" : "horizontal"

    readonly property bool vertical: orientation === "vertical"
    property var previewLayout: null
    readonly property var sourceLayout: previewLayout ?? (vertical
        ? ValoraConfig.barVerticalModuleLayout
        : ValoraConfig.barModuleLayout)
    readonly property var layout: ValoraBarModuleRegistry.sanitizeLayoutForBar(
        sourceLayout, orientation, ValoraContext.privacyActive, ValoraConfig.contextIslandEnabled)

    implicitHeight: vertical ? 124 : 82
    readonly property int edgeGap: 6 + Math.round(ValoraConfig.barEdgeMargin * 0.34)
    alignment: vertical ? Image.AlignVCenter : ValoraConfig.barBottom ? Image.AlignBottom : Image.AlignTop
    shade: vertical ? 0.48 : ValoraConfig.barShowBackground ? 0.36 : 0.76

    ValoraBarFlow { id: wash; onScreen: false }

    Item {
        anchors.fill: parent
        anchors.margins: root.vertical ? 6 : root.edgeGap

        ValoraSurface {
            id: horizontalBar
            visible: !root.vertical
            anchors {
                left: parent.left
                right: parent.right
                top: !ValoraConfig.barBottom ? parent.top : undefined
                bottom: ValoraConfig.barBottom ? parent.bottom : undefined
                topMargin: 0
                bottomMargin: 0
            }
            height: Math.min(parent.height, ValoraConfig.barHeight + 4)
            surfaceRadius: Math.max(0, Math.min(ValoraConfig.barRadius, height / 2))
            materialOpacity: ValoraConfig.barOpacity
            raised: ValoraConfig.barShadow
            transparentIdle: !ValoraConfig.barShowBackground
                || !(ValoraConfig.barSurfaceStyle === "panel" || ["halo", "orbit"].includes(ValoraConfig.barStylePreset))
            showSheen: false
            border.color: "transparent"

            ValoraBarChromaticWash {
                flow: wash
                visible: wash.enabled && !horizontalBar.transparentIdle
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: ValoraConfig.barHorizontalPadding
                anchors.rightMargin: ValoraConfig.barHorizontalPadding
                spacing: Math.max(2, ValoraConfig.barModuleSpacing + 4)

                PreviewZone {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    items: root.layout.left ?? []
                    alignment: Qt.AlignLeft
                }

                PreviewZone {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    items: root.layout.center ?? []
                    alignment: Qt.AlignHCenter
                }

                PreviewZone {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    items: root.layout.right ?? []
                    alignment: Qt.AlignRight
                }
            }
        }

        // A compact rail at the actual edge and a readable legend. Giving
        // every glyph a full vertical slot made dense layouts overlap.
        ValoraSurface {
            id: verticalBar
            visible: root.vertical
            anchors.fill: parent
            surfaceRadius: ValoraTheme.radius
            idleColor: ValoraTheme.surfaceDeep
            showInnerRim: false
            showSheen: false
            border.color: ValoraTheme.borderFaint

            Rectangle {
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.margins: 8
                anchors.left: ValoraConfig.barRight ? undefined : parent.left
                anchors.right: ValoraConfig.barRight ? parent.right : undefined
                width: 18
                radius: Math.min(width / 2, ValoraConfig.barRadius)
                color: Qt.alpha(ValoraTheme.background, ValoraConfig.barOpacity)
                Repeater {
                    model: [root.layout.left, root.layout.center, root.layout.right]
                    delegate: Column {
                        required property int index
                        required property var modelData
                        x: 5
                        y: (parent.height - height) * index / 2
                        spacing: 2
                        Repeater {
                            model: Math.min(4, parent.modelData.length)
                            Rectangle {
                                width: 8
                                height: 5
                                radius: 2
                                color: ValoraTheme.accent
                            }
                        }
                    }
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: ValoraConfig.barRight ? 14 : 42
                anchors.rightMargin: ValoraConfig.barRight ? 42 : 14
                spacing: 0
                Repeater {
                    model: [
                        { name: qsTr("Top"), items: root.layout.left },
                        { name: qsTr("Middle"), items: root.layout.center },
                        { name: qsTr("Bottom"), items: root.layout.right }
                    ]
                    RowLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 8
                        Text {
                            Layout.preferredWidth: 96
                            text: parent.modelData.name
                            font.family: ValoraTheme.interfaceFont
                            font.pixelSize: 12
                            color: ValoraTheme.textMuted
                            elide: Text.ElideRight
                        }
                        PreviewZone {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            items: parent.modelData.items ?? []
                            alignment: ValoraConfig.barRight ? Qt.AlignRight : Qt.AlignLeft
                        }
                    }
                }
            }
        }
    }

    component PreviewZone: Item {
        id: zone

        required property var items
        property int alignment: Qt.AlignLeft

        Rectangle {
            anchors.centerIn: previewRow
            width: previewRow.width * previewRow.scale + 8
            height: previewRow.height * previewRow.scale + 6
            transform: Translate { x: (previewRow.width - width + 8) * (zone.alignment === Qt.AlignRight ? 0.5 : zone.alignment === Qt.AlignLeft ? -0.5 : 0) }
            radius: Math.min(ValoraConfig.barRadius, height / 2)
            color: Qt.alpha(ValoraTheme.surface, ValoraConfig.barOpacity)
            visible: !root.vertical && zone.items.length > 0 && ValoraConfig.barShowBackground
                && ValoraConfig.barSurfaceStyle !== "panel"
                && !["halo", "orbit"].includes(ValoraConfig.barStylePreset)
                && ValoraConfig.barGroupStyle === "pills"
            ValoraBarChromaticWash { flow: wash; visible: wash.enabled }
        }
        Row {
            id: previewRow
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: zone.alignment === Qt.AlignLeft ? parent.left : undefined
            anchors.right: zone.alignment === Qt.AlignRight ? parent.right : undefined
            anchors.horizontalCenter: zone.alignment === Qt.AlignHCenter ? parent.horizontalCenter : undefined
            transformOrigin: zone.alignment === Qt.AlignLeft ? Item.Left : zone.alignment === Qt.AlignRight ? Item.Right : Item.Center
            scale: Math.max(0, Math.min(1, (zone.width - 6) / Math.max(1, implicitWidth)))
            spacing: Math.min(10, ValoraConfig.barModuleSpacing)

            Repeater {
                model: zone.items

                delegate: ModuleGlyph {
                    required property var modelData
                    moduleId: String(modelData)
                    verticalPreview: root.vertical
                }
            }
        }
    }

    component ModuleGlyph: Item {
        id: glyph

        required property string moduleId
        property bool verticalPreview: false
        readonly property bool separator: moduleId === "separator"
        readonly property var definition: ValoraBarModuleRegistry.definition(moduleId)

        width: separator
            ? (verticalPreview ? 26 : (ValoraConfig.barDividerStyle === "space" ? Math.max(9, ValoraConfig.barDividerSpacing) : 9))
            : verticalPreview ? 30
            : moduleId === "workspaces"
                ? Math.min(174, Math.max(34, ValoraConfig.barWorkspaceCount * (ValoraConfig.barWorkspaceStyle === "minimal" ? 12 : 16) + 8))
            : moduleId === "clock"
                ? (clock.item?.implicitWidth ?? 60) * 0.82 + 14
            : moduleId === "context" ? 58
            : 30
        height: separator
            ? (verticalPreview ? (ValoraConfig.barDividerStyle === "space" ? Math.max(7, ValoraConfig.barDividerSpacing) : 7) : 26)
            : verticalPreview ? 30 : Math.min(48, ValoraConfig.barHeight - 8)

        Rectangle {
            visible: glyph.separator && ValoraConfig.barDividerStyle !== "space"
            anchors.centerIn: parent
            width: ValoraConfig.barDividerStyle === "dot"
                ? 5
                : glyph.verticalPreview ? 22 : 1
            height: ValoraConfig.barDividerStyle === "dot"
                ? 5
                : glyph.verticalPreview ? 1 : 22
            radius: Math.max(1, Math.min(width, height) / 2)
            color: ValoraTheme.borderStrong
            opacity: 0.66
        }

        ValoraSurface {
            visible: !glyph.separator
            anchors.fill: parent
            surfaceRadius: ValoraConfig.barGroupStyle === "segmented" ? 6 : 10
            raised: ValoraConfig.barGroupStyle === "separated" && ValoraConfig.barShadow
            transparentIdle: !ValoraConfig.barShowBackground || ["transparent", "pills"].includes(ValoraConfig.barGroupStyle)
            showSheen: false
            border.color: "transparent"
            idleColor: glyph.moduleId === "context" ? ValoraTheme.accentSoft : ValoraTheme.surfaceRaised
            materialOpacity: ValoraConfig.barOpacity

            ValoraBarChromaticWash {
                flow: wash
                visible: wash.enabled && !root.vertical && !parent.transparentIdle
            }

            ValoraIcon {
                visible: glyph.verticalPreview || (glyph.moduleId !== "workspaces" && glyph.moduleId !== "clock")
                anchors.centerIn: parent
                text: glyph.definition?.icon ?? "widgets"
                iconSize: 14
                fill: glyph.moduleId === "context" ? 1 : 0
                symbolWeight: glyph.moduleId === "context" ? 540 : 430
                color: glyph.moduleId === "context"
                    ? ValoraTheme.accent
                    : ValoraTheme.textMuted
            }

            Row {
                visible: !glyph.verticalPreview && glyph.moduleId === "workspaces"
                anchors.centerIn: parent
                spacing: ValoraConfig.barWorkspaceStyle === "minimal" ? 4 : 5

                Repeater {
                    model: Math.min(10, ValoraConfig.barWorkspaceCount)

                    delegate: Item {
                        required property int index
                        width: ValoraConfig.barWorkspaceStyle === "numbers" ? 11 : 8
                        height: 14

                        Text {
                            visible: ValoraConfig.barWorkspaceStyle === "numbers"
                            anchors.centerIn: parent
                            text: String(parent.index + 1)
                            color: parent.index === 0 ? ValoraTheme.accent : ValoraTheme.textFaint
                            font.pixelSize: 11
                            font.weight: parent.index === 0 ? Font.DemiBold : Font.Medium
                        }

                        Rectangle {
                            visible: ValoraConfig.barWorkspaceStyle !== "numbers"
                            anchors.centerIn: parent
                            width: parent.index === 0
                                ? (ValoraConfig.barWorkspaceStyle === "minimal" ? 9 : 7)
                                : 4
                            height: ValoraConfig.barWorkspaceStyle === "minimal" ? 2 : 4
                            radius: height / 2
                            color: parent.index === 0 ? ValoraTheme.accent : ValoraTheme.textFaint
                        }
                    }
                }
            }

            Loader {
                id: clock
                anchors.centerIn: parent
                active: !glyph.verticalPreview && glyph.moduleId === "clock"
                scale: 0.82
                sourceComponent: ValoraClock {
                    active: visible
                    showDate: ValoraConfig.barShowDate
                }
            }
        }
    }
}
