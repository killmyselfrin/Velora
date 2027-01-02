pragma ComponentBehavior: Bound

import QtQuick
import qs.modules.valora.config

Gradient {
    id: root
    property real dim: ValoraConfig.lockWallpaperDim
    GradientStop { position: 0; color: Qt.alpha(ValoraTheme.photoShade, root.dim * 0.65) }
    GradientStop { position: 0.45; color: Qt.alpha(ValoraTheme.photoShade, root.dim) }
    GradientStop { position: 1; color: Qt.alpha(ValoraTheme.photoShade, Math.max(0.35, root.dim)) }
}
