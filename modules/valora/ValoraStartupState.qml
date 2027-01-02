pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

import qs.modules.valora.config
import qs.modules.valora.services

Singleton {
    id: root

    property bool ready: false
    property bool introVisible: false
    property bool introSeen: false
    property bool introEnabled: true
    property bool started: false

    readonly property string statePath: ValoraPaths.join(ValoraPaths.stateDirectory, "startup-v1.state")

    function parseState(value: string): void {
        const lines = String(value ?? "").split("\n")
        root.introSeen = lines.includes("intro-seen")
        root.introEnabled = !lines.includes("intro-disabled")
    }

    function tryStart(): void {
        if (!root.ready || root.started || !ValoraConfig.ready
                || !ValoraLocale.ready)
            return
        root.started = true
        if (ValoraState.screenLocked) {
            root.waitingForUnlock = true
            return
        }
        root.presentIntroOrContinue()
    }

    property bool waitingForUnlock: false

    function presentIntroOrContinue(): void {
        if (!root.ready || !root.started || ValoraState.screenLocked)
            return
        if (root.introEnabled && !root.introSeen
                && ValoraMotion.panelTransformEnabled) {
            root.introVisible = true
            return
        }
        root.finishIntro()
    }

    function finishIntro(): void {
        if (!root.started)
            return
        root.introVisible = false
        if (!root.introSeen) {
            root.introSeen = true
            root.persist()
        }
    }

    function persist(): void {
        if (!root.stateDirectoryReady)
            return
        const lines = []
        if (root.introSeen)
            lines.push("intro-seen")
        if (!root.introEnabled)
            lines.push("intro-disabled")
        stateFile.setText(lines.join("\n") + "\n")
    }

    function replayIntro(): void {
        if (!root.started || ValoraState.screenLocked)
            return
        root.introSeen = false
        root.persist()
        root.introVisible = true
    }

    function setIntroEnabled(enabled: bool): void {
        root.introEnabled = enabled
        root.persist()
        if (!enabled && root.introVisible)
            root.finishIntro()
    }

    property bool stateDirectoryReady: false

    function initialize(value: string, writable: bool): void {
        root.stateDirectoryReady = writable
        root.parseState(value)
        root.ready = true
        root.tryStart()
    }

    ValoraUserFile {
        id: stateFile
        location: root.statePath
        onLoaded: root.initialize(stateFile.text(), true)
        onUnavailable: root.initialize("", false)
        onLoadFailed: error => root.initialize("", error === FileViewError.FileNotFound)
    }

    Connections {
        target: ValoraConfig
        function onReadyChanged(): void { root.tryStart() }
    }
    Connections {
        target: ValoraLocale
        function onReadyChanged(): void { root.tryStart() }
    }
    Connections {
        target: ValoraState
        function onScreenLockedChanged(): void {
            if (ValoraState.screenLocked) {
                if (root.introVisible) {
                    root.introVisible = false
                    root.waitingForUnlock = true
                }
                return
            }
            if (root.waitingForUnlock) {
                root.waitingForUnlock = false
                if (!root.introSeen && root.introEnabled)
                    root.presentIntroOrContinue()
            }
        }
    }
}
