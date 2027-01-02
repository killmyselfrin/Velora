pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.modules.valora.services

// Qt6ct imports a palette by name. GTK 3 reads a per-process environment
// variable. Neither integration changes login scripts or global configuration.
Column {
    id: root
    property string stateOfFile: ""
    property bool failed: false
    property var papirusIcons: []
    property var papirusThemes: []
    property string papirusColor: "violet"
    property bool overlayError: false
    readonly property var selectedOverlay: papirusThemes.find(theme => theme.color === papirusColor) ?? null
    readonly property bool kvantumReady: ValoraTools.has("kvantumpreview")
    readonly property bool qtReady: ValoraTools.has("qt6ct")
    readonly property string gtk: ValoraTheme.dark ? "adw-gtk3-dark" : "adw-gtk3"
    readonly property bool gtkReady: ValoraTools.has(gtk)
    readonly property string flag: ValoraTheme.dark ? "--dark" : "--light"
    readonly property bool managed: stateOfFile === "managed"
    readonly property bool protectedFile: stateOfFile === "modified"
    spacing: ValoraTheme.spacing

    function focusFirst(): void { refresh.forceActiveFocus() }

    function palette(op: string): void {
        if (worker.running) return
        const args = ["python3", Quickshell.shellPath("scripts/toolkit_theme.py"), "--palette", op]
        if (op === "write") {
            for (const token of [ValoraTheme.background, ValoraTheme.surfaceDeep, ValoraTheme.surfaceRaised,
                    ValoraTheme.text, ValoraTheme.textMuted, ValoraTheme.accent, ValoraTheme.accentInk,
                    ValoraTheme.accentBlue, ValoraTheme.accentSecondary])
                args.push("#" + String(token).slice(-6))
        }
        root.failed = false
        worker.exec(args)
    }

    function scanIcons(): void {
        if (!icons.running) icons.running = true
    }
    Process {
        id: icons
        command: ["python3", Quickshell.shellPath("scripts/toolkit_theme.py"), "--icons"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const value = JSON.parse(text)
                    root.papirusIcons = Array.isArray(value) ? value.slice(0, 4) : []
                } catch (error) { root.papirusIcons = [] }
            }
        }
        onExited: code => { if (code !== 0) root.papirusIcons = [] }
    }

    function overlay(operation: string): void {
        if (overlayJob.running || !["status", "export", "remove"].includes(operation)) return
        const args = ["python3", Quickshell.shellPath("scripts/toolkit_theme.py"), "--papirus", operation]
        if (operation !== "status") args.push(root.papirusColor)
        root.overlayError = false
        overlayJob.exec(args)
    }
    Process {
        id: overlayJob
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text)
                    if (Array.isArray(data.themes)) root.papirusThemes = data.themes
                } catch (error) { root.overlayError = true }
            }
        }
        onExited: code => { if (code !== 0) root.overlayError = true }
    }
    Process {
        id: worker
        stdout: StdioCollector {
            onStreamFinished: {
                const state = text.trim()
                if (["managed", "absent", "modified"].includes(state)) root.stateOfFile = state
            }
        }
        onExited: code => root.failed = code !== 0
    }

    RowLayout {
        width: root.width
        spacing: 10
        Text {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            text: qsTr("Qt and GTK apps")
            color: ValoraTheme.text
            font.family: ValoraTheme.interfaceFont
            font.weight: Font.DemiBold
            font.pixelSize: ValoraTheme.typeBody + 1
            wrapMode: Text.Wrap
        }
        ValoraActionButton {
            id: refresh
            objectName: "toolkitRefresh"
            dense: true
            enabled: !ValoraTools.checking && !worker.running && !overlayJob.running
            icon: "refresh"
            label: qsTr("Check again")
            onTriggered: {
                ValoraTools.refresh()
                root.palette("status")
                root.scanIcons()
                root.overlay("status")
            }
        }
    }

    ValoraSettingsSummary {
        width: root.width
        icon: "palette"
        title: qsTr("Qt 6 palette")
        detail: root.failed ? qsTr("Could not change the palette. Check file permissions.")
            : root.protectedFile ? qsTr("Valora.conf contains your edits. It will be kept as is.")
            : !root.qtReady ? qsTr("Install qt6ct to use Valora colors in Qt 6 apps.")
            : root.managed ? qsTr("In qt6ct select the Valora color scheme. Select another scheme before removing it.")
            : qsTr("Export the current colors to qt6ct. Your existing Qt settings stay intact.")
        actions: GridLayout {
            columns: root.width >= 410 ? 3 : 2
            columnSpacing: 6
            rowSpacing: 6
            ValoraActionButton {
                dense: true
                visible: root.qtReady && !root.protectedFile
                emphasized: !root.managed
                enabled: !worker.running && root.stateOfFile !== ""
                label: root.managed ? qsTr("Update colors") : qsTr("Export colors")
                onTriggered: root.palette("write")
            }
            ValoraActionButton {
                dense: true
                visible: root.qtReady
                icon: "open_in_new"
                label: "qt6ct"
                onTriggered: Quickshell.execDetached(["python3", Quickshell.shellPath("scripts/toolkit_theme.py"), root.flag, "qt6ct"])
            }
            ValoraActionButton {
                dense: true
                visible: root.managed
                enabled: !worker.running
                destructive: true
                label: qsTr("Remove")
                onTriggered: root.palette("remove")
            }
        }
    }
    ValoraSettingsSummary {
        width: root.width
        icon: "terminal"
        title: root.gtkReady ? "GTK 3   ·   " + root.gtk : "GTK 3"
        detail: (root.gtkReady ? qsTr("Use this theme for one launch. Replace APP with the program name.")
            : qsTr("Install adw-gtk-theme for GTK 3 styling."))
            + (root.qtReady && root.gtkReady ? "" : "\nvalora deps --appearance")
            + (root.gtkReady || root.qtReady ? "\nvalora themed " + root.flag + " APP" : "")
    }
    ValoraSettingsSummary {
        width: root.width
        icon: "brush"
        title: "Kvantum"
        detail: root.kvantumReady ? qsTr("Preview the selected SVG widget style. Only programs launched with the command use this override.")
            + "\nvalora themed --kvantum APP" : qsTr("Install Kvantum for an optional native Qt widget style.") + "\nvalora deps --appearance"
        actions: ValoraActionButton {
            dense: true
            objectName: "toolkitKvantumPreview"
            visible: root.kvantumReady
            icon: "open_in_new"
            label: qsTr("Preview style")
            onTriggered: Quickshell.execDetached(["python3", Quickshell.shellPath("scripts/toolkit_theme.py"), "--kvantum", "kvantumpreview"])
        }
    }
    ValoraSettingsSummary {
        width: root.width
        icon: "folder"
        title: "Papirus"
        detail: root.papirusIcons.length > 0 ? qsTr("Installed folder icons. Choose Papirus in your application theme settings; this preview changes nothing.")
            : qsTr("Install Papirus to preview its folder colors.") + "\nvalora deps --appearance"
        actions: Row {
            spacing: 6
            Repeater {
                model: root.papirusIcons
                delegate: Rectangle {
                    required property string modelData
                    objectName: "toolkitPapirusIcon"
                    width: Math.min(42, Math.max(20, (root.width - 80) / 4))
                    height: width
                    radius: 8
                    color: ValoraTheme.surfaceRaised
                    Image {
                        anchors.fill: parent
                        anchors.margins: 4
                        source: parent.modelData
                        sourceSize: Qt.size(48, 48)
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                    }
                }
            }
        }
    }
    ValoraSettingsSummary {
        width: root.width
        icon: "folder_special"
        artwork: Rectangle {
            implicitWidth: 40
            implicitHeight: 40
            radius: ValoraTheme.radius
            color: ValoraTheme.accentSoft
            Image {
                id: overlaySample
                anchors.fill: parent
                anchors.margins: 5
                source: root.papirusIcons[({violet: 1, blue: 2, grey: 3})[root.papirusColor]] ?? ""
                sourceSize: Qt.size(48, 48)
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                visible: status === Image.Ready
            }
            ValoraIcon {
                anchors.centerIn: parent
                visible: !overlaySample.visible
                text: "folder_special"
                iconSize: 22
                color: ValoraTheme.accent
            }
        }
        title: qsTr("Folder icon theme")
        detail: root.overlayError ? qsTr("Could not complete the icon theme operation. Check again.")
            : root.selectedOverlay?.state === "modified" ? qsTr("This theme has changes or is not owned by Valora. It will be kept as is.")
            : root.selectedOverlay?.state === "unavailable" ? qsTr("The user icon directory is unavailable. Symbolic links to it are not supported.")
            : root.selectedOverlay?.state === "managed" ? qsTr("Choose this theme in your application's icon settings. Switch away before removing it.") + "\n" + root.selectedOverlay.name
            : root.selectedOverlay?.available ? qsTr("Export a separate theme that inherits Papirus and changes only familiar folder icons. The active theme stays unchanged.")
            : qsTr("Matching Papirus folder colors are not installed.") + "\nvalora deps --appearance"
        actions: Column {
            id: overlayActions
            width: colorChoice.width
            spacing: 6
            ValoraSettingsChoice {
                id: colorChoice
                objectName: "toolkitPapirusColor"
                width: Math.min(196, Math.max(100, root.width - 64))
                enabled: !overlayJob.running
                model: [{label: qsTr("Violet"), key: "violet"}, {label: qsTr("Blue"), key: "blue"}, {label: qsTr("Grey"), key: "grey"}]
                onActivated: index => root.papirusColor = model[index].key
                Accessible.name: qsTr("Folder icon theme")
            }
            ValoraActionButton {
                objectName: "toolkitPapirusExport"
                width: overlayActions.width
                wrapLabel: true
                dense: true
                emphasized: true
                icon: "download"
                label: qsTr("Export icon theme")
                visible: root.selectedOverlay?.state === "absent" && root.selectedOverlay?.available === true
                enabled: !overlayJob.running && !root.overlayError
                onTriggered: root.overlay("export")
            }
            ValoraActionButton {
                objectName: "toolkitPapirusRemove"
                width: overlayActions.width
                wrapLabel: true
                dense: true
                destructive: true
                icon: "delete"
                label: qsTr("Remove icon theme")
                visible: root.selectedOverlay?.state === "managed"
                enabled: !overlayJob.running && !root.overlayError
                onTriggered: root.overlay("remove")
            }
        }
    }
    Component.onCompleted: {
        root.palette("status")
        root.scanIcons()
        root.overlay("status")
    }
}
