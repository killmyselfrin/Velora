import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.valora.config

Item {
    id: root

    property bool active: true
    property bool rerunRequested: false
    readonly property string scriptPath: Quickshell.shellPath("scripts/sync-login-wallpaper.sh")

    visible: false
    width: 0
    height: 0

    function requestSync(): void {
        // The helper also restricts access to markers from earlier installs
        // when this profile has since reverted to the built-in wallpaper.
        if (!root.active || !ValoraConfig.ready)
            return
        if (syncProcess.running) {
            root.rerunRequested = true
            return
        }
        syncProcess.exec(["bash", root.scriptPath, ValoraConfig.wallpaperPath])
    }

    Timer {
        id: syncTimer
        interval: 120
        repeat: false
        onTriggered: root.requestSync()
    }

    Process {
        id: syncProcess
        onExited: (exitCode, exitStatus) => {
            if (root.rerunRequested) {
                root.rerunRequested = false
                syncTimer.restart()
            }
        }
    }

    Connections {
        target: ValoraConfig
        function onWallpaperPathChanged(): void {
            syncTimer.restart()
        }
        function onReadyChanged(): void {
            if (ValoraConfig.ready)
                syncTimer.restart()
        }
    }

    Component.onCompleted: syncTimer.restart()
}
