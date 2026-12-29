pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

import qs.modules.valora.services
import qs.modules.valora.config

// The cinematic mode uses the same FolderListModel as the normal grid.
// Only a handful of thumbnails are instantiated; applying wallpapers stays
// owned by ValoraWallpaperSelector and ValoraWallpapers.
Item {
    id: root

    readonly property bool galleryMode: ValoraConfig.wallpaperPickerStyle === "gallery"
    property var folderModel: null
    property string selectedPath: ""
    property string appliedPath: ""
    property bool animateMotion: true

    // Highlighting a carousel card must not immediately decode a full
    // background or change the applied wallpaper. Only the selected item is
    // queued; rapid wheel/drags collapse into a single preview request.
    property string queuedPreviewPath: ""
    property string displayedPreviewPath: ""
    property string incomingPreviewPath: ""
    property real incomingPreviewOpacity: 0
    property bool transferringPreview: false
    // Carousel gestures should feel immediate, even on slow wallpaper disks.
    readonly property int previewDelay: animateMotion ? 70 : 0
    readonly property int previewFadeDuration: animateMotion ? 120 : 0
    readonly property int cardTransitionDuration: animateMotion ? 145 : 0

    signal entryChosen(string path, bool directory)
    signal entryHighlighted(string path)
    signal previewRequested(string path)
    signal applyRequested()

    readonly property int cardWidth: root.galleryMode ? Math.max(172, Math.round(width * 0.24)) : Math.min(388, Math.max(174, Math.round(width * 0.30)))
    readonly property int cardHeight: root.galleryMode ? Math.round(height * 0.55) : Math.max(180, Math.min(458, Math.round(height * 0.70)))
    readonly property int cardCount: carousel.count
    readonly property bool hasCurrentCard: carousel.count === 0
        || (carousel.currentItem !== null && carousel.currentItem.filePath.length > 0)

    function previewSource(path: string): string {
        return ValoraWallpapers.isVideo(path)
            ? ValoraWallpapers.generatedVideoPosterUrl(path) : ValoraPaths.fileUrl(path)
    }

    Connections {
        target: ValoraWallpapers
        function onPosterAvailable(path: string): void {
            if (root.visible && path === root.queuedPreviewPath && !previewTimer.running)
                root.commitPreview()
        }
    }

    function highlightPath(path: string, previewImmediately): void {
        if (!path) {
            previewTimer.stop()
            queuedPreviewPath = ""
            return
        }
        queuedPreviewPath = path
        if (previewImmediately) {
            previewTimer.stop()
            commitPreview()
        } else {
            previewTimer.restart()
        }
    }

    function commitPreview(): void {
        const path = queuedPreviewPath
        if (!path.length)
            return
        if (!root.previewSource(path))
            return
        if (path === displayedPreviewPath && incomingPreviewPath.length === 0) {
            // Already decoded in this view; no new thumbnail load required.
            root.previewRequested(path)
            return
        }
        if (path !== incomingPreviewPath) {
            previewFade.stop()
            // A newer selection cancels any pending ownership transfer.
            // Only the currently decoded incoming path may be promoted.
            transferringPreview = false
            incomingPreviewOpacity = 0
            incomingPreviewPath = path
        }
    }

    // Keep the decoded incoming layer visible until the permanent layer has
    // picked up the same file. Otherwise async QQuickImage briefly reveals a
    // blank desktop between two wallpapers.
    function finishPreview(): void {
        if (!incomingPreviewPath.length)
            return
        transferringPreview = true
        displayedPreviewPath = incomingPreviewPath
        if (displayedPreview.status === Image.Ready)
            completePreviewTransfer()
    }

    function completePreviewTransfer(): void {
        if (!transferringPreview || incomingPreviewPath !== displayedPreviewPath
                || displayedPreview.status !== Image.Ready)
            return
        transferringPreview = false
        incomingPreviewPath = ""
        incomingPreviewOpacity = 0
    }

    Timer {
        id: previewTimer
        interval: root.previewDelay
        repeat: false
        onTriggered: root.commitPreview()
    }

    NumberAnimation {
        id: previewFade
        target: root
        property: "incomingPreviewOpacity"
        from: 0
        to: 0.18
        duration: root.previewFadeDuration
        easing.type: ValoraMotion.easeStandard
        onFinished: root.finishPreview()
    }

    function focusCurrent(): void {
        const tile = carousel.currentItem
        // Folder navigation is explicit (click/double-click), never a
        // side effect of sliding across directories in the carousel.
        if (tile && tile.filePath.length > 0 && !tile.isDirectory) {
            root.entryHighlighted(tile.filePath)
            root.highlightPath(tile.filePath)
        } else {
            previewTimer.stop()
            root.queuedPreviewPath = ""
        }
    }

    function step(direction: int): void {
        if (direction > 0)
            carousel.incrementCurrentIndex()
        else
            carousel.decrementCurrentIndex()
    }

    onFolderModelChanged: {
        previewTimer.stop()
        queuedPreviewPath = ""
        carousel.currentIndex = 0
    }

    Connections {
        target: root.folderModel
        ignoreUnknownSignals: true
        function onFolderChanged(): void {
            previewTimer.stop()
            previewFade.stop()
            root.queuedPreviewPath = ""
            root.incomingPreviewPath = ""
            root.displayedPreviewPath = ""
            root.incomingPreviewOpacity = 0
            root.transferringPreview = false
            carousel.currentIndex = 0
        }
    }

    // Decode before committing the live desktop preview. Never composite
    // a second scaled copy of the wallpaper over the desktop.
    Item {
        anchors.fill: parent
        visible: false
        Image {
            id: displayedPreview
            anchors.fill: parent
            source: root.previewSource(root.displayedPreviewPath)
            sourceSize.width: 1024
            sourceSize.height: 640
            asynchronous: true
            fillMode: Image.PreserveAspectCrop
            opacity: status === Image.Ready
                ? (root.transferringPreview ? 0.18 : Math.max(0, 0.18 - root.incomingPreviewOpacity))
                : 0
            onStatusChanged: {
                if (status === Image.Ready && root.transferringPreview)
                    Qt.callLater(() => root.completePreviewTransfer())
            }
        }

        Image {
            id: incomingPreview
            anchors.fill: parent
            source: root.previewSource(root.incomingPreviewPath)
            sourceSize.width: 1024
            sourceSize.height: 640
            asynchronous: true
            fillMode: Image.PreserveAspectCrop
            opacity: status === Image.Ready ? root.incomingPreviewOpacity : 0
            onStatusChanged: {
                if (status === Image.Ready && root.incomingPreviewPath.length > 0) {
                    // Only switch the live desktop once the bounded preview
                    // has actually decoded, avoiding black frames on slow disks.
                    root.previewRequested(root.incomingPreviewPath)
                    previewFade.stop()
                    root.incomingPreviewOpacity = 0
                    previewFade.start()
                }
                if (status === Image.Error) {
                    previewFade.stop()
                    root.incomingPreviewPath = ""
                    root.incomingPreviewOpacity = 0
                }
            }
        }

    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Math.max(10, Math.min(22, width * 0.035))
        spacing: 8

        // A small floating glass toolbar, not a second row of decorative
        // controls. Every arrow directly navigates the real wallpaper model.
        ValoraSurface {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: Math.min(root.width - 28, 174)
            Layout.preferredHeight: 38
            surfaceRadius: 16
            raised: true
            showSheen: true
            idleColor: Qt.rgba(ValoraTheme.background.r,
                ValoraTheme.background.g, ValoraTheme.background.b,
                ValoraTheme.dark ? 0.64 : 0.84)
            idleBorderColor: ValoraTheme.borderStrong

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 12
                spacing: 9

                NavigationButton {
                    glyph: "chevron_left"
                    enabled: carousel.currentIndex > 0
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 32
                    onTriggered: root.step(-1)
                }

                Item { Layout.fillWidth: true }
                Text {
                    text: carousel.count > 0
                        ? qsTr("%1 / %2").arg(carousel.currentIndex + 1).arg(carousel.count)
                        : qsTr("No images")
                    font.pixelSize: 10
                    color: ValoraTheme.textMuted
                }

                NavigationButton {
                    glyph: "chevron_right"
                    enabled: carousel.currentIndex >= 0
                        && carousel.currentIndex < carousel.count - 1
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 32
                    onTriggered: root.step(1)
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            ListView {
                id: carousel
                anchors.fill: parent
                orientation: ListView.Horizontal
                model: root.folderModel
                interactive: true
                spacing: 0
                clip: false
                boundsBehavior: Flickable.StopAtBounds
                snapMode: ListView.SnapToItem
                // Snappy, predictable gestures without losing natural
                // inertial movement or the centered selected wallpaper.
                flickDeceleration: 8300
                maximumFlickVelocity: 3700
                highlightMoveDuration: root.cardTransitionDuration
                highlightRangeMode: ListView.StrictlyEnforceRange
                preferredHighlightBegin: width / 2 - root.cardWidth / 2
                preferredHighlightEnd: width / 2 + root.cardWidth / 2
                // Preload the edges only while scrolling. Idle incubation
                // can race destruction of the layer on a quick Escape.
                cacheBuffer: moving ? Math.round(root.cardWidth) : 0
                currentIndex: -1

                header: Item { width: Math.max(0, carousel.width / 2 - root.cardWidth / 2); height: 1 }
                footer: Item { width: Math.max(0, carousel.width / 2 - root.cardWidth / 2); height: 1 }

                onCountChanged: {
                    if (count > 0 && currentIndex < 0)
                        currentIndex = 0
                    if (count === 0) {
                        previewTimer.stop()
                        root.queuedPreviewPath = ""
                    }
                }
                onCurrentItemChanged: {
                    if (root.visible)
                        root.focusCurrent()
                }

                delegate: Item {
                    id: tile
                    // Named FolderListModel roles are provided directly by
                    // Qt. A required modelData object may be absent on some
                    // versions, causing every card to fail creation.
                    required property string filePath
                    required property string fileName
                    required property bool fileIsDir
                    required property int index

                    readonly property string title: ValoraWallpapers.displayName(filePath, fileName)
                    readonly property bool isDirectory: fileIsDir
                    readonly property bool video: ValoraWallpapers.isVideo(filePath)
                    readonly property bool focused: ListView.isCurrentItem
                    readonly property bool applied: !isDirectory && root.appliedPath === filePath

                    width: root.cardWidth
                    height: carousel.height
                    z: focused ? 10 : 1

                    Item {
                        id: tileFace
                        width: tile.width - 7
                        height: root.cardHeight
                        anchors.centerIn: parent
                        scale: tile.focused ? 1 : root.galleryMode ? 0.82 : 0.96
                        opacity: tile.focused ? 1 : 0.69

                        Behavior on scale {
                            enabled: root.animateMotion
                            NumberAnimation { duration: root.cardTransitionDuration; easing.type: ValoraMotion.easeEmphasized }
                        }
                        Behavior on opacity {
                            enabled: root.animateMotion
                            NumberAnimation { duration: root.cardTransitionDuration; easing.type: ValoraMotion.easeStandard }
                        }

                        // Shear the clipping frame around its midpoint. Invert
                        // the transform on the artwork so horizons stay level.
                        readonly property real slope: root.galleryMode ? 0 : Math.min(0.30, width * 0.34 / Math.max(1, height))
                        readonly property real bleed: slope * height / 2
                        transform: [
                            Rotation {
                                origin.x: tileFace.width / 2
                                origin.y: tileFace.height / 2
                                axis { x: 0; y: 1; z: 0 }
                                angle: root.galleryMode ? 22 * Math.sign(carousel.currentIndex - tile.index) : 0
                                Behavior on angle {
                                    enabled: root.animateMotion
                                    NumberAnimation { duration: root.cardTransitionDuration }
                                }
                            },
                            Matrix4x4 {
                            matrix: Qt.matrix4x4(1, -tileFace.slope, 0, tileFace.bleed,
                                                0, 1, 0, 0,
                                                0, 0, 1, 0,
                                                0, 0, 0, 1)
                            }
                        ]

                        ValoraSurface {
                            id: face
                            anchors.fill: parent
                            surfaceRadius: 18
                            raised: tile.focused
                            showSheen: tile.focused
                            showInnerRim: tile.focused
                            border.width: tile.focused ? 2 : 1
                            border.color: tile.focused ? ValoraTheme.accentBorder : ValoraTheme.borderFaint
                            clip: true

                            Image {
                                anchors.fill: parent
                                anchors.leftMargin: -tileFace.bleed
                                anchors.rightMargin: -tileFace.bleed
                                transform: Matrix4x4 {
                                    matrix: Qt.matrix4x4(1, tileFace.slope, 0, -tileFace.bleed,
                                                        0, 1, 0, 0,
                                                        0, 0, 1, 0,
                                                        0, 0, 0, 1)
                                }
                                source: !tile.isDirectory && !tile.video && tile.filePath.length
                                    ? ValoraPaths.fileUrl(tile.filePath) : ""
                                sourceSize.width: 660
                                sourceSize.height: 460
                                asynchronous: true
                                fillMode: Image.PreserveAspectCrop
                                visible: status === Image.Ready && !tile.video && !tile.isDirectory
                            }

                            ValoraVideoPoster {
                                id: videoPoster
                                anchors.fill: parent
                                anchors.leftMargin: -tileFace.bleed
                                anchors.rightMargin: -tileFace.bleed
                                transform: Matrix4x4 {
                                    matrix: Qt.matrix4x4(1, tileFace.slope, 0, -tileFace.bleed,
                                                        0, 1, 0, 0,
                                                        0, 0, 1, 0,
                                                        0, 0, 0, 1)
                                }
                                videoPath: tile.video ? tile.filePath : ""
                            }

                            Rectangle {
                                anchors.fill: parent
                                visible: tile.isDirectory || (tile.video && videoPoster.status !== Image.Ready)
                                color: ValoraTheme.surfaceDeep
                                ValoraIcon {
                                    anchors.centerIn: parent
                                    text: tile.isDirectory ? "folder" : "movie"
                                    iconSize: 48
                                    color: ValoraTheme.accent
                                }
                            }

                            Rectangle {
                                anchors.fill: parent
                                gradient: Gradient {
                                    GradientStop { position: 0.5; color: "#00000000" }
                                    GradientStop { position: 1; color: "#cc060915" }
                                }
                            }

                            RowLayout {
                                anchors {
                                    left: parent.left
                                    right: parent.right
                                    bottom: parent.bottom
                                    margins: 13
                                }
                                spacing: 7

                                ValoraIcon {
                                    text: tile.isDirectory ? "folder" : tile.video ? "movie" : "image"
                                    iconSize: 14
                                    color: "#eaeefc"
                                }

                                Text {
                                    Layout.fillWidth: true
                                    minimumPixelSize: 9
                                    text: tile.title
                                    textFormat: Text.PlainText
                                    color: "#ffffff"
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideMiddle
                                }

                                ValoraIcon {
                                    visible: tile.applied
                                    text: "check_circle"
                                    iconSize: 18
                                    color: ValoraTheme.accent
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (carousel.currentIndex === tile.index) {
                                        root.entryChosen(tile.filePath, tile.isDirectory)
                                        if (!tile.isDirectory)
                                            root.highlightPath(tile.filePath, true)
                                    } else {
                                        carousel.currentIndex = tile.index
                                    }
                                }
                                onDoubleClicked: {
                                    if (tile.isDirectory) {
                                        root.entryChosen(tile.filePath, true)
                                    } else {
                                        root.entryChosen(tile.filePath, false)
                                        root.applyRequested()
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Column {
                anchors.centerIn: parent
                visible: carousel.count === 0
                spacing: 8

                ValoraIcon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "image_not_supported"
                    iconSize: 34
                    color: ValoraTheme.textFaint
                }

                Text {
                    text: qsTr("No wallpapers found in this folder")
                    color: ValoraTheme.textMuted
                    font.pixelSize: 11
                }
            }

        }
    }

    component NavigationButton: ValoraSurface {
        id: nav
        required property string glyph
        signal triggered()

        implicitWidth: 38
        implicitHeight: 38
        surfaceRadius: 11
        opacity: enabled ? 1 : 0.4
        raised: false
        showSheen: false
        idleColor: Qt.rgba(ValoraTheme.background.r,
            ValoraTheme.background.g, ValoraTheme.background.b,
            ValoraTheme.dark ? 0.60 : 0.80)
        border.color: ValoraTheme.borderFaint

        ValoraIcon {
            anchors.centerIn: parent
            text: nav.glyph
            iconSize: 20
            color: ValoraTheme.text
        }

        MouseArea {
            anchors.fill: parent
            enabled: nav.enabled
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: nav.triggered()
        }
    }
}
