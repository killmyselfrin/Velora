pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland

import qs.modules.valora.config
import qs.modules.valora.services

Scope {
    id: root

    readonly property var focusedScreen: Quickshell.screens.find(screen => screen.name === (ValoraState.wallpaperRequest?.output || Hyprland.focusedMonitor?.name))
        ?? Quickshell.screens[0]
    readonly property string homePath: ValoraPaths.home
    property string pendingPath: ""
    readonly property bool invalidSelection: ValoraWallpapers.invalidVideo(pendingPath)
    readonly property bool canApply: targetAvailable && pendingPath.length > 0 && !invalidSelection
    property string targetScreenName: ""
    readonly property var screenNames: Quickshell.screens.map(screen => String(screen.name))
    readonly property bool targetAvailable: screenNames.length > 0
        && (!targetScreenName.length || screenNames.includes(targetScreenName))
    property bool studioExpanded: false
    property bool shellPreviewOpen: false
    property bool choosingOption: false
    property int selectionRevision: 0

    onTargetScreenNameChanged: {
        root.finishShellPreview()
        ++selectionRevision
        ValoraWallpapers.stopPreview()
    }
    // Keep an unplugged output explicit. Switching to "All monitors" here
    // would let the next Enter erase unrelated per-output choices.
    onTargetAvailableChanged: {
        ++selectionRevision
        if (!targetAvailable) {
            root.finishShellPreview()
            ValoraWallpapers.stopPreview()
        }
    }
    onPendingPathChanged: {
        ++selectionRevision
        if (shellPreviewOpen)
            finishShellPreview()
    }

    function appliedPath(): string {
        return ValoraConfig.wallpaperPathForScreen(root.targetScreenName)
    }

    function directoryLabel(path: string): string {
        const bundled = ValoraPaths.bundledWallpaperDirectory
        if (path === bundled)
            return qsTr("Built-in wallpapers")
        if (path.startsWith(bundled + "/")) {
            const folder = path.slice(bundled.length + 1)
            const label = folder === "nature" ? qsTr("Nature") : folder === "abstract" ? qsTr("Abstract")
                : folder === "anime" ? qsTr("Anime") : folder === "motion" ? qsTr("Videos") : folder
            return qsTr("Built-in wallpapers") + " / " + label
        }
        return root.homePath && path.startsWith(root.homePath + "/") ? "~" + path.slice(root.homePath.length) : path
    }

    function resetPending(): void {
        root.pendingPath = root.appliedPath()
    }

    function chooseMonitor(index: int): void {
        if (index < 0 || index > root.screenNames.length)
            return
        // Keep a newly chosen file when the user picks its destination last.
        // Only the indication of an already applied wallpaper follows the display.
        const keepSelection = root.pendingPath.length > 0 && root.pendingPath !== root.appliedPath()
        root.targetScreenName = index > 0 ? root.screenNames[index - 1] : ""
        if (!keepSelection)
            root.resetPending()
    }

    function close(): void {
        root.finishShellPreview()
        ValoraWallpapers.stopPreview()
        ValoraState.setPrimaryOpen("wallpaper", false)
    }

    function beginShellPreview(): void {
        if (!root.canApply || !ValoraState.wallpaperSelectorOpen)
            return
        root.shellPreviewOpen = true
        root.previewPending()
        if (ValoraWallpapers.isVideo(root.pendingPath))
            ValoraWallpapers.requestVideoPoster(root.pendingPath)
        if (!root.targetScreenName.length && (ValoraConfig.wallpaperAdaptiveTheme || ValoraConfig.barChromaticFlow))
            ValoraWallpapers.auditionPalette(root.pendingPath)
    }

    function finishShellPreview(): void {
        if (!root.shellPreviewOpen)
            return
        root.shellPreviewOpen = false
        ValoraWallpapers.cancelPaletteAudition()
        if (!ValoraConfig.wallpaperPreview)
            ValoraWallpapers.stopPreview()
    }

    function toggle(): void {
        ValoraState.togglePrimary("wallpaper")
    }

    function selectPath(path: string, isDirectory: bool): void {
        if (!path || path.length === 0)
            return
        if (isDirectory) {
            ValoraWallpapers.setDirectory(path)
            return
        }

        root.pendingPath = path
        if (ValoraConfig.wallpaperPreview)
            root.previewPending()
    }

    function previewPending(): void {
        if (root.canApply && ValoraState.wallpaperSelectorOpen)
            ValoraWallpapers.startPreview(root.pendingPath, root.targetScreenName)
    }

    function randomWallpaper(): void {
        if (!ValoraState.wallpaperSelectorOpen) {
            ValoraWallpapers.randomFromCurrentFolder()
            return
        }
        if (!root.targetAvailable || ValoraWallpapers.videosOnly)
            return
        const path = ValoraWallpapers.getRandomWallpaperPath(root.appliedPath() || ValoraPaths.defaultWallpaperPath)
        if (!path.length)
            return
        root.pendingPath = path
        root.applyPending()
    }

    function currentSelection(revision: int): bool {
        return revision === root.selectionRevision && root.targetAvailable && ValoraState.wallpaperSelectorOpen
    }

    function acceptFile(path: string, revision: int, applyNow = true): bool {
        if (!path.length || !root.currentSelection(revision))
            return false
        root.pendingPath = path
        if (applyNow)
            root.applyPending()
        else if (ValoraConfig.wallpaperPreview)
            root.previewPending()
        return !root.invalidSelection
    }

    function applyPending(): void {
        const path = root.pendingPath
        if (!root.canApply || !ValoraState.wallpaperSelectorOpen)
            return

        const screenName = root.targetScreenName
        const revision = ++root.selectionRevision
        // Keep the preview while the file is validated to avoid a flash of
        // the previous wallpaper. Discard callbacks from a closed picker.
        // Keep the selector open until the file probe has validated the
        // chosen path; a bad selection must not close the UI.
        ValoraWallpapers.select(path, finalPath => {
            if (!root.currentSelection(revision))
                return
            // "All monitors" is deliberate: remove per-output overrides
            // only for this explicit Apply, never for auto-rotation.
            if (!screenName.length)
                ValoraConfig.wallpaperMonitors = ({})
            ValoraWallpapers.apply(finalPath, screenName)
            root.close()
        })
    }

    Loader {
        active: ValoraState.wallpaperSelectorOpen

        sourceComponent: PanelWindow {
            id: panelWindow

            // Snapshot the invocation. Clearing the global request on close
            // must not instantiate a carousel while its parent is destroyed.
            property bool directRequest: false
            readonly property bool dialogReady: directRequest && selector.entered
                && selector.Window.window?.visible === true && panelWindow.width > 0
            onDialogReadyChanged: if (dialogReady) Qt.callLater(panelWindow.browse)
            readonly property bool acceptsInput: ValoraState.wallpaperSelectorOpen && !ValoraState.screenLocked
                && !directRequest && !ValoraDialogs.active
            screen: root.focusedScreen
            onScreenChanged: ValoraFocusGrab.remapLoadedPanel(panelWindow, "wallpaper")
            color: "transparent"
            exclusionMode: ExclusionMode.Normal
            exclusiveZone: 0
            WlrLayershell.namespace: "quickshell:valora-wallpaper-selector"
            WlrLayershell.layer: WlrLayer.Overlay
            mask: Region {
                width: panelWindow.acceptsInput ? panelWindow.width : 0
                height: panelWindow.acceptsInput ? panelWindow.height : 0
            }
            WlrLayershell.keyboardFocus: panelWindow.acceptsInput
                ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            Component.onCompleted: {
                const request = ValoraState.wallpaperRequest
                panelWindow.directRequest = request?.fromFile === true
                if (request)
                    root.targetScreenName = request.output
                ValoraWallpapers.load()
                root.studioExpanded = false
                ValoraWallpapers.searchQuery = ""
                ValoraWallpapers.videosOnly = ValoraWallpapers.isVideo(root.appliedPath())
                root.resetPending()
                if (!panelWindow.directRequest)
                    ValoraFocusGrab.addDismissable(panelWindow)
                selector.entered = false
                selector.forceActiveFocus()
                // Qt needs a mapped parent before it can create a native
                // dialog. Skip the gallery and its preview for direct opens.
                Qt.callLater(() => selector.entered = true)
            }
            Component.onDestruction: {
                ValoraDialogs.close("wallpaper")
                ++root.selectionRevision
                root.finishShellPreview()
                root.choosingOption = false
                ValoraWallpapers.stopPreview()
                ValoraWallpapers.videosOnly = false
                ValoraFocusGrab.removeDismissable(panelWindow)
            }

            Connections {
                target: ValoraFocusGrab
                function onDismissed(): void { root.close() }
            }

            Connections {
                target: root
                function onInvalidSelectionChanged(): void {
                    if (root.invalidSelection) {
                        root.finishShellPreview()
                        panelWindow.restoreGallery()
                    }
                }
            }

            function restoreGallery(): void {
                if (directRequest && ValoraState.wallpaperSelectorOpen) {
                    directRequest = false
                    ValoraFocusGrab.addDismissable(panelWindow)
                    selector.forceActiveFocus()
                }
            }

            function browse(): void {
                if (!ValoraState.wallpaperSelectorOpen || filePicker.visible)
                    return
                if (!root.targetAvailable || ValoraDialogs.active) {
                    restoreGallery()
                    return
                }
                previewDelay.stop()
                root.finishShellPreview()
                ValoraWallpapers.stopPreview()
                filePicker.revision = ++root.selectionRevision
                filePicker.currentFolder = ValoraPaths.fileUrl(ValoraWallpapers.effectiveDirectory
                    || ValoraWallpapers.defaultFolderPath)
                ValoraDialogs.show(filePicker, "wallpaper")
                if (!filePicker.visible)
                    restoreGallery()
            }

            FileDialog {
                id: filePicker

                property int revision: 0
                readonly property string images: ValoraWallpapers.imageExtensions.map(ext => "*." + ext).join(" ")
                readonly property string videos: ValoraWallpapers.videoExtensions.map(ext => "*." + ext).join(" ")
                title: qsTr("Choose a wallpaper")
                parentWindow: selector.Window.window
                fileMode: FileDialog.OpenFile
                nameFilters: [
                    qsTr("Wallpapers") + " (" + images + " " + videos + ")",
                    qsTr("Images") + " (" + images + ")",
                    qsTr("Videos") + " (" + videos + ")"
                ]
                onAccepted: {
                    if (!root.acceptFile(ValoraPaths.cleanPath(selectedFile.toString()), revision, panelWindow.directRequest))
                        panelWindow.restoreGallery()
                }
                // Let the popup release its parent before destroying the layer.
                onRejected: if (panelWindow.directRequest) Qt.callLater(filePicker.cancelDirect)
                function cancelDirect(): void {
                    if (panelWindow.directRequest && !filePicker.visible)
                        root.close()
                }
            }

            Connections {
                target: ValoraWallpapers
                function onUnavailable(): void {
                    panelWindow.restoreGallery()
                    ValoraWallpapers.stopPreview()
                    unavailable.restart()
                }
            }

            Timer { id: unavailable; interval: 3500 }

            Rectangle {
                visible: panelWindow.acceptsInput
                anchors.fill: parent
                // Let the actual wallpaper show around the selector instead
                // of covering the desktop in an opaque full-screen scrim.
                color: "transparent"

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.close()
                }
            }

            ValoraSurface {
                id: selector
                visible: panelWindow.acceptsInput
                property bool entered: false
                readonly property bool cinematicMode: ValoraConfig.wallpaperPickerStyle !== "grid"
                focus: true

                width: Math.max(1, Math.min(parent.width - 32, cinematicMode ? 1400 : 1040))
                height: Math.max(1, Math.min(parent.height - (parent.height < 630 ? 12 : 48), cinematicMode ? 790 : 720))
                anchors.centerIn: parent
                surfaceRadius: ValoraTheme.radiusHero
                raised: false
                showSheen: false
                showInnerRim: false
                transparentIdle: true
                idleColor: "transparent"
                idleBorderColor: "transparent"
                clip: true
                opacity: entered ? 1 : 0

                Behavior on opacity {
                    NumberAnimation { duration: ValoraMotion.standard; easing.type: ValoraMotion.easeStandard }
                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.AllButtons
                }

                Keys.onPressed: event => {
                    if (root.choosingOption || ValoraDialogs.active)
                        return
                    if (event.key === Qt.Key_Escape) {
                        if (root.shellPreviewOpen) {
                            root.finishShellPreview()
                            selector.forceActiveFocus()
                        } else {
                            root.close()
                        }
                        event.accepted = true
                    } else if (root.shellPreviewOpen) {
                        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            root.applyPending()
                            event.accepted = true
                        }
                    } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_Up) {
                        ValoraWallpapers.navigateUp()
                        event.accepted = true
                    } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_Left) {
                        ValoraWallpapers.navigateBack()
                        event.accepted = true
                    } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_Right) {
                        ValoraWallpapers.navigateForward()
                        event.accepted = true
                    } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_O) {
                        event.accepted = true
                        if (!event.isAutoRepeat)
                            panelWindow.browse()
                    } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_P) {
                        previewDelay.stop()
                        root.beginShellPreview()
                        event.accepted = true
                    } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_F) {
                        searchField.forceActiveFocus()
                        event.accepted = true
                    } else if (!selector.cinematicMode && !searchField.activeFocus && gallery.moveSelection(event.key)) {
                        event.accepted = true
                    } else if (selector.cinematicMode && event.key === Qt.Key_Left) {
                        if (cinemaLoader.item)
                            cinemaLoader.item.step(-1)
                        event.accepted = true
                    } else if (selector.cinematicMode && event.key === Qt.Key_Right) {
                        if (cinemaLoader.item)
                            cinemaLoader.item.step(1)
                        event.accepted = true
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        root.applyPending()
                        event.accepted = true
                    }
                }

                ColumnLayout {
                    anchors.fill: parent
                    visible: !root.shellPreviewOpen
                    spacing: 0

                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: selector.height < 540 ? 52 : 68

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: ValoraTheme.panelPadding + ValoraTheme.spacingTiny
                            anchors.rightMargin: ValoraTheme.panelPadding
                            spacing: ValoraTheme.spacing + 2

                            Item { Layout.fillWidth: true }
                            ValoraSurface {
                                Layout.preferredWidth: Math.min(330, selector.width * 0.32)
                                Layout.preferredHeight: 36
                                surfaceRadius: ValoraTheme.radiusLarge
                                active: searchField.activeFocus
                                showSheen: false
                                showInnerRim: false
                                idleColor: Qt.rgba(ValoraTheme.background.r,
                                    ValoraTheme.background.g, ValoraTheme.background.b,
                                    ValoraTheme.dark ? 0.82 : 0.9)
                                activeColor: Qt.rgba(ValoraTheme.background.r,
                                    ValoraTheme.background.g, ValoraTheme.background.b,
                                    ValoraTheme.dark ? 0.92 : 0.96)
                                idleBorderColor: ValoraTheme.borderFaint
                                activeBorderColor: ValoraTheme.accentBorder

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: ValoraTheme.spacing + 1
                                    anchors.rightMargin: ValoraTheme.spacing + 1
                                    spacing: ValoraTheme.spacingSmall + 1

                                    ValoraIcon {
                                        text: "search"
                                        iconSize: 15
                                        fill: searchField.activeFocus ? 1 : 0
                                        color: searchField.activeFocus
                                            ? ValoraTheme.accent
                                            : ValoraTheme.textMuted
                                    }

                                    TextField {
                                        id: searchField
                                        ValoraInputPulse { field: searchField }
                                        Layout.fillWidth: true
                                        background: null
                                        color: ValoraTheme.text
                                        placeholderText: qsTr("Search wallpapers")
                                        placeholderTextColor: ValoraTheme.textMuted
                                        font.pixelSize: ValoraTheme.typeLabel
                                        selectByMouse: true
                                        onTextChanged: ValoraWallpapers.searchQuery = text
                                    }
                                }
                            }

                            FooterButton {
                                icon: ValoraWallpapers.videosOnly ? "image" : "movie"
                                label: ValoraWallpapers.videosOnly ? qsTr("Images") : qsTr("Videos")
                                selected: ValoraWallpapers.videosOnly
                                onTriggered: {
                                    ValoraWallpapers.stopPreview()
                                    root.pendingPath = ""
                                    searchField.clear()
                                    ValoraWallpapers.videosOnly = !ValoraWallpapers.videosOnly
                                }
                            }
                            NavButton {
                                icon: "folder_open"
                                Accessible.name: qsTr("From file…")
                                enabled: root.targetAvailable
                                onTriggered: panelWindow.browse()
                            }
                            NavButton {
                                icon: "tune"
                                Accessible.name: qsTr("Studio")
                                emphasized: root.studioExpanded
                                onTriggered: root.studioExpanded = !root.studioExpanded
                            }
                            NavButton {
                                icon: selector.cinematicMode ? "grid_view" : "view_carousel"
                                Accessible.name: qsTr("Wallpaper picker")
                                onTriggered: ValoraConfig.wallpaperPickerStyle = ValoraConfig.wallpaperPickerStyle === "classic"
                                    ? "grid" : ValoraConfig.wallpaperPickerStyle === "grid" ? "gallery" : "classic"
                            }
                            NavButton {
                                icon: "casino"
                                Accessible.name: qsTr("Random wallpaper")
                                visible: !ValoraWallpapers.videosOnly
                                enabled: root.targetAvailable && (ValoraWallpapers.wallpapers.length > 1
                                    || (ValoraWallpapers.wallpapers.length === 1
                                        && ValoraWallpapers.wallpapers[0] !== (root.appliedPath() || ValoraPaths.defaultWallpaperPath)))
                                onTriggered: root.randomWallpaper()
                            }

                            NavButton {
                                objectName: "shellPreviewAction"
                                icon: "desktop_windows"
                                Accessible.name: qsTr("Shell preview")
                                enabled: root.canApply
                                onTriggered: {
                                    previewDelay.stop()
                                    root.beginShellPreview()
                                }
                            }
                            NavButton {
                                icon: "close"
                                Accessible.name: qsTr("Close")
                                onTriggered: root.close()
                            }
                            Item { Layout.fillWidth: true }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        color: ValoraTheme.borderFaint
                    }

                    // Saved folders, quick favorites, source and timing controls
                    // share the normal wallpaper picker instead of creating a
                    // second wallpaper manager or an always-active overlay.
                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: root.studioExpanded
                        spacing: 6
                        Layout.leftMargin: 14
                        Layout.rightMargin: 14

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            StudioChip {
                                selected: ValoraWallpapers.isFavorite(root.pendingPath)
                                icon: selected ? "star" : "star_border"
                                label: qsTr("Favorite")
                                enabled: root.pendingPath.startsWith("/") && !root.invalidSelection
                                onTriggered: ValoraWallpapers.toggleFavorite(root.pendingPath)
                            }
                            StudioChip {
                                selected: ValoraConfig.wallpaperCollections.some(entry =>
                                    entry.path === ValoraWallpapers.effectiveDirectory)
                                icon: selected ? "folder_off" : "create_new_folder"
                                label: selected ? qsTr("Remove collection") : qsTr("Save collection")
                                onTriggered: selected
                                    ? ValoraWallpapers.removeCollection(ValoraWallpapers.effectiveDirectory)
                                    : ValoraWallpapers.saveCurrentCollection()
                            }

                            Item { Layout.fillWidth: true }
                            PickerChoice {
                                glyph: "timer"
                                Accessible.name: qsTr("Change interval")
                                Layout.preferredWidth: 144
                                Layout.minimumWidth: 106
                                Layout.preferredHeight: 30
                                readonly property var intervals: [0, 300000, 900000, 3600000]
                                model: [qsTr("Off"), qsTr("5 min"), qsTr("15 min"), qsTr("1 hour")]
                                currentIndex: intervals.indexOf(ValoraConfig.wallpaperChangeInterval)
                                displayText: currentIndex >= 0 ? currentText
                                    : qsTr("%1 s").arg(ValoraConfig.wallpaperChangeInterval / 1000)
                                onActivated: index => ValoraConfig.wallpaperChangeInterval = intervals[index]
                            }
                            PickerChoice {
                                glyph: "folder"
                                Accessible.name: qsTr("Wallpaper source")
                                Layout.preferredWidth: 144
                                Layout.minimumWidth: 104
                                Layout.preferredHeight: 30
                                model: [qsTr("Folder"), qsTr("Favorites")]
                                currentIndex: ValoraConfig.wallpaperAutoSource === "favorites" ? 1 : 0
                                onActivated: index => ValoraConfig.wallpaperAutoSource =
                                    index === 1 ? "favorites" : "folder"
                            }
                        }

                        Flickable {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 36
                            contentWidth: shortcuts.implicitWidth
                            contentHeight: height
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds

                            Row {
                                id: shortcuts
                                spacing: 6
                                height: parent.height

                                Repeater {
                                    model: ValoraConfig.wallpaperCollections
                                    delegate: StudioChip {
                                        required property var modelData
                                        icon: "folder"
                                        removable: true
                                        label: modelData.name
                                        onTriggered: ValoraWallpapers.setDirectory(modelData.path)
                                        onRemoveRequested: ValoraWallpapers.removeCollection(modelData.path)
                                    }
                                }
                                Repeater {
                                    model: ValoraConfig.wallpaperFavorites
                                    delegate: StudioChip {
                                        required property string modelData
                                        icon: "star"
                                        removable: true
                                        label: modelData.split("/").pop()
                                        onTriggered: root.selectPath(modelData, false)
                                        onRemoveRequested: ValoraWallpapers.toggleFavorite(modelData)
                                    }
                                }
                                Rectangle {
                                    visible: ValoraConfig.wallpaperCollections.length === 0
                                        && ValoraConfig.wallpaperFavorites.length === 0
                                    width: libraryHint.implicitWidth + ValoraTheme.spacingLarge
                                    height: 28
                                    radius: ValoraTheme.radius
                                    color: ValoraTheme.backgroundElevated
                                    anchors.verticalCenter: parent.verticalCenter
                                    Text {
                                        id: libraryHint
                                        anchors.centerIn: parent
                                        text: qsTr("Star an image or save a folder to build your library")
                                        color: ValoraTheme.textMuted
                                        font.pixelSize: ValoraTheme.typeLabel
                                    }
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 0

                        ValoraSurface {
                            visible: !selector.cinematicMode && root.studioExpanded
                            Layout.preferredWidth: visible ? 176 : 0
                            Layout.fillHeight: true
                            surfaceRadius: ValoraTheme.radiusLarge
                            raised: false
                            showSheen: false
                            showInnerRim: false
                            idleColor: ValoraTheme.backgroundElevated
                            idleBorderColor: "transparent"
                            border.width: 0

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: ValoraTheme.panelPadding
                                spacing: ValoraTheme.spacingSmall

                                Text {
                                    Layout.leftMargin: ValoraTheme.spacingSmall + 2
                                    text: qsTr("Library")
                                    color: ValoraTheme.text
                                    font.pixelSize: ValoraTheme.typeTitle
                                    font.weight: Font.DemiBold
                                    font.letterSpacing: 0.8
                                }

                                LibraryButton {
                                    icon: "image"
                                    label: qsTr("Pictures")
                                    directory: ValoraPaths.pictures
                                }

                                LibraryButton {
                                    icon: "wallpaper"
                                    label: qsTr("Wallpapers")
                                    directory: ValoraWallpapers.fallbackFolderPath
                                }

                                LibraryButton {
                                    icon: "home"
                                    label: qsTr("Home")
                                    directory: root.homePath
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 1
                                    Layout.topMargin: ValoraTheme.spacingTiny
                                    Layout.bottomMargin: ValoraTheme.spacingTiny
                                    color: ValoraTheme.borderFaint
                                }

                                ValoraActionButton {
                                    Layout.fillWidth: true
                                    alignLeft: true
                                    icon: "arrow_upward"
                                    label: qsTr("Parent folder")
                                    onTriggered: ValoraWallpapers.navigateUp()
                                }

                                Item { Layout.fillHeight: true }
                            }
                        }

                        Rectangle {
                            visible: !selector.cinematicMode && root.studioExpanded
                            Layout.fillHeight: true
                            Layout.preferredWidth: visible ? 1 : 0
                            color: ValoraTheme.borderFaint
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.leftMargin: ValoraTheme.panelPadding + 1
                            Layout.rightMargin: ValoraTheme.panelPadding + 1
                            Layout.topMargin: ValoraTheme.spacing + 2
                            Layout.bottomMargin: ValoraTheme.spacing + 2
                            spacing: ValoraTheme.spacing

                            RowLayout {
                                Layout.fillWidth: true
                                visible: root.studioExpanded || ValoraWallpapers.effectiveDirectory !== ValoraWallpapers.defaultFolderPath
                                Layout.preferredHeight: 34
                                spacing: ValoraTheme.spacingSmall

                                NavButton {
                                    icon: "arrow_back"
                                    Accessible.name: qsTr("Back")
                                    enabled: ValoraWallpapers.currentFolderHistoryIndex > 0
                                    onTriggered: ValoraWallpapers.navigateBack()
                                }
                                NavButton {
                                    icon: "arrow_forward"
                                    Accessible.name: qsTr("Forward")
                                    enabled: ValoraWallpapers.currentFolderHistoryIndex + 1 < ValoraWallpapers.folderHistory.length
                                    onTriggered: ValoraWallpapers.navigateForward()
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: 30
                                    radius: ValoraTheme.radius
                                    color: ValoraTheme.backgroundElevated

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: ValoraTheme.spacing
                                        anchors.rightMargin: ValoraTheme.spacing
                                        Text {
                                            Layout.fillWidth: true
                                            text: root.directoryLabel(ValoraWallpapers.useSamples
                                                ? ValoraPaths.bundledWallpaperDirectory + "/motion"
                                                : ValoraWallpapers.effectiveDirectory)
                                            textFormat: Text.PlainText
                                            color: ValoraTheme.text
                                            font.pixelSize: ValoraTheme.typeLabel
                                            elide: Text.ElideMiddle
                                        }
                                        Text {
                                            text: qsTr("%1 items").arg(ValoraWallpapers.folderModel.count)
                                            color: ValoraTheme.textMuted
                                            font.pixelSize: ValoraTheme.typeLabel
                                        }
                                    }
                                }
                            }

                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                // A URL loader prevents a faulty optional carousel
                                // from breaking startup of the existing grid.
                                Loader {
                                    id: cinemaLoader
                                    anchors.fill: parent
                                    active: selector.cinematicMode && selector.entered && !panelWindow.directRequest
                                        && ValoraState.wallpaperSelectorOpen
                                    visible: selector.cinematicMode
                                    // The URL is constant. Toggling active only
                                    // creates/destroys the item; deriving source
                                    // from active creates an unnecessary cycle.
                                    source: Qt.resolvedUrl("ValoraWallpaperCinema.qml")
                                    // The model may select its first item before
                                    // Connections attaches to the new Loader item.
                                    onLoaded: {
                                        // Pass the real Qt model explicitly at creation
                                        // time. Relying on later Binding evaluation may
                                        // leave the ListView without delegates.
                                        if (item) {
                                            item.folderModel = ValoraWallpapers.folderModel
                                            item.width = cinemaLoader.width
                                            item.height = cinemaLoader.height
                                        }
                                        Qt.callLater(() => {
                                            if (cinemaLoader.active && cinemaLoader.item)
                                                cinemaLoader.item.focusCurrent()
                                        })
                                        cinemaHealthCheck.restart()
                                    }
                                    onStatusChanged: {
                                        if (status === Loader.Error && selector.cinematicMode) {
                                            console.warn("[Valora] Cinematic gallery unavailable, restoring grid")
                                            // Changing active synchronously from its own
                                            // statusChanged notification triggers a
                                            // re-entrant binding loop on this Qt version.
                                            Qt.callLater(() => {
                                                if (selector.cinematicMode
                                                        && cinemaLoader.status === Loader.Error)
                                                    ValoraConfig.wallpaperPickerStyle = "grid"
                                            })
                                        }
                                    }
                                }

                                // A QML type can report Loader.Ready while a
                                // ListView failed to create delegates (for
                                // example, incorrect required model roles).
                                // Never strand the user in an empty gallery.
                                Timer {
                                    id: cinemaHealthCheck
                                    interval: 1200
                                    repeat: false
                                    onTriggered: {
                                        const gallery = cinemaLoader.item
                                        if (selector.cinematicMode && gallery
                                                && ValoraWallpapers.folderModel.count > 0
                                                && (!gallery.hasCurrentCard || gallery.width < 2 || gallery.height < 2)) {
                                            console.warn("[Valora] Cinematic cards are unavailable; reverting to Grid")
                                            ValoraConfig.wallpaperPickerStyle = "grid"
                                        }
                                    }
                                }

                                Binding {
                                    target: cinemaLoader.item
                                    property: "folderModel"
                                    value: ValoraWallpapers.folderModel
                                    when: cinemaLoader.item !== null
                                }
                                // Force real viewport dimensions even if a
                                // dynamically instantiated root Item has no
                                // implicit size. A zero-size carousel produces
                                // the exact blank picker shown in the report.
                                Binding {
                                    target: cinemaLoader.item
                                    property: "width"
                                    value: cinemaLoader.width
                                    when: cinemaLoader.item !== null
                                }
                                Binding {
                                    target: cinemaLoader.item
                                    property: "height"
                                    value: cinemaLoader.height
                                    when: cinemaLoader.item !== null
                                }
                                Binding {
                                    target: cinemaLoader.item
                                    property: "selectedPath"
                                    value: root.pendingPath
                                    when: cinemaLoader.item !== null
                                }
                                Binding {
                                    target: cinemaLoader.item
                                    property: "appliedPath"
                                    value: root.appliedPath()
                                    when: cinemaLoader.item !== null
                                }
                                Binding {
                                    target: cinemaLoader.item
                                    property: "animateMotion"
                                    value: ValoraMotion.transformMotionEnabled && !ValoraPerformance.gameModeActive
                                    when: cinemaLoader.item !== null
                                }
                                Connections {
                                    target: cinemaLoader.item
                                    ignoreUnknownSignals: true
                                    function onEntryChosen(path: string, directory: bool): void {
                                        root.selectPath(path, directory)
                                    }
                                    // Browsing updates the pending selection immediately,
                                    // but live wallpaper decoding happens only after the
                                    // cinematic debounce (or an explicit click).
                                    function onEntryHighlighted(path: string): void {
                                        if (path.length > 0)
                                            root.pendingPath = path
                                    }
                                    function onPreviewRequested(path: string): void {
                                        if (ValoraConfig.wallpaperPreview && root.pendingPath === path)
                                            root.previewPending()
                                    }
                                    function onApplyRequested(): void {
                                        root.applyPending()
                                    }
                                }

                                GridView {
                                    id: gallery
                                    anchors.fill: parent
                                    clip: true
                                    visible: !selector.cinematicMode
                                    model: selector.cinematicMode ? null : ValoraWallpapers.folderModel
                                    boundsBehavior: Flickable.StopAtBounds
                                    // Keep the saved preference on small outputs, even if fewer
                                    // columns fit. Decode thumbnails in buckets, never at photo size.
                                    readonly property int columns: Math.max(1, Math.min(ValoraConfig.wallpaperColumns, Math.floor(width / 122)))
                                    cellWidth: width / columns
                                    cellHeight: Math.max(102, Math.min(260, Math.round(cellWidth * 0.64)))
                                    readonly property int thumbnailWidth: cellWidth <= 196 ? 288 : cellWidth <= 360 ? 512 : 768
                                    readonly property size thumbnailSize: Qt.size(thumbnailWidth, Math.round(thumbnailWidth * 0.7))
                                    property bool browsing: false
                                    keyNavigationEnabled: false
                                    onModelChanged: browsing = false
                                    onCountChanged: browsing = false

                                    function moveSelection(key: int): bool {
                                        if (!count)
                                            return false
                                        const delta = key === Qt.Key_Left ? -1 : key === Qt.Key_Right ? 1
                                            : key === Qt.Key_Up ? -columns : key === Qt.Key_Down ? columns : 0
                                        if (!delta) {
                                            if (!browsing || (key !== Qt.Key_Return && key !== Qt.Key_Enter))
                                                return false
                                            if (currentItem?.isDirectory) {
                                                root.selectPath(currentItem.filePath, true)
                                                return true
                                            }
                                            return false
                                        }
                                        currentIndex = Math.max(0, Math.min(count - 1, currentIndex + delta))
                                        browsing = true
                                        positionViewAtIndex(currentIndex, GridView.Contain)
                                        if (!model.get(currentIndex, "fileIsDir")) {
                                            root.pendingPath = String(model.get(currentIndex, "filePath") ?? "")
                                            previewDelay.queue(root.pendingPath)
                                        }
                                        return true
                                    }

                                    Timer {
                                        id: previewDelay
                                        interval: 170
                                        property int revision: -1
                                        property string candidate: ""
                                        function queue(path: string): void {
                                            revision = root.selectionRevision
                                            candidate = path
                                            previewDelay.restart()
                                        }
                                        onTriggered: {
                                            const cell = gallery.currentItem
                                            if (revision === root.selectionRevision && root.targetAvailable
                                                    && ValoraState.wallpaperSelectorOpen && gallery.visible && !root.choosingOption
                                                    && ValoraConfig.wallpaperPreview && cell && !cell.isDirectory
                                                    && cell.filePath === candidate
                                                    && (cell.pointed || gallery.browsing))
                                                ValoraWallpapers.startPreview(cell.filePath, root.targetScreenName)
                                        }
                                    }

                                    ScrollBar.vertical: ScrollBar {
                                        id: galleryScroll
                                        policy: ScrollBar.AsNeeded
                                        width: 6
                                        background: Item {}
                                        contentItem: Rectangle {
                                            implicitWidth: 4
                                            radius: 2
                                            color: galleryScroll.pressed
                                                ? ValoraTheme.accent
                                                : ValoraTheme.borderStrong
                                            opacity: galleryScroll.active ? 0.78 : 0.26
                                        }
                                    }

                                    delegate: Item {
                                        id: cell
                                        required property var modelData
                                        required property int index

                                        width: gallery.cellWidth
                                        height: gallery.cellHeight
                                        readonly property bool isDirectory: modelData.fileIsDir ?? false
                                        readonly property string filePath: modelData.filePath ?? ""
                                        readonly property string fileName: ValoraWallpapers.displayName(filePath, modelData.fileName)
                                        readonly property bool video: ValoraWallpapers.isVideo(filePath)
                                        readonly property bool pointed: cellMouse.containsMouse
                                        readonly property bool selected: !isDirectory && filePath === root.pendingPath
                                        readonly property bool applied: !isDirectory && filePath === root.appliedPath()

                                        ValoraSurface {
                                            id: card
                                            anchors.fill: parent
                                            anchors.margins: ValoraTheme.spacingSmall - 1
                                            surfaceRadius: ValoraTheme.radiusLarge
                                            active: cell.selected
                                            hovered: cellMouse.containsMouse || (gallery.browsing && cell.GridView.isCurrentItem)
                                            pressed: cellMouse.pressed
                                            interactive: true
                                            raised: false
                                            showSheen: false
                                            showInnerRim: cell.selected
                                            hoverScale: 1
                                            pressedScale: 1
                                            idleBorderColor: ValoraTheme.borderFaint
                                            hoverBorderColor: ValoraTheme.borderStrong
                                            pressedBorderColor: ValoraTheme.borderStrong
                                            activeBorderColor: ValoraTheme.accentBorder
                                            clip: true

                                            Image {
                                                anchors.fill: parent
                                                visible: !cell.isDirectory && !cell.video
                                                sourceSize: gallery.thumbnailSize
                                                source: !cell.isDirectory && !cell.video && cell.filePath.length > 0
                                                    ? ValoraPaths.fileUrl(cell.filePath)
                                                    : ""
                                                fillMode: Image.PreserveAspectCrop
                                                asynchronous: true
                                                cache: false
                                            }

                                            ValoraVideoPoster {
                                                id: gridPoster
                                                anchors.fill: parent
                                                sourceSize: gallery.thumbnailSize
                                                videoPath: cell.video ? cell.filePath : ""
                                            }

                                            Rectangle {
                                                anchors.fill: parent
                                                visible: cell.video && gridPoster.status !== Image.Ready
                                                color: ValoraTheme.surfaceDeep

                                                Column {
                                                    anchors.centerIn: parent
                                                    spacing: ValoraTheme.spacingSmall

                                                    ValoraIcon {
                                                        anchors.horizontalCenter: parent.horizontalCenter
                                                        text: "movie"
                                                        iconSize: 28
                                                        color: cellMouse.containsMouse
                                                            ? ValoraTheme.accent
                                                            : ValoraTheme.textMuted
                                                    }

                                                    Text {
                                                        width: Math.min(190, card.width - 26)
                                                        text: cell.fileName
                                                        textFormat: Text.PlainText
                                                        color: ValoraTheme.textMuted
                                                        font.pixelSize: ValoraTheme.typeLabel
                                                        horizontalAlignment: Text.AlignHCenter
                                                        elide: Text.ElideMiddle
                                                    }
                                                }
                                            }

                                            Rectangle {
                                                anchors.fill: parent
                                                visible: cell.isDirectory
                                                color: ValoraTheme.surfaceSubtle

                                                Column {
                                                    anchors.centerIn: parent
                                                    spacing: ValoraTheme.spacingSmall + 1

                                                    ValoraIcon {
                                                        anchors.horizontalCenter: parent.horizontalCenter
                                                        text: "folder"
                                                        iconSize: 30
                                                        fill: cellMouse.containsMouse ? 0.4 : 0
                                                        color: cellMouse.containsMouse
                                                            ? ValoraTheme.accent
                                                            : ValoraTheme.textMuted
                                                    }

                                                    Text {
                                                        width: Math.min(180, card.width - 26)
                                                        text: cell.fileName
                                                        textFormat: Text.PlainText
                                                        color: ValoraTheme.text
                                                        font.pixelSize: ValoraTheme.typeLabel
                                                        font.weight: Font.Medium
                                                        horizontalAlignment: Text.AlignHCenter
                                                        elide: Text.ElideMiddle
                                                    }
                                                }
                                            }

                                            Rectangle {
                                                anchors.fill: parent
                                                visible: !cell.isDirectory
                                                gradient: Gradient {
                                                    GradientStop { position: 0.48; color: Qt.alpha(ValoraTheme.background, 0) }
                                                    GradientStop { position: 0.88; color: Qt.alpha(ValoraTheme.background, 0.82) }
                                                    GradientStop { position: 1.0; color: Qt.alpha(ValoraTheme.background, 0.94) }
                                                }
                                            }

                                            ValoraSurface {
                                                visible: cell.selected || cell.applied
                                                anchors {
                                                    top: parent.top
                                                    right: parent.right
                                                    margins: ValoraTheme.spacingSmall + 2
                                                }
                                                width: 24
                                                height: 24
                                                surfaceRadius: ValoraTheme.radiusSmall
                                                active: cell.selected
                                                raised: false
                                                showSheen: false
                                                showInnerRim: false
                                                idleColor: ValoraTheme.surfaceRaised
                                                activeColor: ValoraTheme.accent
                                                idleBorderColor: ValoraTheme.borderStrong
                                                activeBorderColor: "transparent"

                                                ValoraIcon {
                                                    anchors.centerIn: parent
                                                    text: cell.selected ? "check" : "wallpaper"
                                                    iconSize: 13
                                                    fill: 1
                                                    color: cell.selected
                                                        ? ValoraTheme.background
                                                        : ValoraTheme.accent
                                                }
                                            }

                                            RowLayout {
                                                visible: !cell.isDirectory
                                                anchors {
                                                    left: parent.left
                                                    right: parent.right
                                                    bottom: parent.bottom
                                                    leftMargin: ValoraTheme.spacing + 1
                                                    rightMargin: ValoraTheme.spacing + 1
                                                    bottomMargin: ValoraTheme.spacingSmall + 2
                                                }
                                                spacing: ValoraTheme.spacingSmall

                                                ValoraIcon {
                                                    text: cell.video ? "movie" : "image"
                                                    iconSize: 12
                                                    color: cell.selected
                                                        ? ValoraTheme.accent
                                                        : ValoraTheme.text
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    id: nameLabel
                                                    Layout.minimumWidth: 0
                                                    text: cell.fileName
                                                    textFormat: Text.PlainText
                                                    color: ValoraTheme.text
                                                    font.pixelSize: ValoraTheme.typeLabel
                                                    font.weight: Font.DemiBold
                                                    elide: Text.ElideMiddle
                                                }
                                            }

                                            MouseArea {
                                                id: cellMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onEntered: {
                                                    if (root.choosingOption)
                                                        return
                                                    gallery.browsing = false
                                                    gallery.currentIndex = cell.index
                                                    if (!cell.isDirectory && ValoraConfig.wallpaperPreview)
                                                        previewDelay.queue(cell.filePath)
                                                }
                                                onExited: {
                                                    if (!gallery.browsing && ValoraConfig.wallpaperPreview
                                                            && ValoraWallpapers.previewPath === cell.filePath && cell.filePath !== root.pendingPath) {
                                                        if (root.pendingPath && root.pendingPath !== root.appliedPath())
                                                            root.previewPending()
                                                        else
                                                            ValoraWallpapers.stopPreview()
                                                    }
                                                }
                                                ToolTip.visible: cellMouse.containsMouse && nameLabel.truncated
                                                ToolTip.delay: 550
                                                ToolTip.text: cell.fileName.replace(/&/g, "&amp;").replace(/</g, "&lt;")
                                                onClicked: {
                                                    selector.forceActiveFocus()
                                                    root.selectPath(cell.filePath, cell.isDirectory)
                                                }
                                                onDoubleClicked: {
                                                    if (!cell.isDirectory) {
                                                        root.selectPath(cell.filePath, false)
                                                        root.applyPending()
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                ValoraSurface {
                                    anchors.centerIn: parent
                                    visible: ValoraWallpapers.folderModel.count === 0
                                    width: Math.min(parent.width, emptyLabel.implicitWidth + 56)
                                    height: 40
                                    solidBase: true
                                    showSheen: false
                                    showInnerRim: false
                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 12
                                        spacing: 8
                                        ValoraIcon {
                                            text: "image_not_supported"
                                            iconSize: 19
                                            color: ValoraTheme.textMuted
                                        }
                                        Text {
                                            id: emptyLabel
                                            Layout.fillWidth: true
                                            text: qsTr("No wallpapers found")
                                            font.family: ValoraTheme.interfaceFont
                                            font.pixelSize: ValoraTheme.typeBody
                                            color: ValoraTheme.text
                                            elide: Text.ElideRight
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                readonly property bool missingDecoder: ValoraWallpapers.videosOnly
                                    && !ValoraWallpapers.useSamples && ValoraTools.ready && !ValoraTools.has("ffmpeg")
                                visible: unavailable.running || missingDecoder || root.invalidSelection
                                Layout.alignment: Qt.AlignHCenter
                                implicitWidth: Math.min(selector.width - 32, feedback.implicitWidth + 46)
                                implicitHeight: Math.max(34, feedback.contentHeight + 12)
                                color: ValoraTheme.backgroundElevated
                                border.color: ValoraTheme.borderStrong
                                radius: ValoraTheme.radiusSmall

                                ValoraIcon {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "error"
                                    iconSize: 17
                                    color: ValoraTheme.error
                                }
                                Text {
                                    id: feedback
                                    anchors.left: parent.left
                                    anchors.leftMargin: 35
                                    anchors.right: parent.right
                                    anchors.rightMargin: 11
                                    anchors.verticalCenter: parent.verticalCenter
                                    wrapMode: Text.Wrap
                                    text: unavailable.running ? qsTr("This file or folder is no longer available")
                                        : parent.missingDecoder ? qsTr("Install ffmpeg to preview local videos")
                                        : qsTr("Could not read the selected video")
                                    font.family: ValoraTheme.interfaceFont
                                    font.pixelSize: ValoraTheme.typeBody
                                    color: ValoraTheme.text
                                    Accessible.role: Accessible.AlertMessage
                                }
                            }

                            RowLayout {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredHeight: 40
                                spacing: ValoraTheme.spacingSmall + 2

                                PickerChoice {
                                    id: targetMonitorChoice
                                    visible: root.screenNames.length > 1 || root.targetScreenName.length > 0
                                        || Object.keys(ValoraConfig.wallpaperMonitors).length > 0
                                    glyph: "desktop_windows"
                                    openAbove: true
                                    needsChoice: !root.targetAvailable
                                    Accessible.name: qsTr("Monitor")
                                    Layout.preferredWidth: 177
                                    Layout.preferredHeight: 34
                                    model: [qsTr("All monitors")].concat(root.screenNames)
                                    onModelChanged: if (popup?.visible) popup.close()
                                    currentIndex: root.targetScreenName.length ? model.indexOf(root.targetScreenName) : 0
                                    displayText: needsChoice ? qsTr("Choose monitor") : root.targetScreenName || qsTr("All monitors")
                                    onActivated: index => {
                                        gallery.browsing = false
                                        previewDelay.stop()
                                        root.chooseMonitor(index)
                                        selector.forceActiveFocus()
                                    }
                                }

                                FooterButton {
                                    visible: ValoraWallpapers.isVideo(root.pendingPath)
                                        && ValoraWallpapers.previewPath === root.pendingPath
                                    icon: ValoraWallpapers.videoPreviewPaused ? "play_arrow" : "pause"
                                    label: ValoraWallpapers.videoPreviewPaused
                                        ? qsTr("Resume") : qsTr("Pause")
                                    onTriggered: ValoraWallpapers.videoPreviewPaused =
                                        !ValoraWallpapers.videoPreviewPaused
                                }

                                FooterButton {
                                    visible: !ValoraConfig.wallpaperPreview
                                    readonly property bool previewing: ValoraWallpapers.previewPath.length > 0
                                        && ValoraWallpapers.previewPath === root.pendingPath
                                    icon: previewing ? "visibility_off" : "visibility"
                                    label: previewing ? qsTr("Stop preview") : qsTr("Preview")
                                    enabled: root.canApply
                                    onTriggered: previewing ? ValoraWallpapers.stopPreview() : root.previewPending()
                                }

                                FooterButton {
                                    icon: "check"
                                    label: qsTr("Apply")
                                    emphasized: true
                                    enabled: root.canApply
                                    onTriggered: root.applyPending()
                                }
                            }
                        }
                    }
                }

                Loader {
                    anchors.fill: parent
                    active: root.shellPreviewOpen && selector.visible
                    focus: active
                    sourceComponent: ValoraSurface {
                        surfaceRadius: ValoraTheme.radiusHero
                        idleColor: ValoraTheme.surfaceDeep
                        showSheen: false
                        ValoraWallpaperShellPreview {
                            anchors.fill: parent
                            previewSource: video
                                ? ValoraWallpapers.generatedVideoPosterUrl(root.pendingPath)
                                : ValoraPaths.fileUrl(root.pendingPath)
                            video: ValoraWallpapers.isVideo(root.pendingPath)
                            videoPaused: ValoraWallpapers.videoPreviewPaused
                            onToggleVideo: ValoraWallpapers.videoPreviewPaused = !ValoraWallpapers.videoPreviewPaused
                            wallpaperName: ValoraWallpapers.displayName(root.pendingPath)
                            globalSelection: root.targetScreenName.length === 0
                            palettePending: ValoraWallpapers.studioPreviewPending
                            paletteFailed: ValoraWallpapers.studioPreviewFailed
                            samplePalette: ValoraWallpapers.studioPreviewPalette
                            readonly property var destination: Quickshell.screens.find(screen => screen.name === root.targetScreenName)
                                ?? root.focusedScreen
                            outputAspect: destination && destination.height > 0
                                ? destination.width / destination.height : 16 / 9
                            canApply: root.canApply
                            onBack: {
                                root.finishShellPreview()
                                selector.forceActiveFocus()
                            }
                            onApply: root.applyPending()
                        }
                    }
                }
            }
        }
    }

    IpcHandler {
        target: "wallpaperSelector"
        function toggle(): void { root.toggle() }
        function random(): void { root.randomWallpaper() }
    }

    CompositorGlobalShortcut {
        name: "wallpaperSelectorToggle"
        description: "Toggle Valora wallpaper selector"
        onPressed: root.toggle()
    }

    CompositorGlobalShortcut {
        name: "wallpaperSelectorRandom"
        description: "Select random wallpaper in current folder"
        onPressed: root.randomWallpaper()
    }

    component PickerChoice: ComboBox {
        id: choice
        required property string glyph
        property bool needsChoice: false
        property bool openAbove: false
        leftPadding: 10
        rightPadding: 28
        hoverEnabled: true
        font.pixelSize: ValoraTheme.typeLabel
        font.family: ValoraTheme.interfaceFont
        background: Rectangle {
            color: ValoraTheme.backgroundElevated
            radius: ValoraTheme.radius
            border.color: choice.needsChoice ? ValoraTheme.warning
                : choice.activeFocus || choice.down ? ValoraTheme.accentBorder
                : choice.hovered ? ValoraTheme.borderStrong : ValoraTheme.borderFaint
        }
        contentItem: RowLayout {
            spacing: ValoraTheme.spacingSmall
            ValoraIcon {
                visible: choice.width >= 132
                text: choice.glyph
                iconSize: 15
                color: choice.needsChoice ? ValoraTheme.warning : ValoraTheme.accent
            }
            Text {
                Layout.fillWidth: true
                text: choice.displayText
                textFormat: Text.PlainText
                font: choice.font
                color: ValoraTheme.text
                elide: Text.ElideMiddle
            }
        }
        indicator: ValoraIcon {
            x: choice.width - width - 8
            y: (choice.height - height) / 2
            text: choice.down ? "expand_less" : "expand_more"
            iconSize: 15
            color: ValoraTheme.textMuted
        }
        delegate: ItemDelegate {
            id: option
            required property string modelData
            required property int index
            width: choice.width - 8
            height: 32
            highlighted: choice.highlightedIndex === index
            contentItem: Text {
                text: option.modelData
                textFormat: Text.PlainText
                font: choice.font
                color: choice.currentIndex === option.index ? ValoraTheme.accent : ValoraTheme.text
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideMiddle
            }
            background: Rectangle {
                radius: ValoraTheme.radiusSmall
                color: option.highlighted ? ValoraTheme.surfaceHover
                    : choice.currentIndex === option.index ? ValoraTheme.accentSoft : "transparent"
            }
        }
        popup: Popup {
            // Closing a popup can send an enter event to the thumbnail
            // underneath it even though the pointer has not moved.
            onAboutToShow: {
                root.choosingOption = true
                choice.forceActiveFocus()
            }
            onClosed: Qt.callLater(() => root.choosingOption = false)
            y: choice.openAbove ? -height - 4 : choice.height + 4
            width: choice.width
            padding: 4
            margins: 6
            background: Rectangle {
                color: ValoraTheme.backgroundElevated
                border.color: ValoraTheme.borderStrong
                radius: ValoraTheme.radius
            }
            contentItem: ListView {
                implicitHeight: Math.min(contentHeight, 192)
                clip: true
                model: choice.popup.visible ? choice.delegateModel : null
                currentIndex: choice.highlightedIndex
                boundsBehavior: Flickable.StopAtBounds
                ScrollIndicator.vertical: ScrollIndicator {}
            }
        }
    }

    component StudioChip: FooterButton {
        id: chip
        property bool removable: false
        signal removeRequested()
        width: Math.min(200, implicitWidth)
        Layout.maximumWidth: 200
        implicitHeight: 30
        Accessible.description: removable ? qsTr("Delete or right-click to remove") : ""
        Keys.onDeletePressed: event => {
            if (removable && !event.isAutoRepeat)
                removeRequested()
            event.accepted = removable
        }
        TapHandler {
            enabled: chip.removable
            acceptedButtons: Qt.RightButton
            onTapped: chip.removeRequested()
        }
    }

    component NavButton: ValoraIconButton {
        id: button
        signal triggered()

        solidBase: true
        buttonSize: 30
        iconSize: 15
        transparentIdle: false
        showSheen: false
        hoverScale: 1
        pressedScale: 1
        onClicked: button.triggered()
    }

    component LibraryButton: ValoraActionButton {
        required property string directory

        Layout.fillWidth: true
        alignLeft: true
        enabled: directory.length > 0
        selected: enabled && ValoraWallpapers.effectiveDirectory === directory
        onTriggered: ValoraWallpapers.setDirectory(directory)
    }

    component FooterButton: ValoraActionButton {
        solidBase: true
        dense: true
        implicitHeight: 34
        idleColor: ValoraTheme.backgroundElevated
    }
}
