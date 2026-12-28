pragma ComponentBehavior: Bound

import QtQuick
import Qt.labs.lottieqt

// Paths adapted from Valora's own assets/icons/valora.svg.
// Only the Settings logo loader imports this optional Qt module.
LottieAnimation {
    id: motion
    readonly property bool ready: status === LottieAnimation.Ready
    source: Qt.resolvedUrl("vela.json")
    quality: LottieAnimation.HighQuality
    autoPlay: true
    loops: 1
}
