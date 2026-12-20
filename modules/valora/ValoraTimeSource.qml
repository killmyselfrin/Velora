import QtQuick

// Align to wall time, including after a late frame or resuming a hidden view.
Timer {
    id: clock
    property bool seconds: false
    property date now: new Date()
    readonly property int period: seconds ? 1000 : 60000
    interval: period - (now.getTime() % period)
    repeat: true
    onRunningChanged: if (running) now = new Date()
    onSecondsChanged: if (running) now = new Date()
    onTriggered: now = new Date()
}
