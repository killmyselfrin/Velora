pragma ComponentBehavior: Bound
import Quickshell.Io

// Do not bind a path until its directory exists. FileView preloads the
// assigned path, so a second reload here can race the first user edit.
FileView {
    id: file
    required property string location
    readonly property var directory: location.startsWith(ValoraPaths.stateDirectory + "/")
        ? ValoraStorage.state : ValoraStorage.config
    readonly property bool directoryReady: directory.ready
    readonly property bool directoryFailed: directory.failed
    signal unavailable()

    path: directoryReady ? location : ""
    atomicWrites: true
    printErrors: false
    onDirectoryFailedChanged: if (directoryFailed) Qt.callLater(file.unavailable)
    onLoadFailed: error => {
        if (error !== FileViewError.FileNotFound)
            console.warn("[Valora] Cannot read profile file", file.location, error)
    }
    onSaveFailed: error => console.warn("[Valora] Cannot save profile file", file.location, error)
}
