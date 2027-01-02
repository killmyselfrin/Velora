import QtQuick

import qs.modules.valora.config
import qs.modules.valora.services

ValoraSurface {
    id: root

    property string densityMode: "full"  // full | compact | icon
    // Only the Bar passes this flag. Other Context Island instances keep
    // their original material and urgent state emphasis.
    property bool chromaticBackground: false
    property bool integratedBackground: false
    // Set only by the horizontal host that owns the launcher attachment.
    // The global Context remains truthful on other outputs and vertical bars.
    property bool searchAttached: false
    property bool hostActive: true
    readonly property bool searchMode: searchAttached && !priorityMode
    readonly property bool timerMode: !searchMode && ValoraContext.mode === "timer"
    readonly property bool notificationMode: !searchMode && ValoraContext.mode === "notification"
    readonly property string displayMode: searchMode ? "search" : ValoraContext.mode
    readonly property string displayTitle: searchMode ? qsTr("Search") : ValoraContext.title
    readonly property string displayDetail: searchMode
        ? (ValoraSearch.modes[ValoraSearch.modeIndex]?.label ?? "") : ValoraContext.detail
    readonly property string displayIcon: searchMode ? "search" : ValoraContext.icon
    // Animate the incoming copy, not a stale snapshot of sensitive content.
    property real contentReveal: 1
    onDisplayModeChanged: {
        revealAnimation.stop()
        contentReveal = !priorityMode && morphMotionAllowed ? 0.6 : 1
        if (contentReveal < 1)
            revealAnimation.start()
    }
    onMorphMotionAllowedChanged: if (!morphMotionAllowed) {
        revealAnimation.stop()
        contentReveal = 1
        trackPeek.stop()
    }
    NumberAnimation {
        id: revealAnimation
        target: root
        property: "contentReveal"
        to: 1
        duration: ValoraMotion.shortDuration
        easing.type: ValoraMotion.easeEmphasized
    }
    readonly property bool nova: ValoraConfig.barStylePreset === "nova"
    readonly property bool condensed: densityMode !== "full" || (nova && mediaMode && !trackPeek.running)
    Timer { id: trackPeek; interval: 3400 }
    Connections {
        target: ValoraMedia
        enabled: root.nova && root.visible && root.hostActive
        function onTitleChanged(): void {
            if (ValoraMedia.title.length && !ValoraState.screenLocked)
                trackPeek.restart()
        }
    }
    // At rest the butterfly takes the place of the app icon. Never let a
    // long title or event displace the adjacent clock on a narrow output.
    readonly property bool resting: root.displayMode === "idle"
    // Acknowledge the completion of a contextual event with a short return
    // gesture. Never obscure recording/privacy icons or animate at idle.
    onRestingChanged: {
        if (resting && morphMotionAllowed)
            Qt.callLater(() => {
                if (root.resting && root.morphMotionAllowed)
                    idleVela.wake("return")
            })
    }
    readonly property bool iconOnly: root.resting || densityMode === "icon"
    readonly property bool folded: root.iconOnly || width < 108
    readonly property var styleConfig: ValoraConfig.style ?? ({})
    readonly property real islandScale: Number(styleConfig.contextIslandScale ?? 1.0)
    readonly property bool showDetail: !root.condensed
        && (styleConfig.contextIslandDetail === undefined ? true : Boolean(styleConfig.contextIslandDetail))
    readonly property bool showIndicators: !root.folded
        && (styleConfig.contextIslandIndicators === undefined ? true : Boolean(styleConfig.contextIslandIndicators))
    readonly property bool priorityMode: ValoraContext.mode === "recording" || ValoraContext.mode === "privacy"
    readonly property bool progressMode: root.displayMode === "event" && ValoraContext.eventProgress >= 0
    readonly property bool mediaMode: ValoraContext.mode === "media" && !root.searchMode
    readonly property bool albumArtAvailable: root.mediaMode
        && ValoraMedia.available && String(ValoraMedia.artUrl ?? "").length > 0
    readonly property bool haloStyle: ValoraConfig.barStylePreset === "halo"
    readonly property bool mediaProgressMode: root.mediaMode
        && ValoraMedia.available
        && ValoraMedia.length > 0
    readonly property bool showProgress: !root.folded && (root.progressMode || root.mediaProgressMode || root.timerMode)
    readonly property real progressValue: root.progressMode
        ? ValoraContext.eventProgress
        : root.mediaProgressMode ? ValoraMedia.progress : root.timerMode ? ValoraContext.timerProgress : 0
    readonly property bool morphMotionAllowed: root.visible && root.hostActive
        && ValoraMotion.transformMotionEnabled
        && !ValoraPerformance.gameModeActive

    readonly property string sceneId: ValoraScenes.activeSceneId
    readonly property bool sceneActive: root.sceneId !== "balanced"
    readonly property bool sceneAutomatic: ValoraContext.sceneAutomatic
    readonly property bool sceneMarkerVisible: root.sceneActive
        && root.displayMode !== "scene"
        && !root.priorityMode
        && root.displayMode !== "event"
        && !root.showProgress && !root.notificationMode && !root.searchMode
    readonly property bool gameplayRecording: ValoraContext.gameplayRecording
    readonly property bool indicatorIsIcon: root.mediaMode || root.timerMode || root.notificationMode || root.searchMode
        || ValoraContext.mode === "scene"
        || root.gameplayRecording
        || (root.sceneMarkerVisible)

    readonly property color sceneColor: ValoraTheme.contextColor("scene", "", root.sceneId)
    readonly property color modeColor: ValoraTheme.contextColor(root.displayMode, ValoraContext.eventTone, root.sceneId)
    readonly property int modeMinimumWidth: root.mediaMode ? 320
        : ValoraContext.mode === "privacy" ? 208
        : ValoraContext.mode === "recording" ? 218
        : root.searchMode ? 194
        : ValoraContext.mode === "event" ? (root.progressMode ? 214 : 196)
        : ValoraContext.mode === "scene" ? 224
        : root.notificationMode ? 192
        : root.timerMode ? 180
        : ValoraContext.mode === "window" ? 186
        : 168

    readonly property string indicatorIcon: root.gameplayRecording ? "stop_circle"
        : root.mediaMode ? (ValoraMedia.isPlaying ? "pause" : "play_arrow")
        : root.timerMode ? (ValoraState.focusCounting ? "pause" : "play_arrow")
        : root.notificationMode ? "notifications"
        : root.searchMode ? "close"
        : ValoraContext.mode === "scene" ? (root.sceneAutomatic ? "auto_awesome" : "touch_app")
        : root.sceneActive ? ValoraScenes.describe(root.sceneId).icon
        : "circle"

    implicitWidth: {
        if (root.iconOnly)
            return 42
        if (root.condensed)
            return Math.max(130, Math.min(176, Math.round(160 * root.islandScale)))
        const titleWidth = titleMetrics.advanceWidth
        const detailWidth = root.showDetail ? detailMetrics.advanceWidth : 0
        // Keep the preferred size independent of the allocated width.
        const indicatorSpace = styleConfig.contextIslandIndicators !== false
            ? (root.mediaMode ? 106 : root.timerMode ? 78 : root.indicatorIsIcon ? 34 : 28) : 10
        const contentWidth = Math.max(titleWidth, detailWidth) + 58 + indicatorSpace
        return Math.max(root.modeMinimumWidth, Math.min(root.mediaMode ? 440 : 380, Math.round(contentWidth * root.islandScale)))
    }
    implicitHeight: Math.max(38, Math.min(50, Math.round((root.showProgress ? ValoraTheme.islandHeight + 3 : ValoraTheme.islandHeight) * root.islandScale)))
    surfaceRadius: Math.min(ValoraTheme.radiusHero, height / 2)
    // Do not stack an opaque inner capsule on top of Halo's continuous
    // glass backing. Important media/privacy events keep their own emphasis.
    raised: root.priorityMode || (!root.haloStyle && !root.chromaticBackground && !root.integratedBackground)
    transparentIdle: (root.haloStyle || root.chromaticBackground || root.integratedBackground) && !root.priorityMode
    showSheen: root.priorityMode || (!root.haloStyle && !root.chromaticBackground && !root.integratedBackground)
    showInnerRim: root.priorityMode || (!root.haloStyle && !root.chromaticBackground && !root.integratedBackground)
    clip: true
    border.width: (root.haloStyle || root.chromaticBackground || root.integratedBackground) && !root.priorityMode ? 0 : 1
    border.color: root.priorityMode
        ? Qt.rgba(root.modeColor.r, root.modeColor.g, root.modeColor.b, 0.72)
        : root.displayMode === "event"
            ? Qt.rgba(root.modeColor.r, root.modeColor.g, root.modeColor.b, 0.42)
            : root.displayMode === "scene"
                ? Qt.rgba(root.sceneColor.r, root.sceneColor.g, root.sceneColor.b, 0.46)
                : root.sceneMarkerVisible
                    ? Qt.rgba(root.sceneColor.r, root.sceneColor.g, root.sceneColor.b, 0.30)
                    : ValoraTheme.borderStrong

    Behavior on implicitWidth {
        enabled: root.morphMotionAllowed
        NumberAnimation {
            duration: ValoraMotion.standard
            easing.type: ValoraMotion.easeEmphasized
        }
    }

    Behavior on implicitHeight {
        enabled: root.morphMotionAllowed
        NumberAnimation {
            duration: ValoraMotion.shortDuration
            easing.type: ValoraMotion.easeEmphasized
        }
    }

    Behavior on border.color {
        enabled: root.morphMotionAllowed
        ColorAnimation { duration: ValoraMotion.micro }
    }

    Rectangle {
        id: activityWash
        anchors.fill: parent
        radius: parent.radius
        visible: root.displayMode === "event" || root.displayMode === "scene"
        color: root.modeColor
        opacity: root.displayMode === "scene" ? 0.035 : 0.045

        Behavior on color { enabled: root.morphMotionAllowed; ColorAnimation { duration: ValoraMotion.micro } }
        Behavior on opacity { enabled: root.morphMotionAllowed; NumberAnimation { duration: ValoraMotion.micro } }
    }

    Rectangle {
        id: sceneMarker
        visible: root.sceneMarkerVisible
        anchors {
            right: parent.right
            bottom: parent.bottom
            rightMargin: 14
            bottomMargin: 4
        }
        width: Math.max(22, Math.min(42, Math.round(root.width * 0.12)))
        height: 2
        radius: 1
        color: root.sceneColor
        opacity: ValoraScenes.autoSceneActive ? 0.94 : 0.62

        Behavior on width {
            enabled: root.morphMotionAllowed
            NumberAnimation { duration: ValoraMotion.shortDuration; easing.type: ValoraMotion.easeEmphasized }
        }
        Behavior on color { enabled: root.morphMotionAllowed; ColorAnimation { duration: ValoraMotion.micro } }
        Behavior on opacity { enabled: root.morphMotionAllowed; NumberAnimation { duration: ValoraMotion.micro } }
    }

    Rectangle {
        id: iconPlate
        width: root.mediaMode
            ? Math.min(38, Math.max(32, Math.round(root.height - 6)))
            : Math.max(29, Math.min(34, Math.round(root.height * 0.70)))
        height: width
        radius: Math.min(ValoraTheme.radiusSmall, width / 2)
        clip: true
        anchors.left: parent.left
        anchors.leftMargin: root.folded ? Math.round((parent.width - width) / 2) : 7
        anchors.verticalCenter: parent.verticalCenter
        color: Qt.rgba(root.modeColor.r, root.modeColor.g, root.modeColor.b,
            root.priorityMode ? 0.16 : root.resting ? 0 : root.displayMode === "scene" ? 0.13 : 0.10)
        border.width: root.resting ? 0 : 1
        border.color: Qt.rgba(root.modeColor.r, root.modeColor.g, root.modeColor.b,
            root.priorityMode ? 0.56 : root.displayMode === "event" ? 0.38 : root.displayMode === "scene" ? 0.40 : 0.24)

        Behavior on color { enabled: root.morphMotionAllowed; ColorAnimation { duration: ValoraMotion.micro } }
        Behavior on border.color { enabled: root.morphMotionAllowed; ColorAnimation { duration: ValoraMotion.micro } }

        // Artwork is decoded only while the media state is visible. Keep
        // the existing status symbol as a fallback for missing/error covers.
        Image {
            id: mediaCover
            anchors.fill: parent
            anchors.margins: 1
            visible: root.albumArtAvailable && status === Image.Ready
            source: root.albumArtAvailable && root.visible && root.hostActive ? ValoraMedia.artUrl : ""
            sourceSize.width: 96
            sourceSize.height: 96
            asynchronous: true
            cache: true
            fillMode: Image.PreserveAspectCrop
        }

        ValoraDesktopVelaWidget {
            id: idleVela
            anchors.centerIn: parent
            width: parent.width - 3
            height: width
            visible: root.resting
            enabled: root.morphMotionAllowed
            Accessible.ignored: true
        }

        ValoraIcon {
            anchors.centerIn: parent
            visible: !root.resting && (!root.albumArtAvailable || mediaCover.status !== Image.Ready)
            text: root.showIndicators && root.gameplayRecording ? "screen_record" : root.displayIcon
            iconSize: root.priorityMode ? 16 : 15
            fill: root.mediaMode
                || ValoraContext.mode === "recording"
                || ValoraContext.mode === "privacy"
                || root.displayMode === "event"
                || root.timerMode || root.notificationMode || root.searchMode
                || root.displayMode === "scene" ? 1 : 0
            symbolWeight: root.priorityMode || root.displayMode === "event" || root.displayMode === "scene" ? 560 : 470
            color: root.modeColor

            Behavior on color { enabled: root.morphMotionAllowed; ColorAnimation { duration: ValoraMotion.micro } }
        }
    }

    Column {
        visible: !root.folded
        opacity: root.contentReveal
        anchors.left: iconPlate.right
        anchors.leftMargin: 9
        anchors.right: root.showIndicators ? statusIndicator.left : parent.right
        anchors.rightMargin: root.showIndicators ? 8 : 13
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: root.showProgress ? -2 : 0
        spacing: root.showDetail ? 1 : 0

        Text {
            width: parent.width
            // A compact Island can fit the timer but not its translated
            // prefix. Keep the seconds visible instead of eliding them.
            text: root.gameplayRecording && parent.width < titleMetrics.advanceWidth
                ? ValoraRecorder.elapsedText : root.displayTitle
            textFormat: Text.PlainText
            font.family: ValoraTheme.interfaceFont
            color: ValoraTheme.text
            font.pixelSize: ValoraTheme.typeLabel
            font.weight: root.priorityMode || root.displayMode === "event" || root.displayMode === "scene" ? Font.DemiBold : Font.Medium
            elide: Text.ElideRight
        }

        Text {
            width: parent.width
            visible: root.showDetail && text.length > 0
            text: root.displayDetail
            textFormat: Text.PlainText
            font.family: ValoraTheme.interfaceFont
            color: root.priorityMode || root.displayMode === "event" || root.displayMode === "scene"
                ? root.modeColor
                : ValoraTheme.textMuted
            opacity: root.priorityMode ? 0.90 : root.displayMode === "event" || root.displayMode === "scene" ? 0.82 : 1
            font.pixelSize: ValoraTheme.typeMicro
            elide: Text.ElideRight

            Behavior on color { enabled: root.morphMotionAllowed; ColorAnimation { duration: ValoraMotion.micro } }
        }
    }

    Item {
        id: statusIndicator
        objectName: "islandStatus"
        visible: root.showIndicators
        anchors {
            right: parent.right
            rightMargin: 10
            verticalCenter: parent.verticalCenter
        }
        readonly property bool fullTransport: root.mediaMode && !root.condensed && root.width >= 290
        readonly property bool fullTimerControls: root.timerMode && root.width >= 148
        width: root.mediaMode ? (fullTransport ? 92 : 30)
            : root.timerMode ? (fullTimerControls ? 62 : 30) : root.indicatorIsIcon ? 18 : 12
        height: root.mediaMode || root.timerMode ? 28 : 20
        z: 50

        Row {
            anchors.fill: parent
            visible: root.mediaMode && root.showIndicators
            spacing: 2

            ValoraIconButton {
                objectName: "islandPrevious"
                width: 29; height: 28
                buttonSize: 28; iconSize: 16
                visible: statusIndicator.fullTransport
                enabled: ValoraMedia.canGoPrevious
                transparentIdle: true
                icon: "skip_previous"
                Accessible.name: qsTr("Previous")
                onClicked: ValoraMedia.previous()
            }
            ValoraIconButton {
                objectName: "islandPlayback"
                width: 30; height: 28
                buttonSize: 28; iconSize: 16
                emphasized: true
                enabled: ValoraMedia.canTogglePlaying
                icon: ValoraMedia.isPlaying ? "pause" : "play_arrow"
                Accessible.name: ValoraMedia.isPlaying ? qsTr("Pause") : qsTr("Play")
                onClicked: ValoraMedia.togglePlaying()
            }
            ValoraIconButton {
                objectName: "islandNext"
                width: 29; height: 28
                buttonSize: 28; iconSize: 16
                visible: statusIndicator.fullTransport
                enabled: ValoraMedia.canGoNext
                transparentIdle: true
                icon: "skip_next"
                Accessible.name: qsTr("Next")
                onClicked: ValoraMedia.next()
            }
        }

        Row {
            anchors.fill: parent
            visible: root.timerMode && root.showIndicators
            spacing: 2

            ValoraIconButton {
                objectName: "islandFocusToggle"
                width: 30; height: 28
                buttonSize: 28; iconSize: 16
                emphasized: true
                icon: ValoraState.focusCounting ? "pause" : "play_arrow"
                Accessible.name: ValoraState.focusCounting ? qsTr("Pause") : qsTr("Start")
                onClicked: ValoraState.toggleFocus()
            }
            ValoraIconButton {
                objectName: "islandFocusReset"
                width: 30; height: 28
                buttonSize: 28; iconSize: 16
                visible: statusIndicator.fullTimerControls
                transparentIdle: true
                icon: "restart_alt"
                Accessible.name: qsTr("Reset")
                onClicked: ValoraState.resetFocus()
            }
        }

        Rectangle {
            visible: !root.indicatorIsIcon
            anchors.centerIn: parent
            width: root.priorityMode ? 3 : 6
            height: root.priorityMode ? 15 : 6
            radius: width / 2
            color: root.modeColor
            opacity: ValoraContext.mode === "idle" ? 0.38 : 0.88

            Behavior on width {
                enabled: root.morphMotionAllowed
                NumberAnimation { duration: ValoraMotion.shortDuration; easing.type: ValoraMotion.easeEmphasized }
            }
            Behavior on height {
                enabled: root.morphMotionAllowed
                NumberAnimation { duration: ValoraMotion.shortDuration; easing.type: ValoraMotion.easeEmphasized }
            }
            Behavior on color { enabled: root.morphMotionAllowed; ColorAnimation { duration: ValoraMotion.micro } }
            Behavior on opacity { enabled: root.morphMotionAllowed; NumberAnimation { duration: ValoraMotion.micro } }
        }

        ValoraIcon {
            visible: root.indicatorIsIcon && !root.mediaMode && !root.timerMode
            anchors.centerIn: parent
            text: root.indicatorIcon
            iconSize: root.gameplayRecording ? 14 : root.mediaMode ? 17 : 12
            fill: 1
            symbolWeight: 600
            color: root.gameplayRecording ? ValoraTheme.critical
                : root.timerMode || root.notificationMode || root.searchMode ? root.modeColor
                : root.sceneColor
            scale: root.morphMotionAllowed && recorderMouse.containsMouse && root.gameplayRecording ? 1.08 : 1

            Behavior on color { enabled: root.morphMotionAllowed; ColorAnimation { duration: ValoraMotion.micro } }
            Behavior on scale { enabled: root.morphMotionAllowed; NumberAnimation { duration: ValoraMotion.micro } }
        }

        MouseArea {
            id: recorderMouse
            anchors.fill: parent
            enabled: root.gameplayRecording
            hoverEnabled: enabled
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: ValoraRecorder.stop()
        }
    }

    Rectangle {
        id: progressTrack
        visible: root.showProgress
        anchors {
            left: iconPlate.right
            right: root.showIndicators ? statusIndicator.left : parent.right
            bottom: parent.bottom
            leftMargin: 9
            rightMargin: 8
            bottomMargin: 5
        }
        height: 3
        radius: height / 2
        color: ValoraTheme.surfaceSubtle

        Rectangle {
            width: parent.width * Math.max(0, Math.min(1, root.progressValue))
            height: parent.height
            radius: parent.radius
            color: root.modeColor

            Behavior on width {
                enabled: root.morphMotionAllowed
                NumberAnimation { duration: ValoraMotion.micro; easing.type: ValoraMotion.easeStandard }
            }
            Behavior on color { enabled: root.morphMotionAllowed; ColorAnimation { duration: ValoraMotion.micro } }
        }
    }

    MouseArea {
        id: mediaOpenArea
        objectName: "islandMediaBody"
        anchors.fill: parent
        anchors.rightMargin: root.showIndicators ? root.width - statusIndicator.x : 0
        z: 40
        enabled: root.mediaMode
        hoverEnabled: enabled
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: ValoraState.mediaOverlayOpen = true
    }

    TextMetrics {
        id: titleMetrics
        font.family: ValoraTheme.interfaceFont
        font.pixelSize: ValoraTheme.typeLabel
        font.weight: root.priorityMode || root.displayMode === "event" || root.displayMode === "scene" ? Font.DemiBold : Font.Medium
        text: root.displayTitle
    }
    TextMetrics {
        id: detailMetrics
        font.family: ValoraTheme.interfaceFont
        font.pixelSize: ValoraTheme.typeMicro
        text: root.displayDetail
    }
}
