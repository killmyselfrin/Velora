pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

// Copy-only and deliberately staged. No hyprctl mutation, file writes,
// application settings, compositor reload or arbitrary text execution.
ValoraSurface {
    id: root

    property var formats: []
    property string documentation: ""
    property bool checking: false
    property string format: ""
    property string mode: "tilt"
    property bool shake: true
    property int limit: 6
    property bool copied: false
    readonly property var modes: [
        {label: qsTr("Tilt"), value: "tilt"},
        {label: qsTr("Rotate"), value: "rotate"},
        {label: qsTr("Stretch"), value: "stretch"},
        {label: qsTr("No motion"), value: "none"}
    ]
    readonly property bool supported: !checking && formats.length > 0
    readonly property string snippet: output()

    implicitHeight: body.implicitHeight + 24
    surfaceRadius: ValoraTheme.radiusLarge
    idleColor: ValoraTheme.surfaceDeep
    idleBorderColor: activeFocus ? ValoraTheme.accentBorder : ValoraTheme.borderFaint
    showSheen: false
    showInnerRim: false

    function focusEditor(): void {
        if (supported) formatButtons.itemAt(0)?.forceActiveFocus(Qt.ShortcutFocusReason)
        else sourceButton.forceActiveFocus(Qt.ShortcutFocusReason)
    }

    function output(): string {
        if (!root.supported || !root.formats.includes(root.format)
                || !root.modes.some(entry => entry.value === root.mode)
                || root.limit < 4 || root.limit > 8)
            return ""
        const limitValue = root.limit.toFixed(1)
        const shakeValue = root.shake ? "true" : "false"
        if (root.format === "lua")
            return "if hl.plugin.dynamic_cursors then\n"
                + "    hl.config { plugin = { dynamic_cursors = {\n"
                + "        mode = \"" + root.mode + "\",\n"
                + "        shake = { enabled = " + shakeValue + ", limit = " + limitValue + " },\n"
                + "    }}}\nend\n"
        if (root.format === "hyprlang")
            return "plugin:dynamic-cursors {\n"
                + "    mode = " + root.mode + "\n"
                + "    shake {\n"
                + "        enabled = " + shakeValue + "\n"
                + "        limit = " + limitValue + "\n"
                + "    }\n}\n"
        return ""
    }

    function chooseFormat(value: string): void {
        if (root.supported && root.formats.includes(value))
            root.format = value
    }

    function copy(): void {
        if (root.snippet === "") return
        Quickshell.clipboardText = root.snippet
        root.copied = true
    }

    onFormatsChanged: {
        if (!formats.includes(format))
            root.format = formats.length === 1 ? formats[0] : ""
    }
    onSnippetChanged: copied = false

    ColumnLayout {
        id: body
        width: Math.max(1, root.width - 24)
        anchors.centerIn: parent
        spacing: 9

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Rectangle {
                implicitWidth: 40
                implicitHeight: 40
                radius: ValoraTheme.radius
                color: ValoraTheme.accentSoft
                ValoraIcon {
                    anchors.centerIn: parent
                    text: "mouse"
                    color: ValoraTheme.accent
                    iconSize: 22
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3
                Text {
                    Layout.fillWidth: true
                    text: qsTr("Dynamic Cursors settings draft")
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: ValoraTheme.typeTitle
                    font.weight: Font.DemiBold
                    color: ValoraTheme.text
                    wrapMode: Text.Wrap
                }
                Text {
                    Layout.fillWidth: true
                    color: ValoraTheme.textMuted
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: ValoraTheme.typeClock
                    wrapMode: Text.Wrap
                    text: qsTr("Copy a configuration example. No live or persistent changes are made.")
                }
            }
        }

        Text {
            Layout.fillWidth: true
            color: ValoraTheme.textMuted
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: ValoraTheme.typeClock
            wrapMode: Text.Wrap
            text: root.checking ? qsTr("Checking documented plugin options…")
                : !root.supported ? qsTr("The exact configuration schema is not verified. Enable the plugin, refresh, or consult the upstream guide.")
                : qsTr("The documented release and live options match. Choose the format of your own config; this is a draft, not a readback of current values.")
        }

        ColumnLayout {
            Layout.fillWidth: true
            visible: root.supported
            spacing: 9

            GridLayout {
                Layout.fillWidth: true
                columns: width < 255 ? 1 : 2
                columnSpacing: 7
                rowSpacing: 7
                Repeater {
                    id: formatButtons
                    model: root.supported ? root.formats : []
                    delegate: ValoraActionButton {
                        required property string modelData
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        objectName: "cursor-draft-format-" + modelData
                        label: modelData === "lua" ? "Lua" : "Hyprlang"
                        selected: root.format === modelData
                        onTriggered: root.chooseFormat(modelData)
                    }
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: width < 370 ? 1 : 2
                columnSpacing: 8
                rowSpacing: 7
                Text {
                    Layout.fillWidth: true
                    text: qsTr("Cursor movement")
                    color: ValoraTheme.text
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: ValoraTheme.typeBody
                    wrapMode: Text.Wrap
                }
                ValoraSettingsChoice {
                    objectName: "cursor-draft-mode"
                    Layout.fillWidth: true
                    Layout.preferredWidth: 150
                    model: root.modes
                    Accessible.name: qsTr("Cursor movement")
                    currentIndex: root.modes.findIndex(entry => entry.value === root.mode)
                    onActivated: index => root.mode = root.modes[index].value
                }
                Text {
                    Layout.fillWidth: true
                    text: qsTr("Shake to find")
                    color: ValoraTheme.text
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: ValoraTheme.typeBody
                    wrapMode: Text.Wrap
                }
                ValoraSwitch {
                    objectName: "cursor-draft-shake"
                    Layout.alignment: Qt.AlignRight
                    Accessible.name: qsTr("Shake to find")
                    Accessible.role: Accessible.CheckBox
                    Accessible.checked: checked
                    checked: root.shake
                    onToggled: value => root.shake = value
                }
                Text {
                    Layout.fillWidth: true
                    text: qsTr("Maximum magnification") + " · " + root.limit + "×"
                    color: ValoraTheme.text
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: ValoraTheme.typeBody
                    wrapMode: Text.Wrap
                }
                ValoraSlider {
                    objectName: "cursor-draft-limit"
                    Layout.fillWidth: true
                    Layout.preferredWidth: 150
                    Accessible.name: qsTr("Maximum magnification")
                    from: 4; to: 8; stepSize: 1
                    value: root.limit
                    onMoved: next => root.limit = next
                }
            }

            ValoraSurface {
                Layout.fillWidth: true
                visible: root.snippet !== ""
                implicitHeight: code.implicitHeight + 20
                surfaceRadius: ValoraTheme.radius
                idleColor: ValoraTheme.background
                idleBorderColor: ValoraTheme.border
                showSheen: false
                showInnerRim: false
                Text {
                    id: code
                    objectName: "cursor-draft-snippet"
                    width: Math.max(1, parent.width - 20)
                    anchors.centerIn: parent
                    text: root.snippet
                    font.family: "Monospace"
                    font.pixelSize: ValoraTheme.typeClock
                    color: ValoraTheme.text
                    wrapMode: Text.WrapAnywhere
                    textFormat: Text.PlainText
                }
            }

            ValoraActionButton {
                objectName: "cursor-draft-copy"
                Layout.fillWidth: true
                icon: root.copied ? "check" : "content_copy"
                label: root.copied ? qsTr("Copied") : qsTr("Copy config draft")
                emphasized: root.snippet !== ""
                enabled: root.snippet !== ""
                onTriggered: root.copy()
            }
            Text {
                Layout.fillWidth: true
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeClock
                color: ValoraTheme.textMuted
                wrapMode: Text.Wrap
                text: qsTr("Only paste into the correct config after reviewing the upstream guide. Back up your config first. Legacy syntax requires the plugin to stay loaded.")
            }
        }

        ValoraActionButton {
            id: sourceButton
            objectName: "cursor-draft-source"
            Layout.fillWidth: true
            label: qsTr("Read upstream configuration guide")
            icon: "open_in_new"
            onTriggered: Qt.openUrlExternally(root.documentation || "https://github.com/VirtCode/hypr-dynamic-cursors#configuration")
        }
    }
}
