pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

import qs.modules.valora.config
import qs.modules.valora.services

// The selection is local to one logical output. The compositor gets global
// coordinates only after the user commits. No pixels are read while choosing.
Scope {
    id: root

    property bool selecting: false
    property bool video: false
    property bool sound: false
    property bool saveCopy: false
    property string ticket: ""
    property string keyboardOutput: ""
    property string output: ""
    property string geometry: ""
    readonly property bool blocked: ValoraState.screenLocked || ValoraState.authenticating
    readonly property bool busy: root.selecting || root.ticket.length > 0 || busyReset.running

    Binding { target: ValoraUpdater; property: "captureSelecting"; value: root.busy }

    function prepareCapture(preserveShell: bool): void {
        if (!preserveShell)
            ValoraState.closePrimarySurfaces("")
        ValoraState.regionSelectorOpen = false
    }

    function finishScreenshot(): void {
        captureFailsafe.stop()
        root.ticket = ""
        ValoraFocusGrab.resumeDismiss()
    }

    function cancel(): void {
        if (!root.selecting) return
        settle.stop()
        root.selecting = false
        root.finishScreenshot()
    }

    function runBackend(scriptName: string): void {
        if (root.busy || root.blocked) return
        root.prepareCapture(false)
        Quickshell.execDetached(["bash", Quickshell.shellPath("scripts/" + scriptName)])
        busyReset.restart()
    }

    function choose(video: bool, sound: bool): void {
        if (root.blocked || settle.running || !Quickshell.screens.length) return
        if (!root.selecting) {
            if (root.busy) return
            root.keyboardOutput = Hyprland.focusedMonitor?.name ?? Quickshell.screens[0].name
            ValoraNotifications.dismissFeedback()
            ValoraFocusGrab.suppressDismiss()
            root.prepareCapture(true)
        }
        root.video = video
        root.sound = video && sound
        if (video) root.prepareCapture(false)
        root.selecting = true
    }

    function screenshot(): void {
        root.choose(false, false)
    }

    function search(): void { root.runBackend("region-search.sh") }
    function ocr(): void { root.runBackend("region-ocr.sh") }

    function record(sound: bool): void {
        if (ValoraRecorder.busy) {
            ValoraRecorder.stop()
            return
        }
        ValoraRecorder.startRegion(sound)
    }

    function commit(output: string, geometry: string): void {
        if (!root.selecting || root.blocked || settle.running || !output.length) return
        root.output = output
        root.geometry = geometry
        // Render the layer completely transparent before unmapping it. The
        // compositor can otherwise animate the last frame into the capture.
        settle.start()
    }

    function capture(): void {
        if (root.blocked || !Quickshell.screens.some(s => s.name === root.output)) {
            root.cancel()
            return
        }
        root.selecting = false
        if (root.video) {
            ValoraFocusGrab.resumeDismiss()
            ValoraRecorder.startSelected(root.output, root.geometry, root.sound)
            return
        }

        root.saveCopy = ValoraConfig.captureSave
        root.ticket = String(Date.now())
        captureFailsafe.restart()
        // wl-copy must outlive the selector. Report completion to this exact
        // config, even when running from a checkout or with a custom name.
        Quickshell.execDetached([
            "bash", "-c",
            'config="$1"; ticket="$2"; shift 2; bash "$@"; code=$?; '
                + 'qs -p "$config" ipc call region captureFinished "$ticket" "$code" >/dev/null 2>&1',
            "valora-capture", Quickshell.shellPath("shell.qml"), root.ticket,
            Quickshell.shellPath("scripts/screenshot.sh"), root.saveCopy ? "save" : "clipboard",
            root.geometry.length ? "--region" : "--output", root.geometry || root.output
        ])
    }

    function result(ticket: string, code: int): void {
        if (!root.ticket.length || ticket !== root.ticket) return
        root.finishScreenshot()
        if (root.blocked) return
        if (!code) {
            if (ValoraConfig.captureNotification)
                ValoraNotifications.transientMessage(qsTr("Screenshot copied"),
                    root.saveCopy ? qsTr("PNG saved to Screenshots") : qsTr("Paste the image with Ctrl+V"))
            return
        }
        const reason = code === 3 ? qsTr("Install grim to take screenshots.")
            : code === 4 || code === 7 ? qsTr("Clipboard unavailable. Check wl-clipboard.")
            : code === 5 ? qsTr("Could not write the PNG file.")
            : qsTr("Could not capture the selected display.")
        ValoraNotifications.transientMessage(code === 7 ? qsTr("Screenshot saved") : qsTr("Screenshot failed"), reason)
    }

    onBlockedChanged: if (root.blocked) root.cancel()

    Connections {
        target: Quickshell
        function onScreensChanged(): void { root.cancel() }
    }

    Connections {
        target: ValoraRecorder
        function onSelectionRequested(sound: bool): void { root.choose(true, sound) }
    }

    Variants {
        model: root.selecting ? Quickshell.screens : []
        PanelWindow {
            id: layer
            required property ShellScreen modelData
            screen: modelData
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            exclusiveZone: 0
            WlrLayershell.namespace: "quickshell:valora-capture"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            anchors { top: true; bottom: true; left: true; right: true }

            ValoraCaptureOverlay {
                anchors.fill: parent
                visible: !settle.running && !root.blocked
                video: root.video
                sound: root.sound
                canRecord: !ValoraRecorder.busy
                onEntered: root.keyboardOutput = layer.modelData.name
                onModeRequested: video => root.choose(video, false)
                onSoundRequested: root.sound = !root.sound
                onCancelled: root.cancel()
                onFullRequested: keyboard => root.commit(keyboard ? root.keyboardOutput : layer.modelData.name, "")
                onRegionRequested: (x, y, w, h) => {
                    const screen = layer.modelData
                    root.commit(screen.name, (screen.x + x) + "," + (screen.y + y) + " " + w + "x" + h)
                }
            }
        }
    }

    Timer { id: settle; interval: 110; onTriggered: root.capture() }
    Timer { id: busyReset; interval: 500 }
    Timer { id: captureFailsafe; interval: 15000; onTriggered: root.result(root.ticket, -1) }

    Connections {
        target: ValoraState
        function onRegionSelectorOpenChanged(): void {
            if (ValoraState.regionSelectorOpen) {
                ValoraState.regionSelectorOpen = false
                root.screenshot()
            }
        }
    }

    IpcHandler {
        target: "region"
        function screenshot(): void { root.screenshot() }
        function search(): void { root.search() }
        function ocr(): void { root.ocr() }
        function record(): void { root.record(false) }
        function recordWithSound(): void { root.record(true) }
        function captureFinished(ticket: string, code: int): void { root.result(ticket, code) }
    }

    CompositorGlobalShortcut {
        name: "regionScreenshot"
        description: "Copy a selection or display"
        onPressed: root.screenshot()
    }

    CompositorGlobalShortcut {
        name: "regionSearch"
        description: "Capture a selected region for image search"
        onPressed: root.search()
    }

    CompositorGlobalShortcut {
        name: "regionOcr"
        description: "Recognize text in the selected region"
        onPressed: root.ocr()
    }

    CompositorGlobalShortcut {
        name: "regionRecord"
        description: "Record an area or display, or stop recording"
        onPressed: root.record(false)
    }

    CompositorGlobalShortcut {
        name: "regionRecordWithSound"
        description: "Record with system audio or stop recording"
        onPressed: root.record(true)
    }

    Component.onDestruction: ValoraFocusGrab.resumeDismiss()
}
