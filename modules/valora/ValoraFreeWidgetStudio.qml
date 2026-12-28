pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.modules.valora.config
import qs.modules.valora.services

// Optional free-layout editor. Geometry is normalized to the available
// monitor area; the desktop renderer uses the same placement model.
Item {
    id: root

    property real viewportHeight: 540
    property string outputName: ""
    property string chosenMonitor: ""
    property string chosenWidget: ""
    readonly property string monitorName: String(monitorScreen?.name ?? "")
    readonly property string wallpaper: ValoraConfig.wallpaperPathForScreen(monitorName) || ValoraPaths.defaultWallpaperPath
    readonly property bool shortView: viewportHeight < 380 && canEdit
    readonly property bool canEdit: monitorName !== "" && selectedWidgetId !== ""
    readonly property string selectedWidgetId: widgetChoices.find(item => item.id === chosenWidget)?.id
        ?? widgetChoices[0]?.id ?? ""

    readonly property var monitorScreen: Quickshell.screens.find(s => s.name === (root.chosenMonitor || root.outputName))
        ?? Quickshell.screens.find(s => s.name === root.outputName)
        ?? (Quickshell.screens.length > 0 ? Quickshell.screens[0] : null)
    readonly property int monitorWidth: Math.max(1, Math.round(root.monitorScreen?.width ?? 1920))
    readonly property int monitorHeight: Math.max(1, Math.round(root.monitorScreen?.height ?? 1080))
    readonly property bool compact: ValoraConfig.desktopWidgetsCompact || monitorWidth < 1280
    readonly property var initial: ValoraDesktopWidgetRegistry.initialLayout(monitorWidth, monitorHeight, ValoraConfig)
    readonly property var selectedDefinition: ValoraDesktopWidgetRegistry.definition(root.selectedWidgetId)
    readonly property var selectedPlacement: ValoraConfig.desktopWidgetPlacement(root.monitorName, root.selectedWidgetId, root.initial)
    readonly property var widgetChoices: ValoraDesktopWidgetRegistry.definitions()
        .filter(widget => ValoraConfig[widget.key])
        .map(widget => ({ id: widget.id, label: widget.title, icon: widget.icon }))
    // Ignore a disconnected output and cancel its drag. Never save a pending
    // gesture under the new screen's name.
    onMonitorScreenChanged: {
        if (root.chosenMonitor && root.monitorName !== root.chosenMonitor)
            root.chosenMonitor = ""
    }

    implicitHeight: contentColumn.implicitHeight
    focus: false

    // Clicking a widget focuses the preview. Arrow keys then move it in 1%
    // steps without requiring a pointer drag.
    Keys.onPressed: event => {
        if (!root.visible || !preview.activeFocus || !root.canEdit)
            return
        let dx = 0
        let dy = 0
        if (event.key === Qt.Key_Left)
            dx = -0.01
        else if (event.key === Qt.Key_Right)
            dx = 0.01
        else if (event.key === Qt.Key_Up)
            dy = -0.01
        else if (event.key === Qt.Key_Down)
            dy = 0.01
        else
            return
        root.nudgeSelected(dx, dy)
        event.accepted = true
    }

    function nudgeSelected(dx: real, dy: real): void {
        const p = root.selectedPlacement
        if (!p)
            return
        ValoraConfig.setDesktopWidgetPlacement(root.monitorName, root.selectedWidgetId,
            p.x + dx, p.y + dy, p.size, root.initial)
    }

    function resetSelected(): void {
        const p = root.initial[root.selectedWidgetId]
        if (p)
            ValoraConfig.setDesktopWidgetPlacement(root.monitorName, root.selectedWidgetId,
                p.x, p.y, p.size, root.initial)
    }

    function adjustSelectedSize(delta: real): void {
        if (!root.selectedPlacement)
            return
        const p = root.selectedPlacement
        ValoraConfig.setDesktopWidgetPlacement(root.monitorName, root.selectedWidgetId,
            p.x, p.y, Math.round((p.size + delta) * 100) / 100, root.initial)
    }

    Component {
        id: desktopAction
        ValoraSettingsAction {
            label: qsTr("Edit on desktop")
            icon: "open_in_new"
            enabled: root.canEdit && ValoraConfig.desktopWidgetsEnabled
            onTriggered: ValoraState.beginWidgetEditing(root.monitorName, root.selectedWidgetId)
        }
    }

    ColumnLayout {
        id: contentColumn
        width: parent.width
        spacing: 10

        ValoraSettingsSummary {
            id: summary
            visible: !root.shortView
            Layout.fillWidth: true
            icon: "dashboard_customize"
            title: qsTr("Free layout editor")
            detail: root.canEdit
                ? qsTr("Drag a widget or use the arrow keys. Drag its corner to resize.")
                : qsTr("Enable a widget in the library to place it here.")
            actions: root.shortView ? null : desktopAction
        }

        RowLayout {
            id: selectors
            Layout.fillWidth: true
            spacing: 8

            ValoraSettingsChoice {
                id: monitorSelector
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Accessible.name: qsTr("Display")
                model: Quickshell.screens.map(s => ({
                    id: s.name, label: s.name + "  ·  " + s.width + " × " + s.height, icon: "monitor" }))
                currentIndex: model.findIndex(s => s.id === root.monitorName)
                onActivated: index => root.chosenMonitor = model[index].id
            }

            Loader {
                active: root.shortView
                visible: active
                sourceComponent: desktopAction
            }
            ValoraSettingsAction {
                label: qsTr("Reset monitor")
                icon: "restart_alt"
                enabled: !!ValoraConfig.desktopWidgetFreeLayouts[root.monitorName]
                onTriggered: ValoraConfig.resetDesktopWidgetFreeLayout(root.monitorName)
            }
        }

        ValoraPreviewFrame {
            id: preview
            Layout.alignment: Qt.AlignHCenter
            readonly property real availableHeight: Math.max(165,
                root.viewportHeight - (summary.visible ? summary.implicitHeight + contentColumn.spacing : 0)
                - selectors.implicitHeight - tools.implicitHeight - 2 * contentColumn.spacing - 28)
            Layout.preferredWidth: Math.min(root.width, availableHeight * root.monitorWidth / root.monitorHeight)
            Layout.preferredHeight: width * root.monitorHeight / root.monitorWidth
            visible: root.canEdit
            wallpaper: ValoraWallpapers.isVideo(root.wallpaper)
                ? ValoraWallpapers.generatedVideoPosterUrl(root.wallpaper) : ValoraPaths.fileUrl(root.wallpaper)
            activeFocusOnTab: root.canEdit
            Accessible.role: Accessible.Grouping
            Accessible.name: root.selectedDefinition?.title ?? ""
            shade: 0.38

            // A static grid previews layout without starting a second media
            // player, visualizer, or any service subscriptions inside Settings.
            Repeater {
                model: 9
                delegate: Rectangle {
                    required property int index
                    x: (index + 1) * preview.width / 10
                    y: 0
                    width: 1
                    height: preview.height
                    color: ValoraTheme.borderFaint
                    opacity: 0.32
                }
            }

            Repeater {
                model: 5
                delegate: Rectangle {
                    required property int index
                    x: 0
                    y: (index + 1) * preview.height / 6
                    width: preview.width
                    height: 1
                    color: ValoraTheme.borderFaint
                    opacity: 0.32
                }
            }

            Repeater {
                model: ValoraDesktopWidgetRegistry.widgetIds

                delegate: ValoraWidgetSurface {
                    id: tile

                    required property var modelData
                    readonly property string widgetId: String(modelData)
                    readonly property var definition: ValoraDesktopWidgetRegistry.definition(widgetId)
                    readonly property var placement: ValoraConfig.desktopWidgetPlacement(root.monitorName, widgetId, root.initial)
                    readonly property bool enabledWidget: Boolean(ValoraConfig[definition?.key ?? ""])
                    readonly property real baseWidth: Math.max(40,
                        (definition?.freeWidth ?? 280) * preview.width / root.monitorWidth)
                    readonly property real baseHeight: Math.max(22,
                        ValoraDesktopWidgetRegistry.faceHeight(widgetId, root.compact) * preview.height / root.monitorHeight)
                    property bool editing: false
                    property string editingOutput: ""
                    onEnabledWidgetChanged: if (!enabledWidget) editing = false
                    Connections {
                        target: root
                        function onMonitorNameChanged() { tile.editing = false }
                    }
                    property real workingX: 0
                    property real workingY: 0
                    property real workingSize: 1
                    property real pressPointerX: 0
                    property real pressPointerY: 0
                    property real pressStartX: 0
                    property real pressStartY: 0
                    property real pressStartSize: 1

                    readonly property real shownSize: editing ? workingSize : (placement?.size ?? 1)
                    readonly property real totalScale: shownSize * ValoraConfig.desktopWidgetsScale
                    width: Math.max(1, Math.min(preview.width,
                        Math.min((root.monitorWidth - 32) / Math.max(0.01, totalScale),
                            definition?.freeWidth ?? 280) * preview.width / root.monitorWidth * totalScale))
                    height: Math.min(preview.height, baseHeight * totalScale)
                    readonly property real travelX: Math.max(0, preview.width - width)
                    readonly property real travelY: Math.max(0, preview.height - height)
                    x: editing ? workingX : (placement?.x ?? 0) * travelX
                    y: editing ? workingY : (placement?.y ?? 0) * travelY
                    z: root.selectedWidgetId === widgetId ? 2 : 1
                    visible: enabledWidget
                    faceStyle: ValoraConfig.desktopWidgetStyle(widgetId)
                    materialOpacity: ValoraConfig.desktopWidgetsOpacity
                    surfaceRadius: Math.min(ValoraTheme.radius, height / 3)
                    border.width: root.selectedWidgetId === widgetId ? (preview.activeFocus ? 3 : 2) : 1
                    border.color: root.selectedWidgetId === widgetId
                        ? ValoraTheme.accent : ValoraTheme.borderFaint

                    function beginInteraction(px, py): void {
                        root.chosenWidget = widgetId
                        editingOutput = root.monitorName
                        preview.forceActiveFocus(Qt.MouseFocusReason)
                        workingX = x
                        workingY = y
                        workingSize = shownSize
                        pressPointerX = px
                        pressPointerY = py
                        pressStartX = x
                        pressStartY = y
                        pressStartSize = workingSize
                        editing = true
                    }

                    function commitInteraction(): void {
                        if (!editing || !enabledWidget || editingOutput !== root.monitorName)
                            return
                        const normX = travelX > 0 ? Math.max(0, Math.min(1, workingX / travelX)) : 0
                        const normY = travelY > 0 ? Math.max(0, Math.min(1, workingY / travelY)) : 0
                        ValoraConfig.setDesktopWidgetPlacement(root.monitorName, widgetId,
                            normX, normY, workingSize, root.initial)
                        editing = false
                    }

                    ValoraIcon {
                        anchors.centerIn: parent
                        visible: tile.width < 140 && tile.width > 18 && tile.height > 15
                        text: tile.definition?.icon ?? "widgets"
                        iconSize: Math.min(20, tile.height - 4)
                        color: ValoraTheme.accent
                    }

                    RowLayout {
                        anchors {
                            fill: parent
                            margins: 5
                            rightMargin: resizeHandle.visible && tile.height < 50 ? 24 : 5
                        }
                        spacing: 6
                        visible: tile.height >= 20 && tile.width >= 140

                        ValoraIcon {
                            text: tile.definition?.icon ?? "widgets"
                            iconSize: 16
                            color: ValoraTheme.accent
                        }

                        Text {
                            Layout.fillWidth: true
                            text: tile.definition?.title ?? tile.widgetId
                            font.family: ValoraTheme.interfaceFont
                            font.pixelSize: ValoraTheme.typeLabel
                            font.weight: Font.DemiBold
                            color: ValoraTheme.text
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        preventStealing: true
                        cursorShape: Qt.SizeAllCursor
                        onPressed: mouse => {
                            const p = mapToItem(preview, mouse.x, mouse.y)
                            tile.beginInteraction(p.x, p.y)
                        }
                        onPositionChanged: mouse => {
                            if (!pressed || !tile.editing)
                                return
                            const p = mapToItem(preview, mouse.x, mouse.y)
                            tile.workingX = Math.max(0, Math.min(tile.travelX,
                                tile.pressStartX + p.x - tile.pressPointerX))
                            tile.workingY = Math.max(0, Math.min(tile.travelY,
                                tile.pressStartY + p.y - tile.pressPointerY))
                        }
                        onReleased: tile.commitInteraction()
                        onCanceled: tile.editing = false
                    }

                    Rectangle {
                        id: resizeHandle
                        visible: root.selectedWidgetId === tile.widgetId && tile.height > 21 && tile.width > 48
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 2
                        width: 17
                        height: 17
                        radius: 5
                        color: ValoraTheme.accent

                        ValoraIcon {
                            anchors.centerIn: parent
                            text: "open_in_full"
                            iconSize: 12
                            color: ValoraTheme.accentInk
                        }

                        MouseArea {
                            anchors.fill: parent
                            preventStealing: true
                            cursorShape: Qt.SizeFDiagCursor
                            onPressed: mouse => {
                                const p = mapToItem(preview, mouse.x, mouse.y)
                                tile.beginInteraction(p.x, p.y)
                            }
                            onPositionChanged: mouse => {
                                if (!pressed || !tile.editing)
                                    return
                                const p = mapToItem(preview, mouse.x, mouse.y)
                                const dx = (p.x - tile.pressPointerX) / (tile.baseWidth * ValoraConfig.desktopWidgetsScale)
                                const dy = (p.y - tile.pressPointerY) / (tile.baseHeight * ValoraConfig.desktopWidgetsScale)
                                const delta = Math.abs(dx) >= Math.abs(dy) ? dx : dy
                                tile.workingSize = Math.max(0.65, Math.min(1.4,
                                    tile.pressStartSize + delta))
                                tile.workingX = Math.min(tile.pressStartX, tile.travelX)
                                tile.workingY = Math.min(tile.pressStartY, tile.travelY)
                            }
                            onReleased: tile.commitInteraction()
                            onCanceled: tile.editing = false
                        }
                    }
                }
            }

        }

        GridLayout {
            id: tools
            visible: root.canEdit
            Layout.fillWidth: true
            columns: width < 445 ? 1 : 2
            columnSpacing: 10
            rowSpacing: 8

            ValoraSettingsChoice {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                model: root.widgetChoices
                Accessible.name: qsTr("Widget")
                currentIndex: model.findIndex(item => item.id === root.selectedWidgetId)
                onActivated: index => {
                    root.chosenWidget = model[index].id
                    preview.forceActiveFocus(Qt.OtherFocusReason)
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 7

                ValoraIconButton {
                    icon: "remove"
                    buttonSize: 34
                    iconSize: 16
                    enabled: (root.selectedPlacement?.size ?? 1) > 0.65
                    Accessible.name: qsTr("Reduce widget size")
                    onClicked: root.adjustSelectedSize(-0.05)
                }
                Text {
                    Layout.minimumWidth: 44
                    text: Math.round((root.selectedPlacement?.size ?? 1) * 100) + "%"
                    color: ValoraTheme.text
                    horizontalAlignment: Text.AlignHCenter
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: ValoraTheme.typeClock
                    font.weight: Font.DemiBold
                }
                ValoraIconButton {
                    icon: "add"
                    buttonSize: 34
                    iconSize: 16
                    enabled: (root.selectedPlacement?.size ?? 1) < 1.4
                    Accessible.name: qsTr("Increase widget size")
                    onClicked: root.adjustSelectedSize(0.05)
                }
                ValoraSettingsAction {
                    Layout.fillWidth: true
                    label: qsTr("Reset")
                    icon: "undo"
                    onTriggered: root.resetSelected()
                }
            }
        }
    }
}
