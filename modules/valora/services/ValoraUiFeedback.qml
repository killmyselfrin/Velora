pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Io

import qs.modules.valora.config

Singleton {
    id: root

    readonly property bool enabled: ValoraConfig.uiSounds && ValoraScenes.activePolicy?.soundPolicy !== "quiet"
    readonly property real volume: ValoraConfig.uiSoundVolume
    property bool ready: false
    property double lastPlayedAt: 0
    property double retryAt: 0
    readonly property bool available: enabled && volume > 0 && ValoraAudio.ready
    readonly property bool prepared: available && ready
    onAvailableChanged: {
        if (available) {
            retryAt = 0
            if (!ready && !generator.running) generator.running = true
        }
    }

    readonly property string soundDirectory: ValoraPaths.join(ValoraPaths.cacheDirectory, "sounds")

    function canPlay(): bool {
        if (!root.available || ValoraAudio.muted)
            return false
        const now = Date.now()
        if (now - root.lastPlayedAt < 28)
            return false
        root.lastPlayedAt = now
        return true
    }

    function soundFile(kind: string): string {
        switch (kind) {
        case "navigate":
            return ValoraPaths.join(root.soundDirectory, "ui-navigate.wav")
        case "confirm":
            return ValoraPaths.join(root.soundDirectory, "ui-confirm.wav")
        default:
            return ValoraPaths.join(root.soundDirectory, "ui-tap.wav")
        }
    }

    function play(kind: string): void {
        if (!root.canPlay()) return
        const effect = kind === "navigate" ? navigateSound : kind === "confirm" ? confirmSound : tapSound
        // Reuse Qt's decoded buffer for navigation. A missing cache or Qt
        // audio backend may fall back to the helper once, with bounded retries.
        if (effect.status === SoundEffect.Ready) {
            effect.play()
            return
        }
        if (externalPlayer.running || generator.running || effect.status === SoundEffect.Loading
                || Date.now() < root.retryAt) return
        externalPlayer.command = [
            "bash", ValoraPaths.join(ValoraPaths.scriptsPath, "play-ui-sound.sh"),
            root.soundDirectory, kind === "navigate" || kind === "confirm" ? kind : "tap",
            String(effect.volume)
        ]
        externalPlayer.running = true
    }

    SoundEffect {
        id: tapSound
        source: root.prepared ? ValoraPaths.fileUrl(root.soundFile("tap")) : ""
        volume: root.volume
    }

    SoundEffect {
        id: navigateSound
        source: root.prepared ? ValoraPaths.fileUrl(root.soundFile("navigate")) : ""
        volume: Math.max(0, root.volume * 0.86)
    }

    SoundEffect {
        id: confirmSound
        source: root.prepared ? ValoraPaths.fileUrl(root.soundFile("confirm")) : ""
        volume: Math.max(0, root.volume * 0.92)
    }

    Process {
        id: externalPlayer

        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0) {
                root.ready = true
                root.retryAt = 0
                return
            }
            if (root.retryAt === 0)
                console.warn("ValoraUiFeedback: audio unavailable, check valora doctor deps", exitCode)
            root.retryAt = Date.now() + 30000
        }
    }

    Process {
        id: generator
        command: [
            "python3",
            ValoraPaths.join(ValoraPaths.scriptsPath, "generate-ui-sounds.py"),
            root.soundDirectory
        ]

        onExited: (exitCode, exitStatus) => {
            root.ready = exitCode === 0
            if (!root.ready)
                console.warn("ValoraUiFeedback: startup sound preparation failed; playback helper will retry on demand")
        }
    }

    Component.onCompleted: if (root.available && !generator.running && !root.ready) generator.running = true
}
