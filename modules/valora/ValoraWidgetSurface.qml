pragma ComponentBehavior: Bound
import QtQuick

// All card faces share the same background control. Vela is a free-standing
// graphic and never needs a backing plate or a transparency adjustment.
ValoraSurface {
    property bool compact: false
    property string faceStyle: "classic"
    readonly property bool aurora: faceStyle === "aurora"

    surfaceRadius: faceStyle === "minimal" ? ValoraTheme.radius : ValoraTheme.radiusHero
    raised: aurora
    showSheen: aurora
    showInnerRim: aurora
    idleColor: Qt.alpha(aurora ? ValoraTheme.surfaceRaised : ValoraTheme.surfaceDeep, 1)
    idleBorderColor: aurora ? ValoraTheme.accentBorder : ValoraTheme.borderFaint
    clip: true
}
