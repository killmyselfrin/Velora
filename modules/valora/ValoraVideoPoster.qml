pragma ComponentBehavior: Bound

import QtQuick
import qs.modules.valora.services

// The gallery may construct delegates outside its viewport. A quick flick
// past a clip should neither decode it nor retain a request after closing.
Image {
    id: root

    required property string videoPath
    property string requestedPath: ""

    visible: videoPath.length > 0
    source: visible ? ValoraWallpapers.generatedVideoPosterUrl(videoPath) : ""
    sourceSize: Qt.size(512, 512)
    asynchronous: true
    cache: false
    fillMode: Image.PreserveAspectCrop

    function schedule(): void {
        if (requestedPath)
            ValoraWallpapers.releaseVideoPoster(requestedPath)
        requestedPath = ""
        delay.stop()
        if (visible && videoPath)
            delay.restart()
    }

    onVisibleChanged: schedule()
    onVideoPathChanged: schedule()
    Component.onDestruction: {
        if (requestedPath)
            ValoraWallpapers.releaseVideoPoster(requestedPath)
    }

    Timer {
        id: delay
        interval: 110
        onTriggered: {
            root.requestedPath = root.videoPath
            ValoraWallpapers.requestVideoPoster(root.videoPath)
        }
    }
}
