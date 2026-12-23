import QtQuick

// Valora-owned Material Symbols wrapper with a stable ligature API and the
// optical axes used by the polished interaction system.
Text {
    id: root

    property real iconSize: 16
    property real fill: 0
    property real symbolWeight: 420
    property real grade: 0
    property real opticalSize: iconSize
    readonly property real resolvedFill: Math.max(0, Math.min(1, fill))

    renderType: Text.NativeRendering
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter

    font {
        family: "Material Symbols Rounded"
        pixelSize: root.iconSize
        hintingPreference: Font.PreferNoHinting
        variableAxes: {
            "FILL": root.resolvedFill,
            "wght": Math.max(100, Math.min(700, root.symbolWeight)),
            "GRAD": Math.max(-50, Math.min(200, root.grade)),
            "opsz": Math.max(20, Math.min(48, root.opticalSize)),
        }
    }
}
