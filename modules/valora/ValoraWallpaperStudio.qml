pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts

import qs.modules.valora.config
import qs.modules.valora.services

Item {
    id: root

    property string outputName: ""
    readonly property string currentPath: ValoraConfig.wallpaperPathForScreen(root.outputName) || ValoraPaths.defaultWallpaperPath
    readonly property bool currentIsVideo: ValoraWallpapers.isVideo(root.currentPath)
    readonly property string currentPreviewSource: root.currentIsVideo
        ? ValoraWallpapers.generatedVideoPosterUrl(root.currentPath)
        : ValoraPaths.fileUrl(root.currentPath)
    readonly property var transitionEffects: [
        { id: "wave", icon: "waves", title: qsTr("Silk wave"), detail: qsTr("A flowing edge") },
        { id: "lens", icon: "lens_blur", title: qsTr("Lens"), detail: qsTr("A ring of refracted light") },
        { id: "blinds", icon: "blinds", title: qsTr("Glass blinds"), detail: qsTr("Staggered vertical strips") },
        { id: "swipe", icon: "north_east", title: qsTr("Diagonal"), detail: qsTr("Diagonal") },
        { id: "paint", icon: "brush", title: qsTr("Brush"), detail: qsTr("Brush") },
        { id: "clock", icon: "schedule", title: qsTr("Clock"), detail: qsTr("Clock") },
        { id: "hex", icon: "hexagon", title: qsTr("Honeycomb"), detail: qsTr("Honeycomb") },
        { id: "ink", icon: "ink_pen", title: qsTr("Ink"), detail: qsTr("Ink") },
        { id: "spiral", icon: "cyclone", title: qsTr("Spiral"), detail: qsTr("Spiral") },
        { id: "curtain", icon: "curtains", title: qsTr("Curtains"), detail: qsTr("Curtains") },
        { id: "diamond", icon: "diamond", title: qsTr("Diamond"), detail: qsTr("Diamond") },
        { id: "tide", icon: "water", title: qsTr("Tide"), detail: qsTr("Tide") },
        { id: "petals", icon: "local_florist", title: qsTr("Petals"), detail: qsTr("Petals") },
        { id: "prism", icon: "change_history", title: qsTr("Prism"), detail: qsTr("Prism") },
        { id: "ripple", icon: "water_drop", title: qsTr("Ripples"), detail: qsTr("Ripples") },
        { id: "shutter", icon: "camera", title: qsTr("Shutter"), detail: qsTr("Shutter") },
        { id: "rain", icon: "rainy", title: qsTr("Rain"), detail: qsTr("Rain") },
        { id: "zoom", icon: "zoom_in", title: qsTr("Zoom"), detail: qsTr("Gentle camera movement") },
        { id: "fade", icon: "gradient", title: qsTr("Fade"), detail: qsTr("A quiet crossfade") },
        { id: "wipe", icon: "keyboard_double_arrow_right", title: qsTr("Wipe"), detail: qsTr("Reveal from left to right") },
        { id: "circle", icon: "circle", title: qsTr("Circle"), detail: qsTr("Expand from the center") },
        { id: "dissolve", icon: "grain", title: qsTr("Dissolve"), detail: qsTr("Break into soft pixel blocks") }
    ]



    function chooseWallpaper(): void {
        ValoraState.setPrimaryOpen("wallpaper", true)
    }

    function chooseDirectory(): void {
        ValoraSettingsRouter.showDialog(directoryDialog)
    }

    function selectEffect(effectId: string): void {
        ValoraConfig.wallpaperTransitionEffect = effectId
        ValoraConfig.wallpaperTransitionMode = "custom"
    }

    FolderDialog {
        id: directoryDialog
        title: qsTr("Choose wallpaper directory")
        onAccepted: ValoraWallpapers.setDirectory(ValoraWallpapers.cleanPath(selectedFolder))
    }

    property string highlightedControl: ""

    function goTo(control: string): void {
        transitions = ["transition", "wallpaperTransitionMode", "wallpaperTransitionDuration",
            "wallpaperTransitionEffect", "wallpaperTransitionStrength"].includes(control)
        highlightedControl = control
        Qt.callLater(() => {
            if (root.highlightedControl !== control)
                return
            page.item?.focusControl(control)
            flash.restart()
        })
    }

    Timer {
        id: flash
        interval: 1300
        onTriggered: root.highlightedControl = ""
    }

    property bool transitions: false


    ValoraSettingsTabs {
        id: tabs
        anchors.horizontalCenter: parent.horizontalCenter
        y: 8
        width: Math.min(parent.width - 24, 540)
        labels: [qsTr("Library"), qsTr("Transitions")]
        currentIndex: root.transitions ? 1 : 0
        onChosen: index => root.transitions = index === 1
    }

    Loader {
        id: page
        anchors.fill: parent
        anchors.topMargin: 54
        sourceComponent: root.transitions ? transitionPage : libraryPage
    }

    Component {
        id: transitionPage
        ValoraWallpaperTransitions {
            effects: root.transitionEffects
            previewSource: root.currentPreviewSource
            onChosen: effectId => root.selectEffect(effectId)
        }
    }

    Component {
        id: libraryPage

        Flickable {
            id: scroller
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
            contentWidth: width
            contentHeight: studioColumn.implicitHeight + 28
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            function focusControl(control: string): void {
                const index = pickerOptions.model.findIndex(entry => entry.key === control)
                const target = index >= 0 ? pickerOptions.itemAt(index)
                    : control === "wallpaperDirectory" ? directoryCard : pickerHeading
                const top = (target ?? pickerHeading).mapToItem(studioColumn, 0, 0).y
                contentY = Math.max(0, Math.min(top, contentHeight - height))
                if (control === "wallpaperDirectory") directoryAction.forceActiveFocus()
                else if (control === "wallpaperPickerStyle") {
                    const selected = ["classic", "grid", "gallery"].indexOf(ValoraConfig.wallpaperPickerStyle)
                    styles.itemAt(Math.max(0, selected))?.forceActiveFocus()
                } else target?.forceActiveFocus()
            }

            ColumnLayout {
                id: studioColumn
                width: ValoraTheme.settingsWidth(scroller.width)
                x: (scroller.width - width) / 2
                y: 10
                spacing: ValoraTheme.spacing
                ValoraWallpaperHero {
                    Layout.fillWidth: true
                    wallpaperName: root.currentPath.split("/").pop() ?? ""
                    previewSource: root.currentPreviewSource
                    video: root.currentIsVideo
                    onChooseRequested: root.chooseWallpaper()
                    onEditColorsRequested: ValoraSettingsRouter.request("themes", "")
                }

                ValoraSurface {
                    id: directoryCard
                    active: root.highlightedControl === "wallpaperDirectory"
                    Layout.fillWidth: true
                    implicitHeight: Math.max(62, location.implicitHeight + 20)
                    surfaceRadius: ValoraTheme.radiusLarge
                    idleColor: ValoraTheme.surfaceDeep
                    showSheen: false
                    RowLayout {
                        id: location
                        width: parent.width - 26
                        anchors.centerIn: parent
                        spacing: ValoraTheme.spacing
                        ValoraIcon {
                            visible: location.width > 416
                            text: "folder_open"
                            iconSize: 20
                            color: ValoraTheme.accent
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: 3
                            Text {
                                Layout.fillWidth: true
                                text: qsTr("Wallpaper directory")
                                color: ValoraTheme.text
                                font.family: ValoraTheme.interfaceFont
                                font.pixelSize: ValoraTheme.typeBody
                                font.weight: Font.DemiBold
                                wrapMode: Text.Wrap
                            }
                            Text {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: ValoraWallpapers.effectiveDirectory
                                color: ValoraTheme.textMuted
                                font.family: ValoraTheme.interfaceFont
                                font.pixelSize: ValoraTheme.typeClock
                                elide: Text.ElideMiddle
                                textFormat: Text.PlainText
                            }
                        }
                        ValoraSettingsAction {
                            id: directoryAction
                            dense: true
                            label: qsTr("Choose folder")
                            icon: "folder"
                            onTriggered: root.chooseDirectory()
                        }
                    }
                }

                Text {
                    id: pickerHeading
                    Layout.topMargin: 4
                    font.family: ValoraTheme.interfaceFont
                    text: qsTr("Wallpaper picker")
                    font.pixelSize: ValoraTheme.typeBody + 1
                    font.weight: Font.DemiBold
                    color: ValoraTheme.text
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Repeater {
                        id: styles
                        model: [qsTr("Classic"), qsTr("Grid"), qsTr("Gallery")]
                        delegate: ValoraSurface {
                            id: styleCard
                            required property int index
                            required property string modelData
                            readonly property string styleKey: ["classic", "grid", "gallery"][index]
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            Layout.preferredHeight: Math.min(128, Math.max(100, studioColumn.width * 0.14))
                            surfaceRadius: ValoraTheme.radiusSmall
                            active: ValoraConfig.wallpaperPickerStyle === styleKey
                            hovered: styleMouse.containsMouse || activeFocus
                            activeFocusOnTab: true
                            KeyNavigation.left: styles.itemAt(index - 1)
                            KeyNavigation.right: styles.itemAt(index + 1)
                            border.color: activeFocus ? ValoraTheme.accent : active ? ValoraTheme.accentBorder : ValoraTheme.borderFaint
                            border.width: activeFocus ? 2 : 1
                            Accessible.role: Accessible.RadioButton
                            Accessible.name: modelData
                            Accessible.checked: active
                            function choose(): void { ValoraConfig.wallpaperPickerStyle = styleKey }
                            Keys.onSpacePressed: choose()
                            Keys.onReturnPressed: choose()
                            Accessible.onPressAction: choose()
                            Rectangle {
                                id: sample
                                anchors { fill: parent; margins: 6; bottomMargin: 30 }
                                color: ValoraTheme.surfaceDeep
                                radius: 8
                                clip: true
                                readonly property int columns: Math.max(2, Math.min(8, ValoraConfig.wallpaperColumns))
                                readonly property bool gridMode: styleCard.index === 1
                                readonly property bool classicMode: styleCard.index === 0
                                Repeater {
                                    model: sample.gridMode ? sample.columns * 3 : 5
                                    delegate: Rectangle {
                                        required property int index
                                        id: miniTile
                                        readonly property int distance: Math.abs(index - 2)
                                        readonly property real slotWidth: sample.width / 5
                                        width: sample.gridMode ? Math.max(1, sample.width / sample.columns - 4)
                                            : slotWidth * (index === 2 ? 1.52 : 0.94)
                                        height: sample.gridMode ? sample.height / 3 - 4
                                            : sample.height * (0.88 - distance * 0.14)
                                        x: sample.gridMode ? index % sample.columns * sample.width / sample.columns + 2
                                            : (index + 0.5) * slotWidth - width / 2
                                        y: sample.gridMode ? Math.floor(index / sample.columns) * sample.height / 3 + 2
                                            : (sample.height - height) / 2
                                        z: sample.gridMode ? 0 : 3 - distance
                                        radius: 3
                                        transform: Shear { xFactor: sample.classicMode ? -0.28 : 0; origin.y: miniTile.height / 2 }
                                        gradient: Gradient {
                                            GradientStop { position: 0; color: styleCard.active ? ValoraTheme.accent : ValoraTheme.textMuted }
                                            GradientStop { position: 1; color: styleCard.active ? ValoraTheme.accentSecondary : ValoraTheme.surfaceBright }
                                        }
                                        opacity: sample.gridMode ? 0.8 : 1 - distance * 0.24
                                    }
                                }
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 8
                                font.family: ValoraTheme.interfaceFont
                                text: styleCard.modelData
                                font.pixelSize: ValoraTheme.typeClock
                                color: ValoraTheme.text
                            }
                            MouseArea {
                                id: styleMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: styleCard.choose()
                            }
                        }
                    }
                }

                Repeater {
                    id: pickerOptions
                    model: ValoraSettingsPageRegistry.sectionEntries("wallpapers")
                    delegate: ValoraSettingsControlRow {
                        required property var modelData
                        Layout.fillWidth: true
                        standalone: true
                        entry: modelData
                        highlighted: modelData.key === root.highlightedControl
                    }
                }
            }
        }
    }
}
