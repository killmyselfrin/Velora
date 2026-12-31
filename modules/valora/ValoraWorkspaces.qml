pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland

import qs.modules.valora.config
import qs.modules.valora.services

Item {
    id: root

    property var screen: null
    property string orientation: "horizontal"
    property bool compactMode: false
    property bool minimalMode: false

    readonly property bool vertical: orientation === "vertical"
    readonly property bool indicatorMotionAllowed: ValoraMotion.transformMotionEnabled
        && !ValoraPerformance.gameModeActive && root.visible
    readonly property var monitor: root.screen ? Hyprland.monitorFor(root.screen) : Hyprland.focusedMonitor
    readonly property int activeWorkspaceId: Math.max(1, root.monitor?.activeWorkspace?.id ?? 1)
    readonly property int workspaceCount: Math.max(2, Math.min(10, ValoraConfig.barWorkspaceCount))
    readonly property string workspaceStyle: ValoraConfig.barWorkspaceStyle
    readonly property int groupStart: Math.floor((root.activeWorkspaceId - 1) / root.workspaceCount) * root.workspaceCount + 1
    // Narrow Bar layouts show the active workspace and its neighbors
    // rather than painting six desktops into a 90px clipped slot. The full
    // count and model remain available on normal screens and vertical bars.
    readonly property var workspaceIds: {
        const group = Array.from({ length: root.workspaceCount }, (_, index) => root.groupStart + index)
        if (root.vertical || (!root.compactMode && !root.minimalMode))
            return group
        if (root.minimalMode)
            return [root.activeWorkspaceId]
        const currentIndex = group.indexOf(root.activeWorkspaceId)
        const start = Math.max(0, Math.min(group.length - 3, currentIndex - 1))
        return group.slice(start, start + 3)
    }

    implicitWidth: workspaceGrid.implicitWidth
    implicitHeight: workspaceGrid.implicitHeight

    function workspaceForId(workspaceId: int): var {
        return Hyprland.workspaces.values.find(workspace => workspace.id === workspaceId) ?? null
    }

    function activateWorkspace(workspaceId: int): void {
        const workspace = root.workspaceForId(workspaceId)
        if (workspace) {
            workspace.activate()
            return
        }

        if (Hyprland.usingLua)
            Hyprland.dispatch(`hl.dsp.focus({ workspace = "${workspaceId}" })`)
        else
            Hyprland.dispatch("workspace " + workspaceId)
    }

    function moveRelative(delta: int): void {
        const offset = Math.max(0, Math.min(root.workspaceCount - 1, root.activeWorkspaceId - root.groupStart))
        const nextOffset = Math.max(0, Math.min(root.workspaceCount - 1, offset + delta))
        root.activateWorkspace(root.groupStart + nextOffset)
    }

    // Geometry belongs to one grid. The buttons and their pointer targets
    // survive group changes, including compact sliding windows.
    GridLayout {
        id: workspaceGrid
        anchors.centerIn: parent
        columns: root.vertical ? 1 : Math.max(1, root.workspaceIds.length)
        columnSpacing: Math.max(1, ValoraTheme.spacingTiny - 1)
        rowSpacing: columnSpacing

        Repeater {
            id: buttons
            model: root.workspaceIds.length
            delegate: WorkspaceButton {
                required property int index
                workspaceId: root.workspaceIds[index] ?? (root.groupStart + index)
                verticalMode: root.vertical
            }
        }
    }

    ValoraSelectionHighlight {
        id: indicator
        delegates: buttons
        currentIndex: root.workspaceIds.indexOf(root.activeWorkspaceId)
        readonly property bool minimal: root.workspaceStyle === "minimal"
        readonly property int length: minimal ? 12 : 20
        readonly property int thickness: minimal ? 3 : 10
        stretchAxis: root.vertical ? Qt.Vertical : Qt.Horizontal
        motionAllowed: root.indicatorMotionAllowed
        ink: selected?.urgent ? ValoraTheme.critical : ValoraTheme.accent
        destination: {
            if (!selected || root.workspaceStyle === "numbers")
                return Qt.rect(0, 0, 0, 0)
            const w = root.vertical ? thickness : length
            const h = root.vertical ? length : thickness
            return Qt.rect(strip.x + selected.x + (selected.width - w) / 2,
                strip.y + selected.y + (selected.height - h) / 2, w, h)
        }
    }

    component WorkspaceButton: ValoraSurface {
        id: workspaceButton

        required property int workspaceId
        property bool verticalMode: false

        readonly property var workspaceObject: root.workspaceForId(workspaceId)
        readonly property bool selected: root.activeWorkspaceId === workspaceId
        readonly property bool haloStyle: !verticalMode && ValoraConfig.barStylePreset === "halo"
        readonly property var windows: workspaceObject?.toplevels?.values ?? []
        readonly property bool occupied: windows.length > 0
        readonly property bool urgent: workspaceObject?.urgent ?? false
        // Reuse the compositor's existing model instead of polling hyprctl.
        // HyprlandToplevel exposes appId through its Wayland toplevel handle.
        readonly property var representativeWindow: windows.find(window => Boolean(window?.activated))
            ?? windows.find(window => String(window?.wayland?.appId ?? "").length > 0)
            ?? null
        readonly property string appId: String(representativeWindow?.wayland?.appId ?? "").trim()
        readonly property string workspaceName: String(workspaceObject?.name ?? "").trim()
        readonly property string displayName: workspaceName.length > 0
            && workspaceName !== String(workspaceId)
            ? workspaceName : qsTr("Workspace %1").arg(workspaceId)
        readonly property string appSummary: {
            const ids = []
            for (const window of windows) {
                const id = String(window?.wayland?.appId ?? "").trim()
                if (id.length > 0 && !ids.includes(id))
                    ids.push(id)
                if (ids.length >= 3)
                    break
            }
            return ids.join(", ")
        }

        implicitWidth: root.workspaceStyle === "minimal" ? 18 : (root.vertical ? 30 : root.workspaceStyle === "dots" ? 22 : 26)
        implicitHeight: root.workspaceStyle === "minimal" ? 22 : (root.workspaceStyle === "dots" && !root.vertical ? 34 : 26)
        Layout.alignment: Qt.AlignCenter
        Layout.preferredWidth: implicitWidth
        Layout.preferredHeight: implicitHeight
        surfaceRadius: haloStyle ? 13 : ValoraTheme.radiusSmall
        raised: false
        // Dots and dashes already carry the selection. Keep the whole
        // button clickable but reserve the surrounding tile for numbers.
        readonly property bool markerOnly: root.workspaceStyle !== "numbers"
        active: selected && !markerOnly
        // In Halo, desktops are round status dots, with a soft highlight
        // on the actual Hyprland active workspace (no synthetic state).
        idleColor: haloStyle
            ? Qt.rgba(ValoraTheme.textMuted.r, ValoraTheme.textMuted.g,
                ValoraTheme.textMuted.b, 0.12)
            : "transparent"
        activeColor: haloStyle
            ? Qt.rgba(ValoraTheme.accent.r, ValoraTheme.accent.g,
                ValoraTheme.accent.b, 0.27)
            : ValoraTheme.accentSoft
        hovered: workspaceMouse.containsMouse
        pressed: workspaceMouse.pressed
        interactive: true
        transparentIdle: markerOnly || (!haloStyle && !selected && !urgent)
        hoverScale: 1
        pressedScale: 1
        showSheen: false
        showInnerRim: active
        idleBorderColor: urgent ? ValoraTheme.critical : "transparent"
        hoverBorderColor: markerOnly ? "transparent" : urgent ? ValoraTheme.critical : ValoraTheme.borderStrong
        pressedBorderColor: urgent ? ValoraTheme.critical : ValoraTheme.borderStrong
        activeBorderColor: urgent ? ValoraTheme.critical : ValoraTheme.accentBorder

        Rectangle {
            visible: root.workspaceStyle === "numbers" && !workspaceButton.haloStyle
                && (workspaceButton.selected || workspaceButton.urgent)
            width: workspaceButton.verticalMode ? 2 : (workspaceButton.selected ? 10 : 6)
            height: workspaceButton.verticalMode ? (workspaceButton.selected ? 12 : 8) : 2
            radius: 1
            color: workspaceButton.urgent ? ValoraTheme.critical : ValoraTheme.accent
            opacity: 1

            anchors {
                left: workspaceButton.verticalMode ? parent.left : undefined
                leftMargin: workspaceButton.verticalMode ? 2 : 0
                verticalCenter: workspaceButton.verticalMode ? parent.verticalCenter : undefined
                horizontalCenter: workspaceButton.verticalMode ? undefined : parent.horizontalCenter
                bottom: workspaceButton.verticalMode ? undefined : parent.bottom
                bottomMargin: workspaceButton.verticalMode ? 0 : 2
            }
        }

        Row {
            visible: root.workspaceStyle === "numbers"
            anchors.centerIn: parent
            anchors.verticalCenterOffset: !workspaceButton.verticalMode && workspaceButton.occupied ? -1 : 0
            spacing: 2

            // Preserve the workspace number even when showing an app icon.
            Text {
                id: numberLabel
                text: workspaceButton.workspaceId
                color: workspaceButton.urgent ? ValoraTheme.critical
                    : workspaceButton.selected && workspaceButton.haloStyle
                        ? ValoraTheme.text
                        : workspaceButton.selected ? ValoraTheme.accent
                    : workspaceButton.occupied ? ValoraTheme.textMuted
                    : ValoraTheme.textFaint
                opacity: workspaceButton.selected || workspaceButton.urgent ? 1
                    : workspaceButton.occupied ? 0.86 : 0.62
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeLabel
                font.weight: workspaceButton.selected ? Font.DemiBold : Font.Medium

                Behavior on color {
                    id: numberChange
                    enabled: workspaceButton.canBlend(numberLabel.color, numberChange.targetValue)
                    ColorAnimation { duration: ValoraMotion.micro }
                }
                Behavior on opacity {
                    enabled: root.indicatorMotionAllowed
                    NumberAnimation { duration: ValoraMotion.micro }
                }
            }

            Loader {
                active: workspaceButton.visible && !workspaceButton.markerOnly
                    && numberLabel.implicitWidth + 16 <= workspaceButton.width && workspaceButton.appId.length > 0
                width: active ? 12 : 0
                height: active ? 12 : 0
                sourceComponent: ValoraAdaptiveIcon {
                    iconSource: workspaceButton.appId
                    iconSize: 12
                    fallbackColor: workspaceButton.selected
                        ? ValoraTheme.accent : ValoraTheme.textMuted
                }
            }
        }

        Rectangle {
            visible: root.workspaceStyle === "numbers"
                && workspaceButton.occupied && !workspaceButton.selected && !workspaceButton.urgent
            width: workspaceButton.verticalMode ? 3 : 4
            height: workspaceButton.verticalMode ? 3 : 2
            radius: 1
            color: ValoraTheme.textFaint
            opacity: 0.68

            anchors {
                horizontalCenter: workspaceButton.verticalMode ? undefined : parent.horizontalCenter
                bottom: workspaceButton.verticalMode ? undefined : parent.bottom
                bottomMargin: workspaceButton.verticalMode ? 0 : 3
                right: workspaceButton.verticalMode ? parent.right : undefined
                rightMargin: workspaceButton.verticalMode ? 4 : 0
                verticalCenter: workspaceButton.verticalMode ? parent.verticalCenter : undefined
            }
        }

        Rectangle {
            id: marker
            visible: root.workspaceStyle === "dots" || root.workspaceStyle === "minimal"
            anchors.centerIn: parent
            readonly property int length: root.workspaceStyle === "minimal" ? 7 : 10
            readonly property int thickness: root.workspaceStyle === "minimal" ? 3 : 10
            width: root.vertical ? thickness : length
            height: root.vertical ? length : thickness
            radius: Math.min(width, height) / 2
            color: workspaceButton.urgent ? ValoraTheme.critical
                : workspaceButton.occupied ? ValoraTheme.textMuted : ValoraTheme.textFaint
            opacity: workspaceButton.urgent || workspaceButton.hovered ? 1
                : workspaceButton.occupied ? 0.90 : 0.47

            Behavior on color {
                id: markerChange
                enabled: workspaceButton.canBlend(marker.color, markerChange.targetValue)
                ColorAnimation { duration: ValoraMotion.micro }
            }
            Behavior on opacity {
                enabled: root.indicatorMotionAllowed
                NumberAnimation { duration: ValoraMotion.micro }
            }
        }

        MouseArea {
            id: workspaceMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            Accessible.role: Accessible.Button
            Accessible.name: workspaceButton.displayName
            Accessible.selected: workspaceButton.selected
            Accessible.onPressAction: root.activateWorkspace(workspaceButton.workspaceId)
            Accessible.description: workspaceButton.appSummary.length > 0
                ? qsTr("Applications: %1").arg(workspaceButton.appSummary)
                : qsTr("Empty workspace")
            onClicked: root.activateWorkspace(workspaceButton.workspaceId)
            onWheel: wheel => {
                if (wheel.angleDelta.y === 0)
                    return
                root.moveRelative(wheel.angleDelta.y > 0 ? -1 : 1)
                wheel.accepted = true
            }
        }
    }
}
