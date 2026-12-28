pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import qs.modules.valora.config

Item {
    id: root

    required property var effects
    required property string previewSource
    signal chosen(string effectId)

    readonly property bool randomMode: ValoraConfig.wallpaperTransitionMode === "random"
    readonly property int selected: Math.max(0, effects.findIndex(effect => effect.id === ValoraConfig.wallpaperTransitionEffect))
    readonly property int initialIndex: randomMode ? 0 : selected
    readonly property bool tiny: width < 494
    readonly property bool compact: width < 673 || height < 400
    readonly property int duration: ValoraMotion.transformMotionEnabled
        ? Math.round(ValoraConfig.wallpaperTransitionDuration * ValoraTheme.motionScale) : 0
    readonly property bool playable: visible && duration > 0 && previewSource !== ""
    property int sampleIndex: -1
    readonly property var sample: effects[sampleIndex >= 0 ? sampleIndex : initialIndex]
    property real progress: 1

    function focusControl(key: string): void {
        if (key === "wallpaperTransitionMode") randomSwitch.forceActiveFocus()
        else if (key === "wallpaperTransitionStrength") strengthControl.focusSlider()
        else if (key === "wallpaperTransitionDuration") timeControl.focusSlider()
        else {
            grid.currentIndex = root.initialIndex
            grid.positionViewAtIndex(root.initialIndex, GridView.Contain)
            grid.forceActiveFocus()
        }
    }

    function play(index: int): void {
        if (index < 0 || index >= effects.length) return
        root.sampleIndex = index
        if (root.playable) delay.restart()
    }

    function select(index: int): void {
        if (index < 0 || index >= effects.length) return
        grid.currentIndex = index
        root.chosen(effects[index].id)
        root.play(index)
    }

    onPlayableChanged: if (!playable) {
        delay.stop()
        reveal.stop()
        root.progress = 1
    }

    // The sample shares the desktop renderer. Scrubbing through a row of
    // effects only starts the last preview and never changes the wallpaper.
    Timer {
        id: delay
        interval: 115
        onTriggered: if (root.playable) reveal.restart()
    }
    NumberAnimation {
        id: reveal
        target: root
        property: "progress"
        from: 0
        to: 1
        duration: root.duration
        easing.type: Easing.InOutCubic
    }

    ColumnLayout {
        width: ValoraTheme.settingsWidth(root.width)
        x: (root.width - width) / 2
        y: 8
        height: root.height - 18
        spacing: ValoraTheme.spacing

        RowLayout {
            Layout.fillWidth: true
            Layout.maximumHeight: root.compact ? 128 : 158
            spacing: ValoraTheme.spacingLarge
            Rectangle {
                id: stage
                visible: !root.tiny
                Layout.preferredWidth: Math.min(358, root.width * (root.compact ? 0.32 : 0.39))
                Layout.preferredHeight: root.compact ? 124 : 152
                Layout.maximumHeight: root.compact ? 124 : 152
                color: ValoraTheme.accentSecondary
                gradient: Gradient {
                    GradientStop { position: 0; color: ValoraTheme.accentSecondary }
                    GradientStop { position: 1; color: ValoraTheme.surfaceDeep }
                }
                ValoraWallpaperTransitionEffect {
                    anchors.fill: parent
                    source: stage.visible ? root.previewSource : ""
                    effectType: root.sample?.id ?? "fade"
                    strength: ValoraConfig.wallpaperTransitionStrength
                    progress: root.progress
                }
                ValoraIcon {
                    visible: root.previewSource === ""
                    anchors.centerIn: parent
                    text: "wallpaper"
                    iconSize: 24
                    color: ValoraTheme.text
                }
                ValoraSettingsAction {
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.margins: 9
                    width: Math.min(implicitWidth, stage.width - 18)
                    dense: true
                    label: root.sample?.title ?? ""
                    icon: "replay"
                    visible: root.playable
                    emphasized: true
                    Accessible.name: qsTr("Replay transition")
                    onTriggered: root.play(root.sampleIndex < 0 ? root.initialIndex : root.sampleIndex)
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 5
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Text {
                        id: randomLabel
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: qsTr("Random transitions")
                        color: ValoraTheme.text
                        wrapMode: Text.Wrap
                        font.family: ValoraTheme.interfaceFont
                        font.weight: Font.DemiBold
                        font.pixelSize: ValoraTheme.typeBody + 1
                    }
                    ValoraSwitch {
                        id: randomSwitch
                        objectName: "wallpaperTransitionMode"
                        checked: root.randomMode
                        Accessible.name: randomLabel.text
                        onToggled: value => ValoraConfig.wallpaperTransitionMode = value ? "random" : "custom"
                    }
                }
                SettingSlider {
                    id: timeControl
                    Layout.fillWidth: true
                    title: qsTr("Transition duration")
                    display: qsTr("%1 ms").arg(ValoraConfig.wallpaperTransitionDuration)
                    value: ValoraConfig.wallpaperTransitionDuration
                    name: "wallpaperTransitionDuration"
                    maximum: 3000
                    step: 50
                    onMoved: v => {
                        ValoraConfig.wallpaperTransitionDuration = Math.round(v)
                        root.play(root.selected)
                    }
                }
                SettingSlider {
                    id: strengthControl
                    Layout.fillWidth: true
                    title: qsTr("Effect strength")
                    display: Math.round(ValoraConfig.wallpaperTransitionStrength * 100) + "%"
                    value: ValoraConfig.wallpaperTransitionStrength
                    name: "wallpaperTransitionStrength"
                    maximum: 1
                    step: 0.01
                    onMoved: v => {
                        ValoraConfig.wallpaperTransitionStrength = v
                        root.play(root.selected)
                    }
                }
            }
        }

        Text {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            text: !root.duration ? qsTr("Transitions are paused. Check motion settings and duration.")
                : root.randomMode ? qsTr("Select one effect to use it for every wallpaper.")
                : root.effects[root.selected].title + "  ·  " + (root.effects[root.selected].detail !== root.effects[root.selected].title
                    ? root.effects[root.selected].detail : qsTr("Selected transition"))
            wrapMode: Text.Wrap
            color: ValoraTheme.textMuted
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: ValoraTheme.typeClock
        }

        GridView {
            id: grid
            objectName: "transition-grid"
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 40
            readonly property int columns: Math.max(2, Math.floor((width - 10) / 166))
            cellWidth: Math.floor((width - 10) / columns)
            cellHeight: root.compact ? 42 : 50
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            activeFocusOnTab: true
            keyNavigationEnabled: true
            currentIndex: root.initialIndex
            model: root.effects
            highlightMoveDuration: 0
            Controls.ScrollBar.vertical: Controls.ScrollBar { policy: Controls.ScrollBar.AsNeeded }
            onCurrentIndexChanged: if (activeFocus) root.play(currentIndex)
            Keys.onReturnPressed: root.select(currentIndex)
            Keys.onEnterPressed: root.select(currentIndex)
            Keys.onSpacePressed: root.select(currentIndex)
            Keys.onPressed: event => {
                if (event.key !== Qt.Key_Home && event.key !== Qt.Key_End) return
                currentIndex = event.key === Qt.Key_Home ? 0 : count - 1
                event.accepted = true
            }
            delegate: ValoraSettingsAction {
                required property int index
                required property var modelData
                objectName: "effect-" + modelData.id
                width: grid.cellWidth - 6
                height: grid.cellHeight - 6
                activeFocusOnTab: false
                Accessible.role: Accessible.RadioButton
                Accessible.checked: emphasized
                Accessible.description: modelData.detail
                label: modelData.title
                icon: modelData.icon
                emphasized: !root.randomMode && root.selected === index
                border.width: GridView.isCurrentItem && grid.activeFocus ? 2 : 1
                border.color: GridView.isCurrentItem && grid.activeFocus
                    ? (emphasized ? ValoraTheme.accentInk : ValoraTheme.accent)
                    : hovered ? ValoraTheme.borderStrong : ValoraTheme.borderFaint
                onHoveredChanged: if (hovered) root.play(index)
                onTriggered: {
                    grid.forceActiveFocus()
                    root.select(index)
                }
            }
        }
    }

    component SettingSlider: ColumnLayout {
        id: setting
        required property string title
        required property string display
        required property string name
        required property real maximum
        required property real step
        required property real value
        signal moved(real v)
        function focusSlider(): void { slider.forceActiveFocus() }
        spacing: 0
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Text {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: setting.title
                color: ValoraTheme.text
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeClock
                elide: Text.ElideRight
            }
            Text {
                text: setting.display
                color: ValoraTheme.accent
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeClock
                font.weight: Font.DemiBold
            }
        }
        ValoraSlider {
            id: slider
            objectName: setting.name
            Layout.fillWidth: true
            Layout.preferredHeight: root.compact ? 25 : 30
            from: 0
            to: setting.maximum
            stepSize: setting.step
            value: setting.value
            Accessible.name: setting.title
            onMoved: v => setting.moved(v)
        }
    }
}
