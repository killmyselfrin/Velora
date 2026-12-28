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
        if (root.nightLightAvailable) root.restoreColor()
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

    property int activeKelvin: 0
    property int confirmedGamma: 100
    property int pendingGamma: 0
    property int pendingKelvin: -1
    property string temperatureError: ""
    property bool restoredColor: false
    readonly property bool temperatureBusy: pendingKelvin >= 0
        || (worker.running && (worker.job === "temperature" || worker.job === "identity"))

    function targetKelvin(): int {
        const now = new Date()
        return Brightness.kelvin(root.colorTemperature, ValoraConfig.nightLightAutomatic,
            now.getHours() * 60 + now.getMinutes())
    }

    function restoreColor(): void {
        if (!ValoraConfig.ready || !root.nightLightAvailable) return
        if (!root.restoredColor && ValoraConfig.nightLightEnabled)
            root.enableTemperature()
        else
            root.fetchTemperatureState()
        root.restoredColor = true
    }

    function setGamma(value: real): void {
        if (!root.nightLightAvailable || !Number.isFinite(value)) return
        root.gamma = Math.round(Math.max(root.gammaLowerLimit, Math.min(100, value)))
        root.pendingGamma = root.gamma
        root.pumpColor()
    }

    function enableTemperature(): void {
        if (!root.nightLightAvailable) {
            ValoraNotifications.transientMessage(qsTr("Night light"), qsTr("Install hyprsunset to adjust screen warmth."))
            return
        }
        root.pendingKelvin = root.targetKelvin()
        root.pumpColor()
    }

    function disableTemperature(): void {
        if (!root.nightLightAvailable) {
            ValoraConfig.nightLightEnabled = false
            return
        }
        root.pendingKelvin = 0
        root.pumpColor()
    }

    function toggleTemperature(): void {
        if (root.temperatureActive)
            root.disableTemperature()
        else
            root.enableTemperature()
    }

    function fetchTemperatureState(): void {
        if (!worker.running && root.nightLightAvailable && !root.temperatureBusy)
            worker.start("status", 0)
    }

    // One writer for gamma and temperature. A cold daemon cannot race the
    // first request, and dragging a slider leaves only the last value queued.
    function pumpColor(): void {
        if (worker.running) return
        if (root.pendingKelvin >= 0) {
            const value = root.pendingKelvin
            root.pendingKelvin = -1
            worker.start(value ? "temperature" : "identity", value)
        } else if (root.pendingGamma > 0) {
            const value = root.pendingGamma
            root.pendingGamma = 0
            worker.start("gamma", value)
        }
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

        function onReadyChanged(): void { if (ValoraConfig.ready) root.restoreColor() }
        function onColorTemperatureChanged(): void { updateTarget.restart() }
        function onNightLightAutomaticChanged(): void { updateTarget.restart() }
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

    Timer {
        id: updateTarget
        interval: 130
        onTriggered: {
            if (root.nightLightAvailable && ValoraConfig.ready && ValoraConfig.nightLightEnabled
                    && root.temperatureActive && root.activeKelvin !== root.targetKelvin())
                root.enableTemperature()
        }
    }

    Process {
        id: worker
        property string job: ""
        property var response: null

        function start(action: string, value: int): void {
            job = action
            response = null
            const args = ["python3", Quickshell.shellPath("scripts/display-color.py"), action]
            if (value) args.push(String(value))
            exec(args)
        }

        stdout: StdioCollector {
            onStreamFinished: {
                try { worker.response = JSON.parse(text) }
                catch (error) { worker.response = null }
            }
        }
        stderr: StdioCollector {}
        onExited: code => {
            const state = worker.response
            if (code !== 0 || !state) {
                if (job === "gamma" && !root.pendingGamma) root.gamma = root.confirmedGamma
                if (job !== "status") {
                    root.temperatureError = qsTr("Display adjustment failed. Check that hyprsunset can connect to Hyprland.")
                    ValoraNotifications.transientMessage(qsTr("Displays"), root.temperatureError)
                }
            } else if (job === "gamma") {
                root.confirmedGamma = state.gamma
            } else {
                if (state.active !== null) root.temperatureActive = state.active === true
                root.activeKelvin = root.temperatureActive ? Number(state.temperature ?? 0) : 0
                if (job !== "status") {
                    root.temperatureError = ""
                    ValoraConfig.nightLightEnabled = root.temperatureActive
                }
            }
            Qt.callLater(root.pumpColor)
        }
    }

    // No automatic writes to externally enabled filters. Do not fork a
    // process at every tick when the target is stable or the filter is off.
    Timer {
        interval: 60000
        repeat: true
        running: root.nightLightAvailable && root.temperatureActive && ValoraConfig.nightLightEnabled
            && ValoraConfig.nightLightAutomatic && !root.temperatureError
        onTriggered: if (!root.temperatureBusy && root.activeKelvin !== root.targetKelvin())
            root.enableTemperature()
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
                const rawValue = Math.max(1, Math.round(brightness * rawMaxBrightness))
                setProcess.exec(["brightnessctl", "--class", "backlight", "set", String(rawValue), "--quiet"])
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
