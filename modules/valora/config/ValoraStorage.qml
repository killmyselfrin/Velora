pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

// Prepare each XDG directory once. A failed state directory must not prevent
// the user from loading preferences or editing monitor profiles.
Singleton {
    readonly property alias config: configDirectory
    readonly property alias state: stateDirectory

    component Directory: Process {
        required property string location
        property bool ready: false
        property bool failed: false
        command: ["mkdir", "-p", "-m", "700", "--", location]
        running: true
        onExited: exitCode => {
            if (exitCode === 0) {
                ready = true
            } else {
                failed = true
                console.warn("[Valora] Could not prepare profile directory", location)
            }
        }
    }

    Directory {
        id: configDirectory
        location: ValoraPaths.configDirectory
    }

    Directory {
        id: stateDirectory
        location: ValoraPaths.stateDirectory
    }
}
