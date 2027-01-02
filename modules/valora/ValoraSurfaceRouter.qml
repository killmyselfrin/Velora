import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

import qs.modules.valora.config
import qs.modules.valora.services

// Resident control plane for shell surfaces whose presentation is loaded on
// demand. IPC, compositor shortcuts and cross-lifetime transaction handoffs
// live here so a closed surface never needs to remain instantiated merely to
// open itself again.
Scope {
    id: root

    function startScreenTranslation(): void {
        if (!ValoraScreenTranslation.start())
            return
        ValoraState.setPrimaryOpen("screenTranslator", false)
    }

    // Quickshell 0.3.x does not update monitor.lastIpcObject on
    // activespecial events. Bars, launcher and frame use that snapshot to
    // distinguish fullscreen from an open special workspace. Refresh it once
    // per event burst, independently of output count and bar orientation.
    // The compositor sends both legacy and v2 names for the same transition.
    Connections {
        target: Hyprland
        function onRawEvent(event): void {
            if ((event.name === "activespecial" || event.name === "activespecialv2")
                    && !specialWorkspaceRefresh.running)
                specialWorkspaceRefresh.start()
        }
    }

    Timer {
        id: specialWorkspaceRefresh
        interval: 25
        repeat: false
        onTriggered: Hyprland.refreshMonitors()
    }

    // The two bar loaders overlap during orientation changes. Keep one
    // resident owner for their shared IPC target and compositor shortcut.
    IpcHandler {
        target: "bar"

        function toggle(): void { ValoraState.barOpen = !ValoraState.barOpen }
        function open(): void { ValoraState.barOpen = true }
        function close(): void { ValoraState.barOpen = false }
        function mode(): string { return ValoraConfig.barVertical ? "vertical" : "horizontal" }
    }

    IpcHandler {
        target: "valoraLauncher"

        function toggle(): void { ValoraState.togglePrimary("launcher") }
        function open(): void { ValoraState.setPrimaryOpen("launcher", true) }
        function close(): void { ValoraState.setPrimaryOpen("launcher", false) }
    }

    IpcHandler {
        target: "search"

        function toggle(): void { ValoraState.togglePrimary("overview") }
        function workspacesToggle(): void { ValoraState.togglePrimary("overview") }
        function close(): void { ValoraState.setPrimaryOpen("overview", false) }
        function open(): void { ValoraState.setPrimaryOpen("overview", true) }
        function clipboardToggle(): void { ValoraState.openClipboardSearch() }
    }

    IpcHandler {
        target: "taskManager"

        function toggle(): void { ValoraState.togglePrimary("taskManager") }
        function open(): void { ValoraState.setPrimaryOpen("taskManager", true) }
        function close(): void { ValoraState.setPrimaryOpen("taskManager", false) }
        function refresh(): void { ValoraProcesses.refresh() }
    }

    IpcHandler {
        target: "sidebarRight"

        function toggle(): void { ValoraState.togglePrimary("controlCenter") }
        function open(): void { ValoraState.setPrimaryOpen("controlCenter", true) }
        function close(): void { ValoraState.setPrimaryOpen("controlCenter", false) }
    }

    IpcHandler {
        target: "language"

        function open(): void {
            if (!ValoraStartupState.introVisible && !ValoraState.screenLocked && !ValoraState.authenticating)
                ValoraSettingsRouter.request("language", "")
        }
        function close(): void {
            if (ValoraState.settingsOpen && ValoraSettingsRouter.requestedPageKey === "language")
                ValoraState.setPrimaryOpen("settings", false)
        }
        function current(): string { return ValoraLocale.language }
        function set(code: string): void { ValoraLocale.setLanguage(code) }
    }

    IpcHandler {
        target: "settings"

        function toggle(): void { ValoraState.togglePrimary("settings") }
        function open(): void { ValoraState.setPrimaryOpen("settings", true) }
        function close(): void { ValoraState.setPrimaryOpen("settings", false) }
        function status(): string { return ValoraState.settingsOpen ? "open" : "closed" }
        function page(page: string): void { ValoraSettingsRouter.request(page, "") }
    }

    // Keep the existing CLI working on a cold start. Displays shares the
    // Settings loader, focus grab, monitor placement and dismissal policy.
    readonly property bool displaysVisible: ValoraState.settingsOpen
        && ValoraSettingsRouter.requestedPageKey === "displays"
    onDisplaysVisibleChanged: {
        if (!root.displaysVisible && ValoraMonitorManager.pending)
            ValoraMonitorManager.revertTemporary()
    }

    IpcHandler {
        target: "displays"
        function open(): void { ValoraSettingsRouter.request("displays", "") }
        function close(): void {
            if (root.displaysVisible) ValoraState.setPrimaryOpen("settings", false)
        }
        function refresh(): void { ValoraMonitorManager.refresh() }
        function status(): string { return root.displaysVisible ? "open" : "closed" }
    }

    IpcHandler {
        target: "screenTranslator"

        function translate(): void { root.startScreenTranslation() }
        function open(): void { ValoraState.setPrimaryOpen("screenTranslator", true) }
        function close(): void { ValoraState.setPrimaryOpen("screenTranslator", false) }
    }

    Connections {
        target: ValoraScreenTranslation

        function onTranslationFinished(): void {
            ValoraState.setPrimaryOpen("screenTranslator", true)
        }
    }

    // One hold per seat, even when both Super keys are down. A change of
    // orientation or output must not restart the delay or lose the release.
    readonly property bool superHeld: (leftSuper.pressed || rightSuper.pressed)
        && ValoraConfig.barShowOnSuper && !ValoraState.screenLocked && !ValoraState.authenticating
    onSuperHeldChanged: {
        if (root.superHeld) {
            revealDelay.restart()
        } else {
            revealDelay.stop()
            ValoraState.superDown = false
        }
    }

    Timer {
        id: revealDelay
        interval: ValoraConfig.barShowOnSuperDelay
        onTriggered: ValoraState.superDown = root.superHeld
    }

    CompositorGlobalShortcut {
        id: leftSuper
        name: "barRevealLeft"
        description: "Reveal the bar while holding left Super"
    }

    CompositorGlobalShortcut {
        id: rightSuper
        name: "barRevealRight"
        description: "Reveal the bar while holding right Super"
    }

    CompositorGlobalShortcut {
        name: "barToggle"
        description: "Toggles the Valora bar"
        onPressed: ValoraState.barOpen = !ValoraState.barOpen
    }

    CompositorGlobalShortcut {
        name: "valoraLauncherToggle"
        description: "Toggles the Valora launcher"
        onPressed: ValoraState.togglePrimary("launcher")
    }

    CompositorGlobalShortcut {
        name: "overviewWorkspacesClose"
        description: "Close Valora workspace overview"
        onPressed: ValoraState.setPrimaryOpen("overview", false)
    }

    CompositorGlobalShortcut {
        name: "overviewWorkspacesToggle"
        description: "Toggle Valora workspace overview"
        onPressed: ValoraState.togglePrimary("overview")
    }

    CompositorGlobalShortcut {
        name: "overviewClipboardToggle"
        description: "Open clipboard search in Valora launcher"
        onPressed: ValoraState.openClipboardSearch()
    }

    CompositorGlobalShortcut {
        name: "taskManagerToggle"
        description: "Toggle the Valora Task Manager"
        onPressed: ValoraState.togglePrimary("taskManager")
    }

    CompositorGlobalShortcut {
        name: "sidebarRightToggle"
        description: "Toggles Valora control center"
        onPressed: ValoraState.togglePrimary("controlCenter")
    }

    CompositorGlobalShortcut {
        name: "settingsToggle"
        description: "Toggles Valora settings"
        onPressed: ValoraState.togglePrimary("settings")
    }

    CompositorGlobalShortcut {
        name: "screenTranslate"
        description: "Select a region and translate its text with Valora"
        onPressed: root.startScreenTranslation()
    }
}
