pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import QtMultimedia
import Quickshell.Hyprland
import Quickshell.Io

import qs.modules.valora.config
import qs.modules.valora.services

Item {
    id: root

    required property var context
    readonly property date now: timeSource.now
    property bool entered: false

    readonly property bool cinema: ValoraConfig.lockStyle === "cinematic"
    readonly property bool minimal: ValoraConfig.lockStyle === "minimal"
    readonly property bool privateMode: ValoraConfig.lockPrivate || minimal
    readonly property bool compact: privateMode || cinema || width < 920 || height < 650
    readonly property bool motionAllowed: ValoraMotion.transformMotionEnabled
    property string outputName: ""
    readonly property string wallpaperSource: ValoraConfig.wallpaperPathForScreen(outputName) || ValoraPaths.defaultWallpaperPath
    readonly property string displayName: ValoraConfig.profileDisplayName.length > 0
        ? ValoraConfig.profileDisplayName
        : (ValoraPaths.username.length > 0 ? ValoraPaths.username : qsTr("User"))

    property string layoutName: ""
    Process {
        id: keyboard
        command: ["hyprctl", "-j", "devices"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const devices = JSON.parse(text).keyboards ?? []
                    const device = devices.find(item => item.main) ?? devices[0]
                    root.layoutName = device?.active_keymap ?? ""
                } catch (error) { root.layoutName = "" }
            }
        }
    }
    Connections {
        target: Hyprland
        function onRawEvent(event): void {
            if (event.name === "activelayout")
                keyboard.running = true
        }
    }
    Component.onCompleted: {
        Qt.callLater(() => root.entered = root.visible)
        keyboard.running = true
    }

    onVisibleChanged: entered = visible
    onMotionAllowedChanged: {
        if (!motionAllowed && failureAnimation.running) {
            failureAnimation.stop()
            failureTranslate.x = 0
        }
    }
    ValoraTimeSource {
        id: timeSource
        running: root.visible
    }

    Rectangle { anchors.fill: parent; color: ValoraTheme.surfaceDeep }
    readonly property bool videoWallpaper: ValoraWallpapers.isVideo(wallpaperSource)
    readonly property string poster: videoWallpaper ? ValoraWallpapers.generatedVideoPosterUrl(wallpaperSource) : ""
    Image {
        anchors.fill: parent
        // The password card has its own first frame, even when image decode
        // and shader compilation take longer than the entrance animation.
        readonly property bool softFocus: !ValoraMotion.conserving && !ValoraPerformance.gameModeActive
            && GraphicsInfo.api !== GraphicsInfo.Software
        layer.enabled: root.visible && status === Image.Ready && softFocus
        layer.effect: MultiEffect { blurEnabled: true; blur: root.cinema ? 0.12 : 0.46; blurMax: 36 }
        source: root.videoWallpaper ? root.poster : ValoraPaths.fileUrl(root.wallpaperSource)
        sourceSize: Qt.size(Math.max(1, root.width), Math.max(1, root.height))
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        opacity: status === Image.Ready ? 1 : 0
        scale: (root.entered && status === Image.Ready) || !root.motionAllowed ? 1 : 1.035
        Behavior on opacity {
            enabled: root.motionAllowed && root.visible
            NumberAnimation { duration: ValoraMotion.standard; easing.type: ValoraMotion.easeEnter }
        }
        Behavior on scale {
            enabled: root.motionAllowed && root.visible
            NumberAnimation { duration: ValoraMotion.relaxed * 2; easing.type: ValoraMotion.easeStandard }
        }
    }

    // A monitor can use a video that has never been opened in the picker.
    // Decode one still from that file without an audio output or a loop.
    Loader {
        anchors.fill: parent
        active: root.videoWallpaper && !root.poster && root.visible
        sourceComponent: VideoOutput {
            id: still
            fillMode: VideoOutput.PreserveAspectCrop
            MediaPlayer {
                source: ValoraPaths.fileUrl(root.wallpaperSource)
                videoOutput: still
                activeAudioTrack: -1
                onTracksChanged: activeAudioTrack = -1
                autoPlay: true
                onPositionChanged: value => {
                    if (value > 0 && playing)
                        pause()
                }
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(0.03, 0.04, 0.08, ValoraConfig.lockWallpaperDim * 0.65) }
            GradientStop { position: 0.45; color: Qt.rgba(0.03, 0.04, 0.08, ValoraConfig.lockWallpaperDim) }
            GradientStop { position: 1; color: Qt.rgba(0.03, 0.04, 0.08, Math.max(0.35, ValoraConfig.lockWallpaperDim)) }
        }
    }

    component Caption: Text {
        font.family: ValoraTheme.interfaceFont
        font.pixelSize: 13
        color: ValoraTheme.text
        elide: Text.ElideRight
        textFormat: Text.PlainText
    }

    component Tile: Rectangle {
        radius: ValoraTheme.radiusLarge
        color: ValoraTheme.surfaceRaised
        border.color: ValoraTheme.borderFaint
    }

    component Meter: Tile {
        id: meter
        required property string title
        required property string symbol
        required property string value
        required property real level
        property bool wide: false
        readonly property real fraction: Math.min(1, Math.max(0, level / 100))
        readonly property int inset: width < 150 ? 10 : 14
        Layout.columnSpan: wide ? 2 : 1
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 1
        Layout.preferredHeight: wide ? 0.6 : 1
        Rectangle {
            anchors { bottom: parent.bottom; left: parent.left; margins: 4 }
            width: Math.max(0, meter.width - 8) * (meter.wide ? meter.fraction : 1)
            height: Math.max(0, meter.height - 8) * (meter.wide ? 1 : meter.fraction)
            radius: Math.min(ValoraTheme.radius, height / 2, width / 2)
            color: ValoraTheme.accentSoft
            Behavior on height {
                enabled: meter.visible && root.motionAllowed && !meter.wide
                NumberAnimation { duration: ValoraMotion.standard; easing.type: ValoraMotion.easeStandard }
            }
            Behavior on width {
                enabled: meter.visible && root.motionAllowed && meter.wide
                NumberAnimation { duration: ValoraMotion.standard; easing.type: ValoraMotion.easeStandard }
            }
        }
        RowLayout {
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: meter.inset }
            spacing: 5
            ValoraIcon { text: meter.symbol; iconSize: 17; color: ValoraTheme.accent }
            Caption {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: meter.title
                color: ValoraTheme.textMuted
                font.pixelSize: meter.width < 150 ? ValoraTheme.typeClock : ValoraTheme.typeBody
            }
        }
        Caption {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: meter.inset }
            horizontalAlignment: Text.AlignRight
            text: meter.value
            font.pixelSize: 24
            minimumPixelSize: 15
            fontSizeMode: Text.HorizontalFit
            font.weight: Font.DemiBold
        }
    }

    Item {
        id: stage
        anchors.centerIn: parent
        width: Math.min(root.width - 36, root.compact ? 410 : 1216)
        height: root.compact ? Math.max(168, Math.min(root.minimal ? 298 : 460, root.height - 112)) : Math.min(520, root.height - 132)
        // Lay out the credential column once. Reveal the two slower panels
        // together without moving the field or changing its focus.
        readonly property real sideWidth: (stage.width - 100) / 3
        property real reveal: !root.compact && information.status === Loader.Ready
            && activity.status === Loader.Ready ? 1 : 0
        Behavior on reveal {
            enabled: root.motionAllowed && root.visible && !root.compact
            NumberAnimation { duration: ValoraMotion.enter; easing.type: ValoraMotion.easeEnter }
        }

        Rectangle {
            anchors.centerIn: parent
            width: root.compact ? stage.width : (credentials.width + 36) * (1 - stage.reveal) + stage.width * stage.reveal
            height: stage.height
            radius: 28
            color: Qt.alpha(ValoraTheme.surfaceDeep, root.cinema ? 0.75 : 0.94)
            border.color: ValoraTheme.borderStrong
        }

        // Never fade out credentials. Input and focus are usable while this
        // small translation settles or when the compositor skips a frame.
        anchors.verticalCenterOffset: root.entered || !root.motionAllowed ? 0 : 14
        Behavior on anchors.verticalCenterOffset {
            enabled: root.motionAllowed && root.visible
            NumberAnimation { duration: ValoraMotion.enter; easing.type: ValoraMotion.easeEnter }
        }

        Loader {
            id: information
            active: !root.compact && root.visible
            asynchronous: true
            opacity: stage.reveal * stage.reveal
            x: 22; y: 22
            width: stage.sideWidth
            height: stage.height - 44
            sourceComponent: ColumnLayout {
                id: left
                spacing: 14
                readonly property var stats: ValoraSystemInfo.lockStats
                readonly property var weather: ValoraWeather.result
                readonly property var hours: weather.hourly
                readonly property int hour: ValoraWeather.hourIndex(ValoraWeather.cityTime(root.now))
                readonly property bool showWeather: !!ValoraWeather.city && ValoraWeather.available
                Component.onCompleted: ValoraSystemInfo.lockReaders++
                Component.onDestruction: ValoraSystemInfo.lockReaders--

                // The lock cannot change location settings. Keep the space
                // useful offline and never initiate a location request here.
                ColumnLayout {
                    visible: !left.showWeather
                    Layout.fillWidth: true
                    Layout.preferredHeight: 116
                    spacing: 6
                    RowLayout {
                        spacing: 8
                        ValoraIcon { text: "calendar_month"; color: ValoraTheme.accent; iconSize: 19 }
                        Caption {
                            Layout.fillWidth: true
                            text: week.locale.standaloneMonthName(root.now.getMonth(), Locale.LongFormat)
                            font.capitalization: Font.Capitalize
                            font.pixelSize: ValoraTheme.typeTitle
                            font.weight: Font.DemiBold
                        }
                        Caption { text: root.now.getFullYear(); color: ValoraTheme.textMuted }
                    }
                    ValoraWeekStrip {
                        id: week
                        Layout.fillWidth: true
                        today: root.now
                        todayIndex: (today.getDay() + 6) % 7
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    visible: left.showWeather
                    Layout.preferredHeight: 116
                    spacing: 6
                    Column {
                        spacing: 5
                        ValoraIcon { text: ValoraWeather.symbol(left.hours?.weather_code?.[left.hour]); iconSize: 36; color: ValoraTheme.accent }
                        Caption { text: ValoraWeather.temperature || "—"; font.pixelSize: stage.sideWidth < 308 ? 24 : 30; font.weight: Font.DemiBold }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 15
                        Caption {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignRight
                            text: left.weather.city || ValoraWeather.city || qsTr("Weather")
                            font.weight: Font.DemiBold
                            font.pixelSize: 16
                        }
                        Row {
                            Layout.alignment: Qt.AlignRight
                            spacing: 5
                            Repeater {
                                model: left.hour < 0 || !left.showWeather ? 0 : (stage.width < 1100 ? 3 : 4)
                                delegate: Column {
                                    required property int index
                                    readonly property int slot: left.hour + (index + 1) * 3
                                    visible: !!left.hours?.time?.[slot]
                                    spacing: 6
                                    width: 43
                                    Caption { anchors.horizontalCenter: parent.horizontalCenter; font.pixelSize: 11; text: ValoraWeather.formatTemperature(left.hours?.temperature_2m?.[parent.slot]) }
                                    ValoraIcon { anchors.horizontalCenter: parent.horizontalCenter; iconSize: 18; color: ValoraTheme.accent; text: ValoraWeather.symbol(left.hours?.weather_code?.[parent.slot]) }
                                    Caption { anchors.horizontalCenter: parent.horizontalCenter; font.pixelSize: 10; color: ValoraTheme.textMuted; text: left.hours?.time?.[parent.slot]?.slice(-5) ?? "" }
                                }
                            }
                        }
                        Caption {
                            visible: left.hour < 0
                            Layout.alignment: Qt.AlignRight
                            color: ValoraTheme.textMuted
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignRight
                            text: qsTr("Forecast unavailable")
                        }
                    }
                }
                GridLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    columns: 2; columnSpacing: 10; rowSpacing: 10
                    Meter { title: qsTr("CPU"); symbol: "memory"; level: left.stats.cpu ?? 0; value: left.stats.cpu == null ? "—" : level + "%" }
                    Meter { title: qsTr("RAM"); symbol: "memory_alt"; level: left.stats.ram ?? 0; value: left.stats.memory == null ? "—" : left.stats.memory + " GiB" }
                    Meter {
                        visible: left.stats.temp != null
                        title: qsTr("Temperature")
                        symbol: "thermostat"
                        level: left.stats.temp ?? 0
                        value: level + "°"
                    }
                    Meter {
                        wide: left.stats.temp == null
                        title: qsTr("Disk")
                        symbol: "hard_drive"
                        level: left.stats.disk ?? 0
                        value: left.stats.disk == null ? "—" : level + "%"
                    }
                }
            }
        }

        Loader {
            id: activity
            active: !root.compact && root.visible
            asynchronous: true
            opacity: stage.reveal * stage.reveal
            width: stage.sideWidth
            height: stage.height - 44
            x: stage.width - width - 22; y: 22
            sourceComponent: ColumnLayout {
                spacing: 12
                Tile {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 10
                        RowLayout {
                            Caption { Layout.fillWidth: true; text: qsTr("Notifications"); font.weight: Font.DemiBold }
                            ValoraIcon { text: "lock"; iconSize: 16; color: ValoraTheme.accent }
                            Caption { text: ValoraNotifications.history.length }
                        }
                        Rectangle { Layout.fillWidth: true; height: 1; color: ValoraTheme.border }
                        Repeater {
                            model: ValoraNotifications.appNameList.slice(0, 4)
                            delegate: RowLayout {
                                required property string modelData
                                Layout.preferredHeight: 44
                                ValoraIcon { text: "notifications"; color: ValoraTheme.accent; iconSize: 19 }
                                Caption { Layout.fillWidth: true; text: parent.modelData }
                                Caption { text: ValoraNotifications.groupsByAppName[parent.modelData]?.count ?? 0 }
                            }
                        }
                        Item { Layout.fillHeight: true }
                        ValoraIcon {
                            visible: !ValoraNotifications.history.length
                            Layout.alignment: Qt.AlignHCenter
                            text: "notifications_none"; iconSize: 34; color: ValoraTheme.textMuted
                        }
                        Caption {
                            Layout.alignment: Qt.AlignHCenter
                            color: ValoraTheme.textMuted
                            text: ValoraNotifications.history.length ? qsTr("Unlock to read") : qsTr("No notifications")
                        }
                        Item { Layout.fillHeight: true }
                    }
                }
                RowLayout {
                    spacing: 12
                    Tile {
                        Layout.preferredWidth: ValoraMedia.available && stage.sideWidth >= 310 ? 72 : 48
                        Layout.preferredHeight: Layout.preferredWidth
                        ValoraIcon {
                            anchors.centerIn: parent
                            text: "music_note"
                            iconSize: 24
                            color: ValoraMedia.available ? ValoraTheme.accent : ValoraTheme.textMuted
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        Caption {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            text: ValoraMedia.title || qsTr("Nothing playing")
                            font.weight: ValoraMedia.available ? Font.DemiBold : Font.Normal
                            color: ValoraMedia.available ? ValoraTheme.text : ValoraTheme.textMuted
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                        }
                        ValoraPlaybackControls {
                            visible: ValoraMedia.available
                            buttonSize: 34
                            playSize: 34
                            playing: ValoraMedia.isPlaying
                            canGoPrevious: ValoraMedia.canGoPrevious
                            canTogglePlaying: ValoraMedia.canTogglePlaying
                            canGoNext: ValoraMedia.canGoNext
                            onPreviousRequested: ValoraMedia.previous()
                            onTogglePlayingRequested: ValoraMedia.togglePlaying()
                            onNextRequested: ValoraMedia.next()
                        }
                    }
                }
            }
        }

        ColumnLayout {
            id: credentials
            anchors.centerIn: parent
            width: root.compact ? stage.width - 36 : stage.sideWidth
            spacing: 12
            Rectangle {
                visible: stage.height >= 368 && !root.minimal
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: Math.min(142, stage.height - (root.cinema ? 306 : 276))
                Layout.preferredHeight: Layout.preferredWidth
                radius: width / 2
                color: ValoraTheme.accentSoft
                border.color: ValoraTheme.accentBorder
                Image {
                    id: avatar
                    anchors.fill: parent
                    anchors.margins: 4
                    source: root.privateMode ? "" : ValoraPaths.fileUrl(ValoraConfig.profileAvatarPath)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    layer.enabled: status === Image.Ready
                    layer.effect: MultiEffect { maskEnabled: true; maskSource: avatarMask }
                }
                Rectangle { id: avatarMask; anchors.fill: avatar; radius: width / 2; visible: false; layer.enabled: avatar.status === Image.Ready }
                ValoraDesktopVelaWidget {
                    anchors.centerIn: parent
                    visible: avatar.status !== Image.Ready
                    width: 154
                    height: 138
                    scale: parent.width / 212
                    flutter: arrival.running
                    Timer {
                        id: arrival
                        running: root.entered && root.motionAllowed && avatar.visible && avatar.status !== Image.Ready
                        interval: 3800
                    }
                }
            }
            Caption {
                Layout.alignment: Qt.AlignHCenter
                visible: stage.height >= 240
                text: Qt.formatTime(root.now, ValoraConfig.barClock24Hour ? "HH:mm" : "h:mm AP")
                font.pixelSize: root.cinema && stage.height >= 420 ? 66 : 42; font.weight: root.cinema ? Font.Light : Font.DemiBold
            }
            Caption {
                visible: stage.height >= 280
                Layout.alignment: Qt.AlignHCenter
                text: Qt.locale(ValoraLocale.language).toString(root.now, "dddd, d MMMM")
                color: ValoraTheme.textMuted
            }
            Caption {
                visible: !root.privateMode
                Layout.fillWidth: true
                Layout.topMargin: stage.height > 320 ? 10 : 0
                horizontalAlignment: Text.AlignHCenter
                text: root.privateMode ? "" : root.displayName
                font.weight: Font.DemiBold
                font.pixelSize: 15
            }

            ValoraSurface {
                id: passwordBox
                Layout.fillWidth: true
                Layout.preferredHeight: 52
                surfaceRadius: 14
                raised: false
                hovered: passwordInput.activeFocus
                showSheen: false
                border.color: root.context.showFailure ? ValoraTheme.critical
                    : passwordInput.activeFocus ? ValoraTheme.accentBorder : ValoraTheme.border
                transform: Translate { id: failureTranslate; x: 0 }
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 15
                    anchors.rightMargin: 7
                    spacing: 9
                    ValoraIcon {
                        text: root.context.showFailure ? "lock_reset" : "lock"
                        iconSize: 18
                        fill: root.context.showFailure ? 1 : 0
                        symbolWeight: root.context.showFailure ? 560 : 430
                        color: root.context.showFailure ? ValoraTheme.critical : ValoraTheme.textMuted
                        Behavior on color { ColorAnimation { duration: ValoraMotion.micro } }
                    }
                    TextInput {
                        id: passwordInput
                        objectName: "lockPassword"
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.preferredHeight: 38
                        verticalAlignment: TextInput.AlignVCenter
                        Accessible.name: qsTr("Password")
                        text: root.context.currentText
                        color: ValoraTheme.text
                        selectionColor: ValoraTheme.accentSoft
                        selectedTextColor: ValoraTheme.text
                        echoMode: TextInput.Password
                        passwordCharacter: "●"
                        passwordMaskDelay: 0
                        inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                        font.family: ValoraTheme.interfaceFont
                        font.pixelSize: 15
                        clip: true
                        activeFocusOnTab: enabled
                        enabled: !root.context.unlockInProgress
                        onTextEdited: root.context.currentText = text
                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Escape) {
                                root.context.currentText = ""
                                event.accepted = true
                            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                root.context.tryUnlock()
                                event.accepted = true
                            }
                        }
                        Component.onCompleted: forceActiveFocus()
                        Caption {
                            anchors.fill: parent
                            anchors.leftMargin: 4
                            visible: !passwordInput.length && !passwordInput.preeditText && !root.context.unlockInProgress
                            verticalAlignment: Text.AlignVCenter
                            text: qsTr("Password")
                            color: ValoraTheme.textMuted
                        }
                    }
                    Caption {
                        visible: root.layoutName.length > 0
                        Layout.maximumWidth: 74
                        text: root.layoutName
                        font.pixelSize: 11
                        color: ValoraTheme.textMuted
                    }
                    ValoraIconButton {
                        Accessible.role: Accessible.Button
                        Accessible.name: qsTr("Unlock")
                        Accessible.onPressAction: if (enabled) root.context.tryUnlock()
                        buttonSize: 39
                        iconSize: 18
                        icon: root.context.unlockInProgress ? "hourglass_top" : "arrow_forward"
                        emphasized: !root.context.unlockInProgress && root.context.currentText.length > 0
                        transparentIdle: !emphasized
                        showSheen: false
                        enabled: !root.context.unlockInProgress && root.context.currentText.length > 0
                        onClicked: root.context.tryUnlock()
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                opacity: root.context.showFailure || root.context.fingerprintsConfigured || root.context.unlockInProgress ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: ValoraMotion.micro } }
                spacing: 8
                ValoraIcon {
                    text: root.context.showFailure ? "error" : root.context.fingerprintsConfigured ? "fingerprint" : "shield_lock"
                    iconSize: 16
                    fill: root.context.showFailure ? 1 : 0
                    symbolWeight: 500
                    color: root.context.showFailure ? ValoraTheme.critical
                        : root.context.fingerprintsConfigured ? ValoraTheme.accent : ValoraTheme.textMuted
                }
                Caption {
                    Layout.fillWidth: true
                    text: root.context.showFailure
                        ? qsTr("Authentication failed. Check your password and try again.")
                        : root.context.unlockInProgress
                            ? qsTr("Checking your credentials…")
                            : root.context.fingerprintsConfigured
                                ? qsTr("Fingerprint sensor is ready")
                                : ""
                    color: root.context.showFailure ? ValoraTheme.critical : ValoraTheme.textMuted
                    font.pixelSize: 11
                    wrapMode: Text.WordWrap
                    Behavior on color { ColorAnimation { duration: ValoraMotion.micro } }
                }
            }
        }
    }

    Row {
        id: powerActions
        readonly property var current: suspendButton.hovered ? suspendButton
            : rebootButton.hovered ? rebootButton : shutdownButton.hovered ? shutdownButton : null
        visible: root.height >= 270
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 16
        spacing: 6
        Caption {
            visible: root.width > 550 && !!powerActions.current
            anchors.verticalCenter: parent.verticalCenter
            text: powerActions.current?.hint ?? ""
            color: "#fafafa"
            font.pixelSize: 12
            style: Text.Raised
            styleColor: "#66101218"
        }
        SystemButton {
            id: suspendButton
            holdMs: 1100
            label: qsTr("Sleep")
            icon: "bedtime"
            onTriggered: ValoraSession.suspend()
        }
        SystemButton {
            id: rebootButton
            holdMs: 1375
            label: qsTr("Reboot")
            icon: "restart_alt"
            danger: true
            onTriggered: ValoraSession.reboot()
        }
        SystemButton {
            id: shutdownButton
            holdMs: 2000
            label: qsTr("Shutdown")
            icon: "power_settings_new"
            danger: true
            onTriggered: ValoraSession.poweroff()
        }
    }

    Connections {
        target: root.context

        function onShouldRefocus(): void {
            passwordInput.forceActiveFocus()
        }

        function onShowFailureChanged(): void {
            if (!root.context.showFailure)
                return
            if (root.motionAllowed)
                failureAnimation.restart()
            else
                failureTranslate.x = 0
        }
    }

    SequentialAnimation {
        id: failureAnimation
        running: false
        NumberAnimation { target: failureTranslate; property: "x"; to: -7; duration: 55 }
        NumberAnimation { target: failureTranslate; property: "x"; to: 7; duration: 70 }
        NumberAnimation { target: failureTranslate; property: "x"; to: -4; duration: 60 }
        NumberAnimation { target: failureTranslate; property: "x"; to: 4; duration: 55 }
        NumberAnimation { target: failureTranslate; property: "x"; to: 0; duration: 50 }
    }

    component SystemButton: ValoraSurface {
        id: control
        required property string icon
        required property int holdMs
        required property string label
        readonly property string hint: label + " · " + qsTr("Hold for %1 s").arg(holdMs / 1000)
        property bool danger: false
        signal triggered()

        width: 40
        height: 40
        surfaceRadius: 12
        idleColor: ValoraTheme.surfaceRaised
        showSheen: false
        interactive: true
        feedback: danger ? "confirm" : "tap"
        hovered: pointer.containsMouse || pointer.activeFocus
        pressed: pointer.pressed || pointer.charging
        hoverScale: 1
        pressedScale: 1
        activeFocusOnTab: false
        border.color: control.danger && control.hovered ? ValoraTheme.critical
            : control.hovered || control.pressed ? ValoraTheme.borderStrong : ValoraTheme.border

        ValoraIcon {
            anchors.centerIn: parent
            text: control.icon
            iconSize: 18
            fill: control.hovered || control.activeFocus ? 1 : 0
            symbolWeight: control.pressed ? 560 : control.hovered || control.activeFocus ? 520 : 430
            color: control.danger && (control.hovered || control.activeFocus)
                ? ValoraTheme.critical
                : control.hovered || control.activeFocus ? ValoraTheme.text : ValoraTheme.textMuted

            Behavior on color { ColorAnimation { duration: ValoraMotion.micro } }
        }

        ValoraHoldArea {
            id: pointer
            anchors.fill: parent
            holdMs: control.holdMs
            ink: control.danger ? ValoraTheme.critical : ValoraTheme.accent
            animateFill: ValoraMotion.transformMotionEnabled
            corner: control.surfaceRadius
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: control.hint
            onCommitted: control.triggered()
        }
    }
}
