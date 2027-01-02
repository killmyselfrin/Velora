pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import qs.modules.valora.config
import qs.modules.valora.services

Flickable {
    id: root
    readonly property string operation: ValoraBackup.operation
    readonly property var result: ValoraBackup.result
    readonly property bool restored: operation === "restore" && ValoraBackup.succeeded
    readonly property string statusTitle: {
        if (ValoraBackup.busy)
            return operation === "export" ? qsTr("Creating Valora backup…")
                : operation === "restore" ? qsTr("Restoring Valora settings…") : qsTr("Checking backup…")
        if (!ValoraBackup.succeeded)
            return operation === "export" ? qsTr("Backup failed")
                : operation === "restore" ? qsTr("Restore failed") : qsTr("Cannot read this backup")
        if (operation === "export") return qsTr("Backup created")
        if (root.restored) return qsTr("Settings restored")
        const date = new Date(result.createdAt)
        return isNaN(date.getTime()) ? qsTr("Selected backup")
            : qsTr("Backup from %1").arg(date.toLocaleString(Qt.locale(ValoraLocale.language), Locale.ShortFormat))
    }
    readonly property string statusDetail: {
        if (ValoraBackup.busy) return ValoraBackup.lastPath
        if (!ValoraBackup.succeeded) {
            if (operation === "inspect")
                return qsTr("Choose an intact Valora backup in a supported format.")
            if (result.code === "changed")
                return qsTr("The file changed after it was checked. Select it again.")
            return String(result.error ?? "")
        }
        if (operation === "export") return String(result.path ?? ValoraBackup.lastPath)
        if (restored)
            return qsTr("Restart Valora to reload the restored profile.")
                + (result.restorePoint ? "\n" + qsTr("Recovery copy · %1").arg(result.restorePoint) : "")
        return ValoraBackup.lastPath + "\n"
            + qsTr("Profile v%1 · Media files %2").arg(result.schemaVersion).arg(result.files)
            + "\n" + qsTr("Restore only a trusted backup. It can replace shortcuts and startup commands.")
    }

    contentWidth: width
    contentHeight: body.implicitHeight + 24
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

    // Never leave an old confirmation armed after leaving this page.
    Component.onDestruction: if (ValoraBackup.operation === "inspect") ValoraBackup.dismiss()

    component ProfileDialog: FileDialog {
        readonly property bool saving: fileMode === FileDialog.SaveFile
        title: saving ? qsTr("Save Valora backup") : qsTr("Choose Valora backup")
        currentFolder: ValoraPaths.fileUrl(ValoraPaths.downloads || ValoraPaths.home)
        nameFilters: [qsTr("Valora backup (*.valora-backup)"), qsTr("All files (*)")]
        onAccepted: ValoraBackup.start(saving ? "export" : "inspect", selectedFile)
    }

    ProfileDialog {
        id: exportDialog
        fileMode: FileDialog.SaveFile
        defaultSuffix: "valora-backup"
    }
    ProfileDialog {
        id: restoreDialog
        fileMode: FileDialog.OpenFile
    }

    ColumnLayout {
        id: body
        width: ValoraTheme.settingsWidth(root.width)
        anchors.horizontalCenter: parent.horizontalCenter
        y: 10
        spacing: 10

        GridLayout {
            Layout.fillWidth: true
            columns: width >= 660 ? 2 : 1
            columnSpacing: 10
            rowSpacing: 10

            ValoraSettingsSummary {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                icon: "archive"
                title: qsTr("Create backup")
                detail: qsTr("Save your theme, shortcuts, widgets, display profiles, current wallpapers and avatar. The archive can include notification history. Keep it private.")
                actions: ValoraActionButton {
                    objectName: "backup-export"
                    label: qsTr("Export backup")
                    icon: "save_alt"
                    emphasized: !ValoraBackup.canRestore && !root.restored
                    enabled: ValoraBackup.ready
                    onTriggered: ValoraDialogs.show(exportDialog, "settings")
                }
            }

            ValoraSettingsSummary {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                icon: "restore"
                title: qsTr("Restore backup")
                detail: qsTr("Review the file before replacing your profile. Valora saves a recovery copy first.")
                actions: ValoraActionButton {
                    objectName: "backup-select"
                    label: qsTr("Choose backup")
                    icon: "folder_open"
                    enabled: ValoraBackup.ready
                    onTriggered: ValoraDialogs.show(restoreDialog, "settings")
                }
            }
        }

        ValoraSettingsSummary {
            id: status
            Layout.fillWidth: true
            visible: root.operation !== ""
            icon: ValoraBackup.busy ? "pending" : !ValoraBackup.succeeded ? "error"
                : ValoraBackup.canRestore ? "description" : "check_circle"
            highlighted: ValoraBackup.canRestore || root.restored
            idleBorderColor: !ValoraBackup.succeeded && !ValoraBackup.busy ? ValoraTheme.error
                : highlighted ? ValoraTheme.accent : ValoraTheme.borderFaint
            title: root.statusTitle
            detail: root.statusDetail
            actions: RowLayout {
                visible: !ValoraBackup.busy
                spacing: 6
                ValoraActionButton {
                    label: qsTr("Cancel")
                    visible: ValoraBackup.canRestore
                    onTriggered: ValoraBackup.dismiss()
                }
                ValoraActionButton {
                    objectName: "backup-confirm"
                    visible: ValoraBackup.canRestore || root.restored
                    label: root.restored ? qsTr("Restart Valora") : qsTr("Restore selected")
                    emphasized: true
                    enabled: ValoraBackup.ready
                    onTriggered: {
                        if (root.restored) ValoraBackup.restartShell()
                        else ValoraBackup.start("restore", ValoraBackup.lastPath)
                    }
                }
            }
        }
    }

    Connections {
        target: ValoraBackup
        function onBusyChanged(): void {
            Qt.callLater(() => {
                if (root.visible && status.visible)
                    root.contentY = Math.max(0, root.contentHeight - root.height)
            })
        }
    }
}
