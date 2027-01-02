pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Polkit
import Quickshell.Wayland

Scope {
    id: root

    readonly property var focusedScreen: Quickshell.screens.find(screen => screen.name === Hyprland.focusedMonitor?.name)
        ?? Quickshell.screens[0]
    readonly property var flow: agent.flow
    readonly property bool responseVisible: root.flow?.responseVisible ?? false
    readonly property bool interactionAvailable: !!root.flow?.isResponseRequired && !root.submitting
        && agent.isActive && !root.cancelled && !ValoraState.screenLocked && !!root.focusedScreen
    readonly property string message: String(root.flow?.message ?? "").trim()
    readonly property string actionId: String(root.flow?.actionId ?? "").trim()
    readonly property string supplementaryMessage: String(root.flow?.supplementaryMessage ?? "").trim()
    readonly property bool supplementaryIsError: root.flow?.supplementaryIsError ?? false
    readonly property bool hasError: root.retrying || (root.supplementaryIsError && !!root.supplementaryMessage)
    readonly property string prompt: {
        const value = String(root.flow?.inputPrompt ?? "").trim().replace(/:$/, "")
        return value || (root.responseVisible ? qsTr("Response") : qsTr("Password"))
    }
    property bool submitting: false
    property bool retrying: false
    property bool cancelled: false

    function focusInput(): void {
        Qt.callLater(() => {
            if (!authWindow.visible) return
            if (root.interactionAvailable) inputField.forceActiveFocus()
            else dialog.forceActiveFocus()
        })
    }

    function preparePrompt(): void {
        inputField.text = ""
        root.submitting = false
        root.focusInput()
    }

    function cancel(): void {
        inputField.text = ""
        if (!root.flow || root.cancelled) return
        root.cancelled = true
        root.flow.cancelAuthenticationRequest()
    }

    function submit(): void {
        if (!root.flow || !root.interactionAvailable) return
        root.submitting = true
        root.retrying = false
        // The native flow is the only recipient. No response property,
        // command, clipboard entry or asynchronous binding holds a copy.
        root.flow.submit(inputField.text)
        inputField.text = ""
        root.focusInput()
    }

    function startRequest(): void {
        root.cancelled = false
        root.retrying = false
        root.preparePrompt()
        details.contentY = 0
        if (ValoraState.screenLocked) root.cancel()
    }

    // Other surfaces only need the privacy boundary, never the challenge.
    Binding {
        target: ValoraState
        property: "authenticating"
        value: agent.isActive
    }

    PolkitAgent {
        id: agent
        onAuthenticationRequestStarted: root.startRequest()
        onIsActiveChanged: {
            if (isActive) root.focusInput()
            else {
                inputField.text = ""
                root.submitting = false
                root.retrying = false
            }
        }
        onFlowChanged: {
            inputField.text = ""
            root.cancelled = false
            root.submitting = false
            root.retrying = false
        }
    }

    Connections {
        target: ValoraState
        function onScreenLockedChanged(): void {
            if (ValoraState.screenLocked && root.flow) root.cancel()
        }
    }

    Connections {
        target: root.flow
        ignoreUnknownSignals: true
        function onIsResponseRequiredChanged(): void {
            if (root.flow?.isResponseRequired) root.preparePrompt()
            else inputField.text = ""
        }
        function onInputPromptChanged(): void {
            root.retrying = false
            if (root.flow?.isResponseRequired) root.preparePrompt()
        }
        function onResponseVisibleChanged(): void { inputField.text = "" }
        function onAuthenticationFailed(): void {
            root.retrying = true
            root.preparePrompt()
            if (authWindow.visible && ValoraMotion.panelTransformEnabled) shake.restart()
        }
        function onAuthenticationSucceeded(): void {
            inputField.text = ""
            root.submitting = true
        }
        function onAuthenticationRequestCancelled(): void {
            inputField.text = ""
            root.cancelled = true
            root.submitting = false
        }
    }

    PanelWindow {
        id: authWindow
        screen: root.focusedScreen
        visible: agent.isActive && !!root.flow && !!root.focusedScreen
            && !ValoraState.screenLocked && !root.cancelled
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        exclusiveZone: 0
        WlrLayershell.namespace: "quickshell:valora-polkit"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        property real reveal: 0
        readonly property real entrance: ValoraMotion.panelTransformEnabled ? 1 - reveal : 0
        readonly property bool compact: width < 500 || height < 400
        onVisibleChanged: {
            if (visible) {
                Qt.callLater(() => { if (authWindow.visible) authWindow.reveal = 1 })
                root.focusInput()
            } else {
                inputField.text = ""
                reveal = 0
                shake.stop()
                nudge.x = 0
            }
        }
        Behavior on reveal {
            enabled: authWindow.visible && ValoraMotion.panelMotionEnabled
            NumberAnimation { duration: ValoraMotion.panelEnterDuration; easing.type: ValoraMotion.easeEmphasized }
        }

        Rectangle {
            anchors.fill: parent
            color: ValoraTheme.dark
                ? Qt.rgba(0.005, 0.008, 0.018, 0.44)
                : Qt.rgba(0.08, 0.08, 0.12, 0.24)
            opacity: authWindow.reveal
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
        }

        ValoraSurface {
            id: dialog
            objectName: "authDialog"
            readonly property int inset: authWindow.compact ? 14 : 22
            readonly property int gap: authWindow.compact ? 10 : 15
            readonly property real fixedHeight: header.height + field.height + actions.height + inset * 2 + gap * 3

            anchors.centerIn: parent
            anchors.verticalCenterOffset: authWindow.entrance * 14
            width: Math.max(1, Math.min(parent.width - 28, 456))
            height: fixedHeight + details.height
            surfaceRadius: ValoraTheme.radiusHero
            raised: true
            color: ValoraTheme.backgroundElevated
            showSheen: false
            showInnerRim: false
            border.color: ValoraTheme.borderStrong
            opacity: authWindow.reveal
            scale: 1 - authWindow.entrance * 0.035
            focus: true
            Accessible.role: Accessible.Dialog
            Accessible.name: qsTr("Authentication required")
            Keys.onEscapePressed: root.cancel()

            Column {
                x: dialog.inset
                y: dialog.inset
                width: parent.width - 2 * dialog.inset
                spacing: dialog.gap

                RowLayout {
                    id: header
                    width: parent.width
                    spacing: 13
                    Rectangle {
                        Layout.preferredWidth: authWindow.compact ? 38 : 48
                        Layout.preferredHeight: Layout.preferredWidth
                        radius: width / 2
                        color: ValoraTheme.accentSoft
                        border.color: ValoraTheme.accentBorder
                        scale: 1 - 0.28 * authWindow.entrance
                        ValoraIcon {
                            anchors.centerIn: parent
                            text: "verified_user"
                            iconSize: authWindow.compact ? 22 : 27
                            fill: 0.14
                            rotation: -14 * authWindow.entrance
                            color: ValoraTheme.accent
                        }
                    }
                    ColumnLayout {
                        spacing: 3
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            text: qsTr("Authentication required")
                            font.family: ValoraTheme.interfaceFont
                            font.pixelSize: authWindow.compact ? 16 : 19
                            font.weight: Font.DemiBold
                            color: ValoraTheme.text
                            wrapMode: Text.Wrap
                        }
                        Text {
                            objectName: "authAction"
                            Layout.fillWidth: true
                            visible: !!root.actionId
                            text: root.actionId
                            textFormat: Text.PlainText
                            font.family: ValoraTheme.interfaceFont
                            font.pixelSize: 12
                            color: ValoraTheme.textMuted
                            elide: Text.ElideMiddle
                            HoverHandler { id: actionHover }
                            ValoraHint { visible: actionHover.hovered && parent.truncated; text: parent.text }
                        }
                    }
                }

                // Keep the response and both actions reachable even with
                // lengthy messages, repeated prompts or a small output.
                Flickable {
                    id: details
                    objectName: "authDetails"
                    width: parent.width
                    height: Math.min(contentHeight, Math.max(32, authWindow.height - dialog.fixedHeight - 28))
                    contentWidth: width
                    contentHeight: copy.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds
                    clip: true
                    Controls.ScrollBar.vertical: Controls.ScrollBar { policy: Controls.ScrollBar.AsNeeded }
                    activeFocusOnTab: contentHeight > height
                    Keys.onDownPressed: contentY = Math.min(contentHeight - height, contentY + 28)
                    Keys.onUpPressed: contentY = Math.max(0, contentY - 28)
                    Keys.onPressed: event => {
                        if (event.key !== Qt.Key_PageUp && event.key !== Qt.Key_PageDown) return
                        const delta = (event.key === Qt.Key_PageUp ? -1 : 1) * height * 0.8
                        contentY = Math.max(0, Math.min(contentHeight - height, contentY + delta))
                        event.accepted = true
                    }

                    Column {
                        id: copy
                        width: parent.width - 12
                        spacing: 9
                        Text {
                            objectName: "authMessage"
                            width: parent.width
                            visible: !!root.message
                            text: root.message
                            textFormat: Text.PlainText
                            font.family: ValoraTheme.interfaceFont
                            font.pixelSize: 14
                            lineHeight: 1.16
                            color: ValoraTheme.text
                            wrapMode: Text.Wrap
                        }
                        Text {
                            objectName: "authNotice"
                            width: parent.width
                            visible: !!text
                            text: root.supplementaryMessage || (root.retrying ? qsTr("Authentication failed. Try again.") : "")
                            textFormat: Text.PlainText
                            font.family: ValoraTheme.interfaceFont
                            font.pixelSize: 13
                            color: root.hasError ? ValoraTheme.critical : ValoraTheme.textMuted
                            wrapMode: Text.Wrap
                        }
                        Text {
                            width: parent.width
                            visible: root.interactionAvailable || root.submitting
                            text: root.prompt
                            textFormat: Text.PlainText
                            font.family: ValoraTheme.interfaceFont
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            color: ValoraTheme.textMuted
                            wrapMode: Text.Wrap
                        }
                    }
                }

                ValoraSurface {
                    id: field
                    width: parent.width
                    height: authWindow.compact ? 42 : 48
                    showInnerRim: false
                    showSheen: false
                    surfaceRadius: ValoraTheme.radius
                    color: ValoraTheme.surfaceDeep
                    border.color: root.hasError ? ValoraTheme.critical
                        : inputField.activeFocus ? ValoraTheme.accent : ValoraTheme.borderStrong
                    transform: Translate { id: nudge }
                    SequentialAnimation {
                        id: shake
                        NumberAnimation { target: nudge; property: "x"; to: -5; duration: 45 }
                        NumberAnimation { target: nudge; property: "x"; to: 4; duration: 60 }
                        NumberAnimation { target: nudge; property: "x"; to: 0; duration: 70 }
                    }

                    ValoraIcon {
                        anchors.left: parent.left
                        anchors.leftMargin: 13
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.responseVisible ? "keyboard" : "lock"
                        color: inputField.activeFocus ? ValoraTheme.accent : ValoraTheme.textMuted
                        iconSize: 20
                    }

                    TextInput {
                        id: inputField
                        ValoraInputPulse { field: inputField }
                        objectName: "authResponse"
                        anchors.fill: parent
                        anchors.leftMargin: 44
                        anchors.rightMargin: 14
                        verticalAlignment: TextInput.AlignVCenter
                        enabled: root.interactionAvailable
                        activeFocusOnTab: enabled
                        Accessible.name: root.prompt
                        color: ValoraTheme.text
                        selectionColor: ValoraTheme.accent
                        selectedTextColor: ValoraTheme.onAccent
                        echoMode: root.responseVisible ? TextInput.Normal : TextInput.Password
                        passwordMaskDelay: 0
                        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                            | (root.responseVisible ? 0 : Qt.ImhHiddenText)
                        font.family: ValoraTheme.interfaceFont
                        font.pixelSize: 16
                        clip: true
                        onAccepted: root.submit()
                        Keys.onEscapePressed: root.cancel()
                    }
                    Rectangle {
                        visible: authWindow.visible && root.submitting
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 1
                        width: parent.width * 0.26
                        height: 2
                        radius: 1
                        color: ValoraTheme.accent
                        x: (parent.width - width) / 2
                        SequentialAnimation on x {
                            running: authWindow.visible && root.submitting && ValoraMotion.panelTransformEnabled
                            loops: Animation.Infinite
                            NumberAnimation { from: 12; to: field.width * 0.74 - 12; duration: 650; easing.type: Easing.InOutSine }
                            NumberAnimation { from: field.width * 0.74 - 12; to: 12; duration: 650; easing.type: Easing.InOutSine }
                        }
                    }
                }

                RowLayout {
                    id: actions
                    width: parent.width
                    spacing: 10
                    AuthButton {
                        objectName: "authCancel"
                        text: qsTr("Cancel")
                        onClicked: root.cancel()
                    }
                    AuthButton {
                        objectName: "authSubmit"
                        text: root.interactionAvailable ? qsTr("Authenticate") : qsTr("Checking…")
                        primary: true
                        enabled: root.interactionAvailable
                        onClicked: root.submit()
                    }
                }
            }
        }
    }

    component AuthButton: Controls.Button {
        id: button
        property bool primary: false
        Layout.fillWidth: true
        Layout.preferredWidth: primary ? 6 : 4
        Layout.minimumWidth: 0
        Layout.preferredHeight: authWindow.compact ? 36 : 40
        padding: 5
        focusPolicy: Qt.StrongFocus
        Accessible.name: text
        opacity: enabled ? 1 : ValoraMotion.disabledOpacity
        Keys.onReturnPressed: if (enabled) clicked()
        Keys.onEnterPressed: if (enabled) clicked()
        HoverHandler { cursorShape: button.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor }
        background: ValoraSurface {
            surfaceRadius: ValoraTheme.radius
            showSheen: false
            showInnerRim: false
            pressed: button.down
            hovered: button.hovered
            idleColor: button.primary ? ValoraTheme.accent : ValoraTheme.surfaceSubtle
            hoverColor: button.primary ? Qt.tint(ValoraTheme.accent, ValoraTheme.highlight) : ValoraTheme.surfaceHover
            pressedColor: button.primary ? ValoraTheme.accent : ValoraTheme.surfacePressed
            border.color: button.activeFocus ? (button.primary ? ValoraTheme.onAccent : ValoraTheme.accent)
                : button.primary ? "transparent" : ValoraTheme.borderStrong
            border.width: button.activeFocus ? 2 : 1
        }
        contentItem: Text {
            text: button.text
            color: button.primary ? ValoraTheme.onAccent : ValoraTheme.text
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: 13
            font.weight: Font.DemiBold
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 11
            elide: Text.ElideRight
        }
    }
}
