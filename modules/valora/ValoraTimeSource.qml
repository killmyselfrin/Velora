import QtQuick

// Align to wall time, including after a late frame or resuming a hidden view.
Timer {
    id: clock
    property bool seconds: false
    property date now: new Date()
    readonly property int period: seconds ? 1000 : 60000
    // Resolve the precision before reading now. On initial binding, changing
    // precision can itself refresh the clock.
    function formatted(use24Hour: bool): string {
        const pattern = use24Hour
            ? (clock.seconds ? "HH:mm:ss" : "HH:mm")
            : (clock.seconds ? "h:mm:ss AP" : "h:mm AP")
        return Qt.formatTime(clock.now, pattern)
    }

    interval: period - (now.getTime() % period)
    repeat: true
    onRunningChanged: if (running) now = new Date()
    onSecondsChanged: if (running) now = new Date()
    onTriggered: now = new Date()
}
