pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Hyprland
import qs.modules.valora.config

// The live overview and its Settings miniature must show the same page.
// Both are lazy. No second workspace model or window captures are needed.
QtObject {
    readonly property int activeWorkspaceId: Math.max(1, Hyprland.focusedMonitor?.activeWorkspace?.id ?? 1)
    readonly property int workspaceCount: Math.max(2, Math.min(12, ValoraConfig.overviewWorkspaceCount))
    readonly property int columns: Math.max(1, Math.min(ValoraConfig.overviewColumns, workspaceCount))
    readonly property int groupStart: Math.floor((activeWorkspaceId - 1) / workspaceCount) * workspaceCount + 1
    readonly property var workspaceIds: Array.from({ length: workspaceCount }, (_, index) => groupStart + index)
    readonly property var workspaceById: {
        const result = ({})
        for (const workspace of Hyprland.workspaces.values)
            result[String(workspace.id)] = workspace
        return result
    }

    function workspaceForId(workspaceId: int): var {
        return workspaceById[String(workspaceId)] ?? null
    }
}
