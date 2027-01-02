pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

// A bounded Lua example scoped to one explicitly chosen terminal class.
// It neither edits config nor sets global defaults, layers or auth/capture
// behavior. Clipboard changes only when the user explicitly copies.
ValoraSurface {
    id: root

    property var formats: []
    property string documentation: ""
    property bool checking: false
    property string appClass: ""
    property real opacityValue: 0.8
    property real blurValue: 0.8
    property real refractionValue: 0.5
    property real grainValue: 0.1
    property bool copied: false
    readonly property bool supported: !checking && formats.includes("lua")
    readonly property var apps: [
        {label: qsTr("Choose example application"), value: ""},
        {label: "Kitty", value: "kitty"},
        {label: "foot", value: "foot"}
    ]
    readonly property string snippet: output()

    implicitHeight: body.implicitHeight + 24
    surfaceRadius: ValoraTheme.radiusLarge
    idleColor: ValoraTheme.surfaceDeep
    idleBorderColor: activeFocus ? ValoraTheme.accentBorder : ValoraTheme.borderFaint
    showSheen: false
    showInnerRim: false

    function focusEditor(): void {
        if (supported) appChoice.forceActiveFocus(Qt.ShortcutFocusReason)
        else sourceButton.forceActiveFocus(Qt.ShortcutFocusReason)
    }

    function valid(value: real, minimum: real, maximum: real): bool {
        return Number.isFinite(value) && value >= minimum && value <= maximum
    }

    function output(): string {
        if (!root.supported || !["kitty", "foot"].includes(root.appClass)
                || !valid(root.opacityValue, 0.2, 1.0) || !valid(root.blurValue, 0.0, 2.0)
                || !valid(root.refractionValue, 0.0, 1.0) || !valid(root.grainValue, 0.0, 0.5))
            return ""
        const preset = "valora_example_" + root.appClass
        const match = '{ class = "^' + root.appClass + '$", fullscreen = false }'
        return "if hl.plugin.hyprglass then\n"
            + "    local hg = hl.plugin.hyprglass\n"
            + '    hg.preset("' + preset + '", {\n'
            + '        inherits = "subtle",\n'
            + "        glass_opacity = " + root.opacityValue.toFixed(2) + ",\n"
            + "        blur_strength = " + root.blurValue.toFixed(2) + ",\n"
            + "        refraction_strength = " + root.refractionValue.toFixed(2) + ",\n"
            + "        noise_strength = " + root.grainValue.toFixed(2) + ",\n"
            + "        self_sample = 0.0, xray = 0,\n"
            + "    })\n"
            + "    hl.window_rule({ match = " + match + ',\n'
            + '        tag = "+hyprglass_enabled" })\n'
            + "    hl.window_rule({ match = " + match + ',\n'
            + '        tag = "+hyprglass_preset_' + preset + '" })\n'
            + "end\n"
    }

    function copy(): void {
        if (root.snippet === "") return
        Quickshell.clipboardText = root.snippet
        root.copied = true
    }

    onSnippetChanged: copied = false

    component DraftSlider: ColumnLayout {
        id: row
        required property string label
        required property string controlId
        required property real value
        required property real minimum
        required property real maximum
        signal edited(real next)
        spacing: 2

        Text {
            Layout.fillWidth: true
            text: row.label + " · " + row.value.toFixed(1)
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: ValoraTheme.typeBody
            color: ValoraTheme.text
            wrapMode: Text.Wrap
        }

        ValoraSlider {
            objectName: "glass-draft-" + row.controlId
            Layout.fillWidth: true
            Accessible.name: row.label
            from: row.minimum
            to: row.maximum
            stepSize: 0.1
            value: row.value
            onMoved: next => row.edited(next)
        }
    }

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
                    text: "blur_on"
                    color: ValoraTheme.accent
                    iconSize: 22
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3
                Text {
                    Layout.fillWidth: true
                    text: qsTr("HyprGlass application draft")
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: ValoraTheme.typeTitle
                    font.weight: Font.DemiBold
                    color: ValoraTheme.text
                    wrapMode: Text.Wrap
                }
                Text {
                    Layout.fillWidth: true
                    text: qsTr("Example values for one terminal, not a rendered effect.")
                    color: ValoraTheme.textMuted
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: ValoraTheme.typeClock
                    wrapMode: Text.Wrap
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
                : !root.supported ? qsTr("The HyprGlass Lua preset schema is not verified for this session. Use the upstream guide.")
                : qsTr("The documented release and live options match. Choose a terminal using its default class and native transparent background.")
        }

        ColumnLayout {
            Layout.fillWidth: true
            visible: root.supported
            spacing: 9

            ValoraSettingsChoice {
                id: appChoice
                objectName: "glass-draft-app"
                Layout.fillWidth: true
                model: root.apps
                currentIndex: root.apps.findIndex(entry => entry.value === root.appClass)
                Accessible.name: qsTr("Example application")
                onActivated: index => root.appClass = root.apps[index].value
            }

            GridLayout {
                Layout.fillWidth: true
                columns: width < 410 ? 1 : 2
                columnSpacing: 12
                rowSpacing: 8

                DraftSlider {
                    Layout.fillWidth: true
                    controlId: "opacity"
                    label: qsTr("Glass opacity")
                    value: root.opacityValue
                    minimum: 0.2; maximum: 1.0
                    onEdited: next => root.opacityValue = next
                }
                DraftSlider {
                    Layout.fillWidth: true
                    controlId: "blur"
                    label: qsTr("Blur radius scale")
                    value: root.blurValue
                    minimum: 0.0; maximum: 2.0
                    onEdited: next => root.blurValue = next
                }
                DraftSlider {
                    Layout.fillWidth: true
                    controlId: "refraction"
                    label: qsTr("Edge refraction")
                    value: root.refractionValue
                    minimum: 0.0; maximum: 1.0
                    onEdited: next => root.refractionValue = next
                }
                DraftSlider {
                    Layout.fillWidth: true
                    controlId: "grain"
                    label: qsTr("Frosted grain")
                    value: root.grainValue
                    minimum: 0.0; maximum: 0.5
                    onEdited: next => root.grainValue = next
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
                    objectName: "glass-draft-snippet"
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
                objectName: "glass-draft-copy"
                Layout.fillWidth: true
                icon: root.copied ? "check" : "content_copy"
                label: root.copied ? qsTr("Copied") : qsTr("Copy config draft")
                emphasized: root.snippet !== ""
                enabled: root.snippet !== ""
                onTriggered: root.copy()
            }
            Text {
                Layout.fillWidth: true
                color: ValoraTheme.textMuted
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeClock
                wrapMode: Text.Wrap
                text: qsTr("The example excludes fullscreen and does not change global or layer settings. Self-sampling and x-ray are off in this preset. HyprGlass may manage blur and shadows itself. Review before pasting into your Lua config.")
            }
        }

        ValoraActionButton {
            id: sourceButton
            objectName: "glass-draft-source"
            Layout.fillWidth: true
            label: qsTr("Read upstream configuration guide")
            icon: "open_in_new"
            onTriggered: Qt.openUrlExternally(root.documentation || "https://github.com/hyprnux/hyprglass#configuration")
        }
    }
}
