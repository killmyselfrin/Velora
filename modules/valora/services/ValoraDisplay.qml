pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import "Brightness.js" as Brightness
import Quickshell
import Quickshell.Io
import qs.modules.valora.config

Singleton {
    id: root

    signal brightnessChanged()

    readonly property int gammaLowerLimit: 25
    property int gamma: 100
    property bool temperatureActive: false
    property var ddcMonitors: []

    readonly property int colorTemperature: ValoraConfig.colorTemperature
    property list<BrightnessMonitor> monitors: []
    readonly property bool nightLightAvailable: ValoraTools.has("hyprsunset")
    property bool detectAgain: false

    // A monitor owns its two helper processes. Keep surviving monitor objects
    // stable and retire the others, including on repeated dock/undock cycles.
    function syncOutputs(): void {
        const previous = Array.from(root.monitors)
        const next = Quickshell.screens.map(screen => previous.find(item => item.screen === screen)
            ?? monitorComponent.createObject(root, { screen: screen }))
        root.monitors = next
        for (const old of previous) {
            if (!next.includes(old))
                old.destroy()
        }
        if (ValoraTools.ready)
            rescan.restart()
    }

    Connections {
        target: Quickshell
        function onScreensChanged(): void { root.syncOutputs() }
    }

    Connections {
        target: ValoraTools
        function onSnapshotChanged(): void { root.load() }
    }

    Timer {
        id: rescan
        interval: 180
        onTriggered: root.detectDisplays()
    }

    function getMonitorForScreen(screen: ShellScreen): var {
        return root.monitors.find(monitor => monitor.screen === screen) ?? null
    }

    function load(): void {
        if (!ValoraTools.ready) return
        rescan.restart()
        if (root.nightLightAvailable) root.fetchTemperatureState()
        else root.temperatureActive = false
    }

    function detectDisplays(): void {
        if (ddcDetect.running || root.monitors.some(m => m.initProcess.running)) {
            root.detectAgain = true
            return
        }
        root.detectAgain = false
        root.ddcMonitors = []
        if (ValoraTools.has("ddcutil") && root.monitors.some(m => !Brightness.internalPanel(m.name)))
            ddcDetect.exec(["ddcutil", "detect", "--brief"])
        else
            root.initializeMonitor(0)
    }

    function initializeMonitor(index: int): void {
        if (root.detectAgain) {
            rescan.restart()
            return
        }
        if (index < 0 || index >= root.monitors.length)
            return
        root.monitors[index].initialize()
    }

    function setGamma(value: real): void {
        if (!root.nightLightAvailable) return
        root.gamma = Math.round(Math.max(root.gammaLowerLimit, Math.min(100, value)))
        root.ensureHyprsunset()
        Quickshell.execDetached(["hyprctl", "hyprsunset", "gamma", String(root.gamma)])
    }

    function ensureHyprsunset(): void {
        Quickshell.execDetached([
            "bash", "-c",
            "pidof hyprsunset >/dev/null 2>&1 || (hyprsunset >/dev/null 2>&1 & disown)"
        ])
    }

    function enableTemperature(): void {
        if (!root.nightLightAvailable) {
            ValoraNotifications.transientMessage(qsTr("Night light"), qsTr("Install hyprsunset to adjust screen warmth."))
            return
        }
        root.ensureHyprsunset()
        Quickshell.execDetached(["hyprctl", "hyprsunset", "temperature", String(root.colorTemperature)])
        root.temperatureActive = true
    }

    function disableTemperature(): void {
        Quickshell.execDetached(["hyprctl", "hyprsunset", "identity"])
        root.temperatureActive = false
    }

    function toggleTemperature(): void {
        if (root.temperatureActive)
            root.disableTemperature()
        else
            root.enableTemperature()
    }

    function fetchTemperatureState(): void {
        temperatureProbe.exec(["hyprctl", "hyprsunset", "temperature"])
    }

    function setComposite(screen: ShellScreen, value: real): void {
        const monitor = root.getMonitorForScreen(screen)
        if (!monitor?.ready)
            return

        const clamped = Math.max(0, Math.min(1, value))
        if (!root.nightLightAvailable) {
            monitor.setBrightness(clamped)
        } else if (clamped >= 0.3) {
            monitor.setBrightness((clamped - 0.3) / 0.7)
            if (root.gamma !== 100)
                root.setGamma(100)
        } else {
            if (monitor.brightness !== 0)
                monitor.setBrightness(0)
            root.setGamma(clamped / 0.3 * (100 - root.gammaLowerLimit) + root.gammaLowerLimit)
        }
    }

    function compositeValue(screen: ShellScreen): real {
        const monitor = root.getMonitorForScreen(screen)
        if (!root.nightLightAvailable) return monitor?.brightness ?? 0
        if (root.gamma === 100)
            return 0.3 + (monitor?.brightness ?? 0.5) * 0.7
        return (root.gamma - root.gammaLowerLimit) / (100 - root.gammaLowerLimit) * 0.3
    }

    Component.onCompleted: {
        root.syncOutputs()
        root.load()
    }

    Connections {
        target: ValoraConfig

        function onColorTemperatureChanged(): void {
            if (root.temperatureActive)
                root.enableTemperature()
        }
    }

    Process {
        id: ddcDetect

        stdout: StdioCollector {
            onStreamFinished: {
                const detected = []
                const blocks = text.split(/\n\s*\n/)

                for (const block of blocks) {
                    if (!block.trim().startsWith("Display "))
                        continue

                    const lines = block.split("\n").map(line => line.trim())
                    const connectorLine = lines.find(line => line.startsWith("DRM connector:")) ?? ""
                    const busLine = lines.find(line => line.startsWith("I2C bus:")) ?? ""
                    const connector = connectorLine.split(":").slice(1).join(":").trim()
                    const busMatch = busLine.match(/\/dev\/i2c-(\d+)/)

                    if (connector.length && busMatch)
                        detected.push({ name: connector, busNum: busMatch[1] })
                }

                root.ddcMonitors = detected
            }
        }

        onExited: root.initializeMonitor(0)
    }

    Process {
        id: temperatureProbe

        stdout: StdioCollector {
            onStreamFinished: {
                const output = text.trim()
                root.temperatureActive = output.length > 0
                    && !output.startsWith("Couldn't")
                    && output !== "6500"
            }
        }
    }

    // Valora updates temperatureActive immediately for its own actions. This
    // slow snapshot only repairs state changed externally, so it does not need
    // to wake hyprctl every ten seconds while the desktop is idle.
    Timer {
        interval: 60000
        repeat: true
        running: root.nightLightAvailable
        onTriggered: root.fetchTemperatureState()
    }

    component BrightnessMonitor: QtObject {
        id: monitor

        required property ShellScreen screen
        readonly property string name: screen?.name ?? ""
        property bool writePending: false
        property bool isDdc: false
        property string busNum: ""
        property int rawMaxBrightness: 100
        property real brightness: 0.5
        property bool ready: false

        onBrightnessChanged: {
            if (ready)
                root.brightnessChanged()
        }

        function initialize(): void {
            ready = false
            const bus = Brightness.connectorBus(name, root.ddcMonitors)
            isDdc = !!bus
            busNum = bus

            if (isDdc)
                initProcess.exec(["ddcutil", "-b", busNum, "getvcp", "10", "--brief"])
            else if (Brightness.internalPanel(name) && ValoraTools.has("brightnessctl"))
                initProcess.exec(["brightnessctl", "-m", "--class", "backlight"])
            else
                root.initializeMonitor(root.monitors.indexOf(monitor) + 1)
        }

        function setBrightness(value: real): void {
            brightness = Math.max(0, Math.min(1, value))
            syncBrightness()
        }

        function syncBrightness(): void {
            if (!ready || !screen)
                return
            // I²C writes are slow. Coalesce slider samples per output and
            // always deliver the last one, even when another output is busy.
            writePending = setProcess.running
            if (writePending) return

            if (isDdc) {
                const rawValue = Math.max(1, Math.round(brightness * rawMaxBrightness))
                setProcess.exec(["ddcutil", "-b", busNum, "setvcp", "10", String(rawValue)])
            } else {
                const percent = Math.max(1, Math.round(brightness * 100))
                setProcess.exec(["brightnessctl", "--class", "backlight", "set", `${percent}%`, "--quiet"])
            }
        }

        readonly property Process initProcess: Process {
            environment: ({ LANG: "C", LC_ALL: "C" })

            stdout: StdioCollector {
                onStreamFinished: {
                    const sample = Brightness.sample(text, monitor.isDdc)
                    if (sample) {
                        monitor.rawMaxBrightness = sample.maximum
                        monitor.brightness = sample.fraction
                        monitor.ready = true
                    }
                }
            }

            onExited: {
                const index = root.monitors.indexOf(monitor)
                if (index >= 0)
                    root.initializeMonitor(index + 1)
            }
        }

        readonly property Process setProcess: Process {
            onExited: code => {
                if (monitor.writePending && monitor.screen && root.monitors.includes(monitor))
                    Qt.callLater(monitor.syncBrightness)
                else if (code !== 0 && monitor.ready) {
                    monitor.ready = false
                    ValoraNotifications.transientMessage(qsTr("Brightness"), qsTr("Check access to this display's brightness controls."))
                    rescan.restart()
                }
            }
        }
    }

    Component {
        id: monitorComponent
        BrightnessMonitor {}
    }
}
