pragma ComponentBehavior: Bound

import QtQuick
import qs.modules.valora.config

Gradient {
    GradientStop { position: 0; color: Qt.alpha(ValoraTheme.photoShade, ValoraConfig.lockWallpaperDim * 0.65) }
    GradientStop { position: 0.45; color: Qt.alpha(ValoraTheme.photoShade, ValoraConfig.lockWallpaperDim) }
    GradientStop { position: 1; color: Qt.alpha(ValoraTheme.photoShade, Math.max(0.35, ValoraConfig.lockWallpaperDim)) }
}
