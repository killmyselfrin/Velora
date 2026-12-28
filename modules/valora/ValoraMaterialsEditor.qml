pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.modules.valora.config
import qs.modules.valora.services

Flickable {
    id: root

    property string outputName: ""
    property string wallpaperPreviewUrl: ""
    property string target: ""
    readonly property string material: ValoraTheme.material
    readonly property var finishes: [
        { id: "off", title: qsTr("Solid"), icon: "rectangle" },
        { id: "blur", title: qsTr("Frosted"), icon: "blur_on" },
        { id: "clear", title: qsTr("Liquid glass"), icon: "water_drop" },
        { id: "satin", title: qsTr("Satin"), icon: "waves" },
        { id: "grain", title: qsTr("Sand"), icon: "grain" },
        { id: "prism", title: qsTr("Prism"), icon: "change_history" }
    ]
    readonly property var current: finishes.find(f => f.id === material) ?? finishes[0]
    readonly property bool textured: ["satin", "grain"].includes(material)
    readonly property var rows: ValoraSettingsPageRegistry.materialRows.filter(row => applicable(row.key))
    readonly property bool paused: ValoraMotion.conserving || ValoraPerformance.gameModeActive
    contentWidth: width
    contentHeight: content.implicitHeight + 28
    boundsBehavior: Flickable.StopAtBounds
    clip: true
    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

    function applicable(key: string): bool {
        if (key === "glassOpacity") return true
        if (key === "glassGrain") return root.textured
        if (key === "glassBlur" || key === "glassTint") return root.material !== "off"
        return root.material !== "off" && root.material !== "blur"
    }

    function goTo(key: string): void {
        root.target = key.startsWith("glass") ? key : ""
        Qt.callLater(() => {
            const index = root.rows.findIndex(row => row.key === root.target)
            const item = index < 0 ? null : editors.itemAt(index)
            root.contentY = item ? Math.max(0, Math.min(root.contentHeight - root.height,
                item.mapToItem(content, 0, 0).y - 10)) : 0
            if (item) item.forceActiveFocus()
            else buttons.itemAt(root.finishes.indexOf(root.current))?.forceActiveFocus()
        })
    }

    function chooseMaterial(mode: string): void {
        if (!["off", "blur", "clear", "satin", "grain", "prism"].includes(mode)) return
        ValoraConfig.style = ValoraConfig.sanitizeStyle(Object.assign({}, ValoraConfig.style, {
            frostedWallpaper: mode !== "off",
            liquidGlass: mode !== "off" && mode !== "blur",
            glassFinish: ["satin", "grain", "prism"].includes(mode) ? mode : "clear"
        }))
    }

    function resetMaterial(): void {
        const defaults = ValoraConfig.defaultStyle()
        const next = Object.assign({}, ValoraConfig.style)
        for (const key of ["frostedWallpaper", "liquidGlass", "glassFinish", "glassOpacity",
                           "glassBlur", "glassDepth", "glassGloss", "glassTint", "glassGrain"])
            next[key] = defaults[key]
        ValoraConfig.style = ValoraConfig.sanitizeStyle(next)
    }

    ColumnLayout {
        id: content
        width: ValoraTheme.settingsWidth(root.width)
        x: (root.width - width) / 2
        y: 10
        spacing: ValoraTheme.spacing

        Rectangle {
            id: stage
            Layout.fillWidth: true
            Layout.preferredHeight: root.height < 330 ? 92 : 134
            color: ValoraTheme.surfaceDeep
            radius: ValoraTheme.radiusLarge

            Image {
                anchors.fill: parent
                source: root.wallpaperPreviewUrl
                sourceSize.width: 800
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                retainWhileLoading: true
            }
            // One sample uses the same shader, crop and pixel coordinates as Settings.
            // Retire its texture as soon as the sample scrolls out of the viewport.
            Rectangle {
                id: sample
                anchors.centerIn: parent
                width: Math.min(stage.width - 26, Math.max(190, stage.width * 0.53))
                height: stage.height - 30
                radius: ValoraTheme.radiusLarge
                color: lens.item?.ready ? "transparent" : ValoraTheme.surface
                Loader {
                    id: lens
                    anchors.fill: parent
                    active: root.visible && root.contentY < stage.height + content.y
                        && root.material !== "off" && !root.paused
                    sourceComponent: ValoraGlassBackdrop {
                        outputName: root.outputName
                        viewport: Qt.size(stage.width, stage.height)
                        offset: Qt.point(sample.x, sample.y)
                        paneRadius: sample.radius
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    color: Qt.alpha(ValoraTheme.background, lens.item?.ready ? 0.34 : 0.04)
                    radius: sample.radius
                    border.color: ValoraTheme.highlight
                }
                RowLayout {
                    anchors.centerIn: parent
                    width: Math.min(implicitWidth, sample.width - 22)
                    spacing: 10
                    ValoraIcon {
                        text: root.current.icon
                        iconSize: 24
                        color: ValoraTheme.text
                    }
                    Text {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: root.current.title
                        font.family: ValoraTheme.interfaceFont
                        font.pixelSize: ValoraTheme.typeTitle
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                        color: ValoraTheme.text
                    }
                }
            }
        }

        GridLayout {
            id: matrix
            Layout.fillWidth: true
            columns: width < 368 ? 2 : width < 890 ? 3 : 6
            columnSpacing: 6
            rowSpacing: 6
            uniformCellWidths: true
            Repeater {
                id: buttons
                model: root.finishes
                delegate: ValoraSettingsAction {
                    required property var modelData
                    required property int index
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    label: modelData.title
                    icon: width >= 152 ? modelData.icon : ""
                    emphasized: root.material === modelData.id
                    Accessible.role: Accessible.RadioButton
                    Accessible.checked: emphasized
                    KeyNavigation.right: buttons.itemAt(index + 1)
                    KeyNavigation.left: buttons.itemAt(index - 1)
                    KeyNavigation.up: buttons.itemAt(index - matrix.columns)
                    KeyNavigation.down: buttons.itemAt(index + matrix.columns)
                    onTriggered: {
                        root.chooseMaterial(modelData.id)
                        if (root.target !== "" && root.applicable(root.target)) root.goTo(root.target)
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Text {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: root.paused ? qsTr("Effects are paused to save power.")
                    : root.target && !root.applicable(root.target)
                    ? root.target === "glassGrain" ? qsTr("Select Satin or Sand to adjust texture.")
                        : qsTr("Choose a glass finish to adjust this setting.")
                    : qsTr("Window material")
                wrapMode: Text.Wrap
                color: ValoraTheme.text
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeBody
                font.weight: Font.Medium
            }
            ValoraSettingsAction {
                dense: true
                icon: "restart_alt"
                label: qsTr("Reset")
                onTriggered: {
                    root.target = ""
                    root.resetMaterial()
                }
            }
        }
        ValoraSurface {
            Layout.fillWidth: true
            implicitHeight: form.implicitHeight
            surfaceRadius: ValoraTheme.radiusLarge
            idleColor: ValoraTheme.surfaceDeep
            Column {
                id: form
                width: parent.width
                Repeater {
                    id: editors
                    model: root.rows
                    delegate: ValoraSettingsControlRow {
                        required property int index
                        required property var modelData
                        width: form.width
                        entry: modelData
                        highlighted: root.target === entry.key
                        lastRow: index === root.rows.length - 1
                    }
                }
            }
        }
    }
}
