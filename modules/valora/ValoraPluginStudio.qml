pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// A demand-driven view of the user's plugin manager, not a second manager.
// Opening this page performs only a bounded read of the running session and
// manager state. All build/load operations go through an explicit terminal.
Item {
    id: root
    property var snapshot: ({state: "checking", version: "", terminal: false, entries: [], actions: []})
    property string feedback: ""
    property bool failed: false
    property string highlightedControl: ""
    property string activeDraft: ""
    readonly property bool busy: reader.running || launcher.running
    readonly property string scriptPath: Quickshell.shellPath("scripts/plugin_studio.py")

    function refresh(): void {
        if (root.busy) return
        root.feedback = ""
        root.failed = false
        // Disable stale actions while reading the new state.
        root.snapshot = Object.assign({}, root.snapshot, {state: "checking", actions: [],
            entries: root.snapshot.entries.map(entry => Object.assign({}, entry, {state: "unknown", actions: [], draftFormats: [], draftSource: ""}))})
        reader.exec(["python3", root.scriptPath, "status"])
    }

    function requestAction(action: string, pluginId: string): void {
        if (root.busy) return
        const actions = pluginId ? root.snapshot.entries.find(entry => entry.id === pluginId)?.actions
            : root.snapshot.actions
        if (!actions?.includes(action)) return
        root.failed = false
        root.feedback = ""
        launcher.exec(["python3", root.scriptPath, "launch", action, pluginId])
    }

    function goTo(control: string): void {
        root.highlightedControl = control
        if (control === "cursor-draft") root.activeDraft = "cursor"
        else if (control === "glass-draft") root.activeDraft = "glass"
        Qt.callLater(root.reveal)
    }

    function reveal(): void {
        if (!root.highlightedControl) return
        const index = root.snapshot.entries.findIndex(entry => entry.id === root.highlightedControl)
        const item = ["cursor-draft", "glass-draft"].includes(root.highlightedControl) ? draftLoader.item
            : index < 0 ? manager : cards.itemAt(index)
        if (!item) return
        const y = item.mapToItem(viewport.contentItem, 0, 0).y
        viewport.contentY = Math.max(0, Math.min(y - 8, viewport.contentHeight - viewport.height))
        if (typeof item.focusEditor === "function") item.focusEditor()
        else item.forceActiveFocus(Qt.ShortcutFocusReason)
    }

    function detail(id: string): string {
        switch (id) {
        case "glass": return qsTr("Refraction, frosted blur and edge highlights on transparent compositor surfaces.")
        case "liquid": return qsTr("Alternative glass renderer with Acrylic, Mica and Aero materials.")
        case "shade": return qsTr("Per-window and per-layer fragment shaders, with opening and closing effects.")
        case "cursor": return qsTr("Cursor physics, movement effects and shake to find.")
        case "overview": return qsTr("Interactive workspace overview. Valora’s native overview remains available.")
        case "chroma": return qsTr("Experimental color-key transparency. Matching pixels in text and images can disappear.")
        default: return ""
        }
    }

    function iconFor(id: string): string {
        switch (id) {
        case "glass": return "blur_on"
        case "liquid": return "layers"
        case "shade": return "animation"
        case "cursor": return "mouse"
        case "overview": return "view_quilt"
        case "chroma": return "opacity"
        default: return "extension"
        }
    }

    function managerHint(): string {
        switch (root.snapshot.state) {
        case "checking": return qsTr("Checking local plugin state…")
        case "offline": return qsTr("A running Hyprland Wayland session is required. The catalogue is available without it.")
        case "missing": return qsTr("hyprpm is not installed. Use the package provided with your Hyprland distribution.")
        case "unsupported": return qsTr("This Hyprland manager layout is not recognized. Use upstream instructions.")
        case "unreadable": return qsTr("Plugin manager state could not be verified. No changes will be offered.")
        case "setup": return qsTr("Initialize the manager in a terminal before building any plugin.")
        default: return qsTr("Build and ABI checks are owned by hyprpm. A listed plugin is not guaranteed compatible.")
        }
    }

    function stateLabel(value: string): string {
        switch (value) {
        case "absent": return qsTr("Not installed")
        case "enabled": return qsTr("Enabled in hyprpm")
        case "disabled": return qsTr("Disabled in hyprpm")
        case "failed": return qsTr("Build failed or skipped")
        case "external": return qsTr("Loaded outside manager")
        case "unverified": return qsTr("Unverified source or identity")
        default: return qsTr("Manager state unknown")
        }
    }

    function loadLabel(value: string): string {
        switch (value) {
        case "yes": return qsTr("Loaded now (by name)")
        case "no": return qsTr("Not loaded now")
        default: return qsTr("Live state unknown")
        }
    }

    function actionLabel(value: string): string {
        switch (value) {
        case "add": return qsTr("Build in terminal")
        case "enable": return qsTr("Enable in terminal")
        case "disable": return qsTr("Disable in terminal")
        case "remove": return qsTr("Remove repository")
        default: return ""
        }
    }

    Process {
        id: reader
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const value = JSON.parse(text)
                    if (!Array.isArray(value.entries) || !Array.isArray(value.actions))
                        throw Error("snapshot")
                    root.snapshot = value
                    if (root.highlightedControl) Qt.callLater(root.reveal)
                } catch (error) {
                    root.failed = true
                    root.feedback = qsTr("Could not read the plugin catalogue.")
                }
            }
        }
        onExited: code => {
            if (code !== 0) {
                root.failed = true
                root.feedback = qsTr("Could not read the plugin catalogue.")
            }
        }
    }

    Process {
        id: launcher
        onExited: code => {
            root.failed = code !== 0
            root.feedback = code === 0
                ? qsTr("Continue in the terminal. Refresh here after the command finishes.")
                : qsTr("Could not open the terminal or the action is no longer available. Refresh and retry.")
        }
    }

    Flickable {
        id: viewport
        anchors.fill: parent
        clip: true
        contentWidth: width
        contentHeight: body.implicitHeight + 24
        // The lazy draft's geometry is polished after its Loader becomes
        // ready. Follow it through the first content-height change so the
        // deep link actually exposes the new editor instead of its old row.
        onContentHeightChanged: if (["cursor-draft", "glass-draft"].includes(root.highlightedControl)) Qt.callLater(root.reveal)
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        ColumnLayout {
            id: body
            anchors.horizontalCenter: parent.horizontalCenter
            width: ValoraTheme.settingsWidth(root.width)
            y: 8
            spacing: ValoraTheme.spacingSmall

            ValoraSettingsSummary {
                id: manager
                objectName: "plugin-manager-summary"
                Layout.fillWidth: true
                icon: "extension"
                title: root.snapshot.version ? "hyprpm  ·  Hyprland " + root.snapshot.version : "hyprpm"
                detail: root.managerHint() + (root.snapshot.state !== "checking" && !root.snapshot.terminal
                    ? "\n" + qsTr("No supported terminal found. Open your terminal and follow the upstream guide.") : "")
                actions: ValoraActionButton {
                    objectName: "plugin-refresh"
                    label: qsTr("Refresh")
                    icon: "refresh"
                    enabled: !root.busy
                    onTriggered: root.refresh()
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: width < 410 ? 1 : 2
                columnSpacing: 7
                rowSpacing: 7
                ValoraActionButton {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    objectName: "plugin-update"
                    icon: "system_update"
                    label: qsTr("Update manager & plugins")
                    wrapLabel: true
                    enabled: !root.busy && root.snapshot.actions.includes("update")
                    onTriggered: root.requestAction("update", "")
                }
                ValoraActionButton {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    objectName: "plugin-reload"
                    icon: "restart_alt"
                    label: qsTr("Reload enabled plugins")
                    wrapLabel: true
                    enabled: !root.busy && root.snapshot.actions.includes("reload")
                    onTriggered: root.requestAction("reload", "")
                }
            }

            Text {
                Layout.fillWidth: true
                objectName: "plugin-feedback"
                visible: text !== ""
                text: root.feedback
                color: root.failed ? ValoraTheme.error : ValoraTheme.accent
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeClock
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
            }

            ValoraSettingsSummary {
                Layout.fillWidth: true
                icon: "warning"
                title: qsTr("Optional compositor extensions")
                detail: qsTr("Plugins execute inside Hyprland, may cause crashes, and can request administrator authentication through hyprpm. Review the source and build only what you trust. Valora does not load plugins on startup, change your Hyprland config or grant permissions.")
            }

            GridLayout {
                id: grid
                Layout.fillWidth: true
                columns: width >= 585 ? 2 : 1
                columnSpacing: 8
                rowSpacing: 8

                Repeater {
                    id: cards
                    model: root.snapshot.entries

                    delegate: ValoraSurface {
                        id: card
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.alignment: Qt.AlignTop
                        implicitHeight: inner.implicitHeight + 22
                        objectName: "plugin-card-" + modelData.id
                        surfaceRadius: ValoraTheme.radiusLarge
                        showSheen: false
                        showInnerRim: false
                        idleColor: ValoraTheme.surfaceDeep
                        idleBorderColor: root.highlightedControl === modelData.id || activeFocus
                            ? ValoraTheme.accentBorder : ValoraTheme.borderFaint
                        function focusEditor(): void { guide.forceActiveFocus(Qt.ShortcutFocusReason) }

                        ColumnLayout {
                            id: inner
                            width: Math.max(1, card.width - 22)
                            anchors.centerIn: parent
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 9
                                Rectangle {
                                    implicitWidth: 40
                                    implicitHeight: 40
                                    radius: ValoraTheme.radius
                                    color: ValoraTheme.accentSoft
                                    ValoraIcon {
                                        anchors.centerIn: parent
                                        text: root.iconFor(card.modelData.id)
                                        color: ValoraTheme.accent
                                        iconSize: 22
                                    }
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 3
                                    Text {
                                        Layout.fillWidth: true
                                        text: card.modelData.name
                                        color: ValoraTheme.text
                                        font.family: ValoraTheme.interfaceFont
                                        font.pixelSize: ValoraTheme.typeBody + 1
                                        font.weight: Font.DemiBold
                                        wrapMode: Text.Wrap
                                        textFormat: Text.PlainText
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: card.modelData.guideOnly ? qsTr("Experimental · guide only")
                                            : root.stateLabel(card.modelData.state)
                                        color: card.modelData.state === "enabled" ? ValoraTheme.accent : ValoraTheme.textMuted
                                        font.family: ValoraTheme.interfaceFont
                                        font.pixelSize: ValoraTheme.typeClock
                                        wrapMode: Text.Wrap
                                        textFormat: Text.PlainText
                                    }
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: root.detail(card.modelData.id)
                                color: ValoraTheme.textMuted
                                font.family: ValoraTheme.interfaceFont
                                font.pixelSize: ValoraTheme.typeBody
                                wrapMode: Text.Wrap
                                textFormat: Text.PlainText
                            }

                            Text {
                                Layout.fillWidth: true
                                text: root.loadLabel(card.modelData.loaded)
                                    + (card.modelData.group === "glass" && card.modelData.conflict
                                        ? "\n" + qsTr("Check the other glass renderer before enabling.") : "")
                                color: ValoraTheme.textMuted
                                font.family: ValoraTheme.interfaceFont
                                font.pixelSize: ValoraTheme.typeClock
                                wrapMode: Text.Wrap
                                textFormat: Text.PlainText
                            }

                            GridLayout {
                                Layout.fillWidth: true
                                columns: width < 255 ? 1 : 2
                                columnSpacing: 6
                                rowSpacing: 6
                                ValoraActionButton {
                                    id: guide
                                    objectName: "plugin-guide-" + card.modelData.id
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 1
                                    dense: true
                                    icon: "open_in_new"
                                    label: qsTr("Source & settings")
                                    wrapLabel: true
                                    onTriggered: Qt.openUrlExternally(card.modelData.url)
                                }
                                ValoraActionButton {
                                    visible: ["cursor", "glass"].includes(card.modelData.id)
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 1
                                    objectName: visible ? "plugin-" + card.modelData.id + "-draft" : ""
                                    icon: "tune"
                                    label: qsTr("Settings draft")
                                    wrapLabel: true
                                    dense: true
                                    onTriggered: root.goTo(card.modelData.id + "-draft")
                                }
                                Repeater {
                                    model: card.modelData.actions
                                    delegate: ValoraActionButton {
                                        required property string modelData
                                        objectName: "plugin-" + modelData + "-" + card.modelData.id
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 1
                                        dense: true
                                        label: root.actionLabel(modelData)
                                        wrapLabel: true
                                        emphasized: modelData === "add" || modelData === "enable"
                                        destructive: modelData === "remove"
                                        enabled: !root.busy
                                        onTriggered: root.requestAction(modelData, card.modelData.id)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Loader {
                id: draftLoader
                Layout.fillWidth: true
                active: root.activeDraft !== ""
                visible: active
                readonly property var entry: root.snapshot.entries.find(item => item.id === root.activeDraft)
                sourceComponent: root.activeDraft === "glass" ? glassDraft : cursorDraft
                onLoaded: Qt.callLater(root.reveal)
                Component {
                    id: cursorDraft
                    ValoraDynamicCursorDraft {
                        objectName: "plugin-cursor-config"
                        checking: root.snapshot.state === "checking"
                        formats: draftLoader.entry?.draftFormats ?? []
                        documentation: draftLoader.entry?.draftSource ?? ""
                    }
                }
                Component {
                    id: glassDraft
                    ValoraGlassPluginDraft {
                        objectName: "plugin-glass-config"
                        checking: root.snapshot.state === "checking"
                        formats: draftLoader.entry?.draftFormats ?? []
                        documentation: draftLoader.entry?.draftSource ?? ""
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                text: qsTr("Choose only one glass renderer. Actual shader effects require a compatible live compositor; the catalogue does not preview or alter window pixels.")
                color: ValoraTheme.textMuted
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeClock
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
            }

            ValoraActionButton {
                Layout.fillWidth: true
                alignLeft: true
                label: qsTr("Hyprland plugin guide")
                icon: "open_in_new"
                onTriggered: Qt.openUrlExternally("https://wiki.hypr.land/hyprland-plugins/using-plugins/")
            }
        }
    }

    Component.onCompleted: root.refresh()
}
