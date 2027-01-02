pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.modules.valora.config
import "ValoraColor.js" as ColorUtils

// A read-only audition of the selected wallpaper with the saved desktop
// style. No real network/audio/launcher actions or extra video decoder.
Item {
    id: root
    required property string previewSource
    required property string wallpaperName
    required property bool video
    property bool videoPaused: false
    required property bool globalSelection
    required property bool palettePending
    required property bool paletteFailed
    required property var samplePalette
    required property real outputAspect
    required property bool canApply
    property string panel: "control"
    signal back()
    signal apply()
    signal toggleVideo()

    readonly property bool adaptive: globalSelection && ValoraConfig.wallpaperAdaptiveTheme
    readonly property var roles: root.samplePalette?.palettes?.[ValoraTheme.dark ? "dark" : "light"] ?? ({})
    readonly property bool sampled: Boolean(root.samplePalette?.primary)
    readonly property bool haveRoles: Boolean(root.roles.primary && root.roles.surface)

    function role(key: string, current: color, preset: color): color {
        const manual = ValoraTheme.styleValue("materialOverrides", ({}))?.[key]
        if (/^#[0-9a-fA-F]{6}$/.test(String(manual ?? "")))
            return manual
        if (!adaptive || !sampled)
            return current
        const value = haveRoles ? String(roles[key] ?? "") : ""
        return /^#[0-9a-fA-F]{6}$/.test(value) ? value : preset
    }

    property color field: role("background", ValoraTheme.background, ValoraTheme.presetBackground)
    function surfaceRole(key: string, current: color, preset: color): color {
        const chosen = role(key, current, preset)
        return Qt.rgba(chosen.r, chosen.g, chosen.b, current.a)
    }

    property color card: surfaceRole("surface_container", ValoraTheme.surfaceRaised, ValoraTheme.presetSurfaceRaised)
    property color deep: surfaceRole("surface_container_lowest", ValoraTheme.surfaceDeep, ValoraTheme.presetSurfaceDeep)
    property color accent: role("primary", ValoraTheme.accent, ValoraTheme.presetAccent)
    property color secondary: role("secondary", ValoraTheme.accentSecondary, ValoraTheme.activePreset.accentSecondary)
    property color edge: role("outline", ValoraTheme.borderStrong, ValoraTheme.presetBorderStrong)
    readonly property color ink: ColorUtils.accessibleForeground(Qt.tint(field, card), role("on_surface", ValoraTheme.text, ValoraTheme.activePreset.text))
    readonly property color accentInk: ColorUtils.accessibleForeground(accent, role("on_primary", ValoraTheme.onAccent, ValoraTheme.activePreset.text))
    readonly property bool motionAllowed: ValoraMotion.panelMotionEnabled && !ValoraMotion.conserving
    Behavior on field { enabled: root.motionAllowed; ColorAnimation { duration: 200 } }
    Behavior on card { enabled: root.motionAllowed; ColorAnimation { duration: 200 } }
    Behavior on deep { enabled: root.motionAllowed; ColorAnimation { duration: 200 } }
    Behavior on accent { enabled: root.motionAllowed; ColorAnimation { duration: 200 } }
    Behavior on secondary { enabled: root.motionAllowed; ColorAnimation { duration: 200 } }

    readonly property bool chromaticFlow: ValoraConfig.barChromaticFlow
    readonly property bool previewAdaptive: adaptive && (sampled ? haveRoles : ValoraTheme.wallpaperAdaptiveThemeActive)
        || !globalSelection && ValoraTheme.wallpaperAdaptiveThemeActive
    readonly property color flowA: previewAdaptive || ValoraTheme.hasMaterialOverride("primary")
        ? accent : globalSelection && sampled ? samplePalette.primary : ValoraConfig.wallpaperFlowColorA
    readonly property color flowB: previewAdaptive || ValoraTheme.hasMaterialOverride("secondary")
        ? secondary : globalSelection && sampled ? samplePalette.secondary : ValoraConfig.wallpaperFlowColorB

    Flickable {
        id: scroller
        anchors.fill: parent
        anchors.margins: Math.min(20, root.width / 24)
        contentWidth: width
        contentHeight: body.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        ColumnLayout {
            id: body
            width: scroller.width
            spacing: 10

            Text {
                Layout.fillWidth: true
                text: qsTr("Shell preview")
                color: ValoraTheme.text
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeTitle + 3
                font.weight: Font.DemiBold
            }
            Text {
                Layout.fillWidth: true
                text: root.wallpaperName
                color: ValoraTheme.textMuted
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeBody
                textFormat: Text.PlainText
                elide: Text.ElideMiddle
            }
            Text {
                Layout.fillWidth: true
                text: !root.globalSelection ? qsTr("This monitor keeps the global shell palette.")
                    : root.palettePending ? qsTr("Sampling the selected wallpaper…")
                    : root.paletteFailed ? qsTr("Palette unavailable; current colors shown.")
                    : root.adaptive && root.sampled && !root.haveRoles ? qsTr("Material You unavailable; preset colors shown.")
                    : qsTr("Sample desktop. Nothing is saved until Apply.")
                wrapMode: Text.Wrap
                color: ValoraTheme.textMuted
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeLabel
            }

            // The desktop canvas respects the destination's proportions.
            // Drawing schematic shell surfaces here avoids cloning services or
            // giving an audition permission to change real device state.
            Rectangle {
                id: desktop
                objectName: "auditionDesktop"
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: Math.min(body.width, 760,
                    390 * Math.max(0.5, Math.min(4, root.outputAspect)))
                Layout.preferredHeight: Math.max(120, Math.min(390,
                    width / Math.max(0.5, Math.min(4, root.outputAspect))))
                color: root.field
                radius: 14
                clip: true
                border.width: 1
                border.color: root.edge
                readonly property bool vertical: ValoraConfig.barVertical
                readonly property bool reverseEdge: vertical ? ValoraConfig.barRight : ValoraConfig.barBottom
                readonly property real barThickness: Math.max(17, Math.min(31,
                    ValoraConfig.barHeight * Math.min(width / 1280, height / 720)))
                readonly property real margin: Math.max(5, Math.min(16, 5 + ValoraConfig.barEdgeMargin / 4))
                readonly property bool separatePods: ValoraConfig.barGroupStyle === "segmented"

                Image {
                    objectName: "auditionWallpaper"
                    anchors.fill: parent
                    source: root.previewSource
                    sourceSize.width: 960
                    asynchronous: true
                    fillMode: Image.PreserveAspectCrop
                }
                Rectangle { anchors.fill: parent; color: "black"; opacity: ValoraConfig.wallpaperDim }

                Rectangle {
                    id: bar
                    objectName: "auditionBar"
                    x: desktop.vertical ? (desktop.reverseEdge ? desktop.width - width - desktop.margin : desktop.margin)
                        : desktop.margin
                    y: desktop.vertical ? desktop.margin
                        : desktop.reverseEdge ? desktop.height - height - desktop.margin : desktop.margin
                    width: desktop.vertical ? desktop.barThickness : Math.max(1, desktop.width - 2 * desktop.margin)
                    height: desktop.vertical ? Math.max(1, desktop.height - 2 * desktop.margin) : desktop.barThickness
                    radius: Math.max(4, Math.min(12, ValoraConfig.barRadius / 2))
                    color: ValoraConfig.barShowBackground && !desktop.separatePods ? root.card : "transparent"
                    opacity: ValoraConfig.barOpacity

                    Rectangle {
                        anchors.fill: parent
                        radius: bar.radius
                        visible: root.chromaticFlow && ValoraConfig.barShowBackground
                        opacity: Math.min(0.35, ValoraConfig.barChromaticIntensity)
                        gradient: Gradient {
                            orientation: desktop.vertical ? Gradient.Vertical : Gradient.Horizontal
                            GradientStop { position: 0; color: root.flowA }
                            GradientStop { position: 1; color: root.flowB }
                        }
                    }

                    Rectangle {
                        x: 2; y: 2
                        width: desktop.vertical ? bar.width - 4 : Math.min(bar.width * 0.28, 110)
                        height: desktop.vertical ? Math.min(bar.height * 0.28, 110) : bar.height - 4
                        radius: bar.radius
                        color: root.card
                        border.color: root.edge
                        border.width: 0.5
                        Grid {
                            anchors.centerIn: parent
                            columns: desktop.vertical ? 1 : Math.max(1, Math.min(5, ValoraConfig.barWorkspaceCount))
                            spacing: 3
                            Repeater {
                                model: Math.min(5, ValoraConfig.barWorkspaceCount)
                                delegate: Rectangle {
                                    required property int index
                                    width: 4; height: 4; radius: 2
                                    color: index === 1 ? root.accent : root.ink
                                    opacity: index === 1 ? 1 : 0.38
                                }
                            }
                        }
                    }
                    Rectangle {
                        id: island
                        objectName: "auditionIsland"
                        anchors.centerIn: parent
                        width: desktop.vertical ? bar.width - 4 : Math.min(bar.width * 0.34, 132)
                        height: desktop.vertical ? 42 : bar.height - 4
                        radius: bar.radius
                        color: root.deep
                        border.color: root.panel === "launcher" ? root.accent : root.edge
                        border.width: 0.7
                        Text {
                            anchors.centerIn: parent
                            text: desktop.vertical ? "V" : root.panel === "launcher" ? qsTr("Search") : "Valora"
                            color: root.ink
                            font.pixelSize: Math.min(10, bar.width / 2)
                            font.weight: Font.DemiBold
                        }
                        TapHandler { onTapped: root.panel = root.panel === "launcher" ? "" : "launcher" }
                        Accessible.role: Accessible.Button
                        Accessible.name: qsTr("Preview launcher")
                        Accessible.onPressAction: root.panel = root.panel === "launcher" ? "" : "launcher"
                    }
                    Rectangle {
                        anchors.right: bar.right
                        anchors.bottom: bar.bottom
                        anchors.margins: 2
                        width: desktop.vertical ? bar.width - 4 : Math.min(bar.width * 0.24, 96)
                        height: desktop.vertical ? Math.min(bar.height * 0.24, 88) : bar.height - 4
                        radius: bar.radius
                        color: root.card
                        border.width: 0.7
                        border.color: root.panel === "control" ? root.accent : root.edge
                        Text {
                            anchors.centerIn: parent
                            text: desktop.vertical ? "●" : "● ●  12:45"
                            color: root.ink
                            font.pixelSize: 8
                        }
                        TapHandler { onTapped: root.panel = root.panel === "control" ? "" : "control" }
                        Accessible.role: Accessible.Button
                        Accessible.name: qsTr("Preview control center")
                        Accessible.onPressAction: root.panel = root.panel === "control" ? "" : "control"
                    }
                }

                Rectangle {
                    id: dock
                    visible: ValoraConfig.dockEnabled
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: desktop.margin + (!desktop.vertical && desktop.reverseEdge ? desktop.barThickness : 0)
                    width: Math.min(parent.width * 0.45, 122)
                    height: Math.max(15, Math.min(28, ValoraConfig.dockHeight * 0.36))
                    color: root.card
                    border.color: root.edge
                    border.width: 0.7
                    radius: height / 3
                    Row {
                        anchors.centerIn: parent
                        spacing: 5
                        Repeater {
                            model: ["folder", "web", "terminal", "music_note"]
                            delegate: ValoraIcon {
                                required property string modelData
                                text: modelData
                                iconSize: Math.max(8, Math.min(12, dock.height - 5))
                                color: root.ink
                            }
                        }
                    }
                }

                Rectangle {
                    id: overlay
                    objectName: "auditionOverlay"
                    visible: root.panel !== ""
                    width: Math.min(desktop.width * (root.panel === "control" ? 0.45 : 0.66), root.panel === "control" ? 190 : 270)
                    height: Math.min(desktop.height * 0.58, 160)
                    radius: Math.max(7, desktop.barThickness * 0.4)
                    x: root.panel === "control" && !desktop.vertical
                        ? desktop.width - width - desktop.margin : (desktop.width - width) / 2
                    y: !desktop.vertical && desktop.reverseEdge ? desktop.height - height - desktop.margin - desktop.barThickness - 8
                        : Math.max(desktop.margin + (!desktop.vertical ? desktop.barThickness + 8 : 0), (desktop.height - height) / 4)
                    color: root.card
                    border.color: root.edge
                    border.width: 0.7
                    clip: true

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: Math.min(9, overlay.width / 10)
                        spacing: 4
                        Text {
                            Layout.fillWidth: true
                            text: root.panel === "control" ? qsTr("Control Center") : qsTr("Search")
                            color: root.ink
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }
                        GridLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            columns: root.panel === "control" ? 2 : 1
                            columnSpacing: 4
                            rowSpacing: 4
                            Repeater {
                                model: root.panel === "control" ? ["wifi", "bluetooth", "dark_mode", "volume_up"]
                                    : ["search", "folder_open", "settings"]
                                delegate: Rectangle {
                                    required property int index
                                    required property string modelData
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 5
                                    color: index === 0 ? root.accent : root.deep
                                    ValoraIcon {
                                        anchors.centerIn: parent
                                        text: parent.modelData
                                        iconSize: Math.max(8, Math.min(16, parent.height - 2))
                                        color: parent.index === 0 ? root.accentInk : root.ink
                                    }
                                }
                            }
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 5
                Repeater {
                    model: [root.field, root.card, root.deep, root.accent, root.secondary]
                    delegate: Rectangle {
                        required property color modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 16
                        radius: 8
                        color: modelData
                        border.color: root.edge
                    }
                }
            }

            Flow {
                Layout.fillWidth: true
                spacing: 6
                ValoraActionButton {
                    dense: true
                    icon: "desktop_windows"
                    label: qsTr("Desktop")
                    emphasized: root.panel === ""
                    onTriggered: root.panel = ""
                }
                ValoraActionButton {
                    objectName: "previewControl"
                    dense: true
                    icon: "tune"
                    label: qsTr("Control Center")
                    emphasized: root.panel === "control"
                    onTriggered: root.panel = "control"
                }
                ValoraActionButton {
                    visible: root.video
                    objectName: "auditionVideoControl"
                    dense: true
                    icon: root.videoPaused ? "play_arrow" : "pause"
                    label: root.videoPaused ? qsTr("Resume") : qsTr("Pause")
                    onTriggered: root.toggleVideo()
                }
                ValoraActionButton {
                    objectName: "previewLauncher"
                    dense: true
                    icon: "search"
                    label: qsTr("Launcher")
                    emphasized: root.panel === "launcher"
                    onTriggered: root.panel = "launcher"
                }
            }

            Text {
                Layout.fillWidth: true
                visible: root.video
                text: qsTr("Video preview plays on the desktop, not in this sample.")
                color: ValoraTheme.textMuted
                font.pixelSize: ValoraTheme.typeLabel
                font.family: ValoraTheme.interfaceFont
                wrapMode: Text.Wrap
            }

            RowLayout {
                Layout.fillWidth: true
                ValoraActionButton {
                    objectName: "auditionBack"
                    icon: "arrow_back"
                    label: qsTr("Back")
                    onTriggered: root.back()
                }
                Item { Layout.fillWidth: true }
                ValoraActionButton {
                    objectName: "auditionApply"
                    icon: "check"
                    label: qsTr("Apply")
                    emphasized: true
                    enabled: root.canApply
                    onTriggered: root.apply()
                }
            }
        }
    }
}
