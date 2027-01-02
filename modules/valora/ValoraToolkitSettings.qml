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
            dense: true
            enabled: !ValoraTools.checking && !worker.running
            icon: "refresh"
            label: qsTr("Check again")
            onTriggered: {
                ValoraTools.refresh()
                root.palette("status")
                root.scanIcons()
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
    Component.onCompleted: {
        root.palette("status")
        root.scanIcons()
    }
}
