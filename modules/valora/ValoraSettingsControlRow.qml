pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.modules.valora.config

ValoraSurface {
    id: root

    property var entry: null
    // Explicit bindings for controls owned by a service, such as a Scene's
    // temporary policy. Registry-backed rows continue to edit ValoraConfig.
    property var serviceBinding: null
    property bool lastRow: false
    property bool highlighted: false
    property bool standalone: false
    property Component leading: null
    signal edited()

    readonly property bool toggleRow: root.entry?.type === "toggle"
    readonly property bool numberRow: root.entry?.type === "number"
    readonly property bool textRow: root.entry?.type === "text"
    readonly property bool choiceRow: root.entry?.type === "choice"
    readonly property var choiceOptions: root.entry?.options ?? []
    readonly property bool rowHovered: enabled && (rowHover.hovered || activeFocus)
    readonly property bool compactRow: width < 560
    readonly property bool stacked: (numberRow && compactRow) || ((textRow || choiceRow) && width < 450)
    readonly property bool showIcon: !compactRow || (root.toggleRow && width >= 274)

    implicitHeight: Math.max(root.stacked ? 82 : 58, editorLayout.implicitHeight + 16)
    height: implicitHeight
    enabled: !entry?.requiresKey || ValoraConfig[entry.requiresKey] === (entry.requiresValue ?? true)
    opacity: enabled ? 1 : ValoraMotion.disabledOpacity
    objectName: root.entry?.key ?? ""
    activeFocusOnTab: root.toggleRow
    surfaceRadius: standalone ? ValoraTheme.radius : ValoraTheme.radiusSmall
    Accessible.role: toggleRow ? Accessible.CheckBox : Accessible.Grouping
    Accessible.name: entry?.label ?? ""
    Accessible.description: entry?.detail ?? ""
    Accessible.checked: toggleRow && !!currentValue
    Accessible.onPressAction: if (enabled && toggleRow) writeValue(!Boolean(currentValue))
    active: root.highlighted
    idleColor: standalone ? ValoraTheme.surfaceDeep : "transparent"
    showSheen: false
    showInnerRim: false
    hovered: root.rowHovered
    hoverColor: ValoraTheme.surfaceHover
    activeColor: ValoraTheme.accentSoft
    activeBorderColor: "transparent"
    border.width: root.activeFocus ? 2 : root.standalone || root.highlighted ? 1 : 0
    border.color: root.highlighted || root.activeFocus ? ValoraTheme.accent : ValoraTheme.borderFaint
    showStateRail: false

    readonly property var currentValue: !entry ? undefined
        : serviceBinding ? serviceBinding.value
        : entry.style ? ValoraConfig.style[entry.key] : ValoraConfig[entry.key]

    function focusEditor(): void {
        if (!root.enabled || !root.visible) return
        const editor = root.toggleRow ? root : control.item
        if (root.textRow) editor?.focusInput()
        else editor?.forceActiveFocus(Qt.TabFocusReason)
    }

    function writeValue(value): void {
        if (!entry || value === root.currentValue) return
        if (root.serviceBinding) {
            root.serviceBinding.write(value)
            root.edited()
            return
        }
        const prior = ValoraConfig.lastControlEdit
        const now = Date.now()
        const sameGesture = entry.type === "number" && prior?.key === entry.key
            && prior.after === root.currentValue && now - prior.time < 450
        ValoraConfig.lastControlEdit = {
            key: entry.key, style: Boolean(entry.style), time: now,
            preset: !entry.customBar ? undefined : sameGesture ? prior.preset : ValoraConfig.barStylePreset,
            before: sameGesture ? prior.before : root.currentValue, after: value
        }
        if (entry.style) {
            const next = Object.assign({}, ValoraConfig.style)
            next[entry.key] = value
            ValoraConfig.style = ValoraConfig.sanitizeStyle(next)
        } else {
            ValoraConfig[root.entry.key] = value
            if (entry.customBar) ValoraConfig.barStylePreset = "custom"
        }
        root.edited()
    }

    function changeNumber(delta: real): void {
        if (!root.entry)
            return
        const current = Number(root.currentValue ?? 0)
        const minimum = Number(root.entry.min)
        const maximum = Number(root.entry.max)
        root.writeValue(Math.max(minimum, Math.min(maximum, Number((current + delta).toFixed(6)))))
    }

    function numberText(): string {
        if (!root.entry)
            return ""
        const value = Number(root.currentValue ?? 0)
        if (root.entry.unit === "percent")
            return Math.round(value * 100) + "%"
        if (root.entry.unit)
            return Math.round(value) + " " + root.entry.unit
        const step = Number(root.entry.step ?? 1)
        if (step > 0 && step < 0.1)
            return value.toFixed(2)
        if (step > 0 && step < 1)
            return value.toFixed(1)
        return String(Math.round(value))
    }

    function currentChoiceIndex(): int {
        if (!root.entry || root.choiceOptions.length === 0)
            return -1
        const current = String(root.currentValue ?? "")
        for (let i = 0; i < root.choiceOptions.length; ++i) {
            const option = root.choiceOptions[i]
            if (String(option.value) === current || (option.aliases ?? []).includes(current))
                return i
        }
        return 0
    }

    function setChoice(index: int): void {
        if (!root.entry || index < 0 || index >= root.choiceOptions.length)
            return
        const optionValue = root.choiceOptions[index].value
        root.writeValue(optionValue)
    }

    function changeChoice(delta: int): void {
        if (!root.entry || root.choiceOptions.length === 0)
            return
        const current = Math.max(0, root.currentChoiceIndex())
        root.setChoice((current + delta + root.choiceOptions.length) % root.choiceOptions.length)
    }

    readonly property string rowIcon: {
        if (entry?.icon) return entry.icon
        const key = String(entry?.key ?? "").toLowerCase()
        if (key.includes("volume")) return "volume_up"
        if (key.includes("mic")) return "mic"
        if (key.includes("brightness")) return "brightness_6"
        if (key.includes("night") || key.includes("temperature")) return "nightlight"
        if (key.includes("wallpaper")) return "wallpaper"
        if (key.includes("dock")) return "dock_to_bottom"
        if (key.includes("notification")) return "notifications"
        if (key.includes("capture")) return "screenshot"
        if (key.includes("awake")) return "bedtime"
        if (key.includes("launcher")) return "search"
        if (key.includes("media")) return "music_note"
        if (key.includes("avatar")) return "account_circle"
        if (key.includes("profile")) return "person"
        if (key.includes("ethernet")) return "lan"
        if (key.includes("network")) return "wifi"
        if (key.includes("bluetooth")) return "bluetooth"
        if (key.includes("password")) return "password"
        if (key.includes("weather")) return "partly_cloudy_day"
        if (key.includes("corner")) return "crop_free"
        if (key.includes("lock")) return "lock"
        if (key.includes("osd")) return "tune"
        if (key.includes("workspace")) return "grid_view"
        if (key.includes("focustime")) return "timelapse"
        return numberRow ? "tune" : textRow ? "edit" : "settings"
    }

    // Each row builds just its own editor. In particular sliders no longer
    // create hidden popup windows and text fields for every number.
    GridLayout {
        id: editorLayout
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: root.width < 380 ? ValoraTheme.spacing : ValoraTheme.panelPadding
        anchors.verticalCenter: parent.verticalCenter
        columns: root.stacked ? 1 : 2
        columnSpacing: ValoraTheme.spacingLarge
        rowSpacing: 4

        RowLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: ValoraTheme.spacing + 2

            Loader {
                active: root.showIcon && !!root.leading
                visible: active
                Layout.preferredWidth: 22
                Layout.preferredHeight: 22
                sourceComponent: root.leading
            }
            ValoraIcon {
                visible: root.showIcon && !root.leading
                text: root.rowIcon
                iconSize: 18
                color: root.highlighted || root.activeFocus || (root.toggleRow && root.currentValue)
                    ? ValoraTheme.accent : ValoraTheme.textMuted
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 2
                Text {
                    Layout.fillWidth: true
                    font.family: ValoraTheme.interfaceFont
                    text: root.entry?.label ?? ""
                    color: ValoraTheme.text
                    font.pixelSize: ValoraTheme.typeBody
                    font.weight: Font.DemiBold
                    maximumLineCount: 2
                    wrapMode: Text.Wrap
                    elide: Text.ElideRight
                }
                Text {
                    Layout.fillWidth: true
                    visible: text.length > 0
                    font.family: ValoraTheme.interfaceFont
                    text: root.entry?.detail ?? ""
                    color: ValoraTheme.textMuted
                    font.pixelSize: ValoraTheme.typeClock
                    wrapMode: Text.Wrap
                    maximumLineCount: root.compactRow ? 4 : 3
                    elide: Text.ElideRight
                    ValoraHint { visible: rowHover.hovered && parent.truncated; text: root.entry?.detail ?? "" }
                }
            }

            Text {
                visible: root.numberRow
                Layout.minimumWidth: 44
                horizontalAlignment: Text.AlignRight
                text: visible ? root.numberText() : ""
                color: ValoraTheme.accent
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeBody
                font.weight: Font.DemiBold
                font.features: ({ "tnum": 1 })
            }
        }

        Loader {
            id: control
            Layout.fillWidth: root.stacked
            Layout.minimumWidth: root.stacked ? 0 : Layout.preferredWidth
            Layout.preferredWidth: root.stacked ? -1 : root.toggleRow ? 44
                : root.numberRow ? Math.min(256, root.width * 0.32)
                : root.choiceRow ? Math.min(232, root.width * 0.39) : Math.min(342, root.width * 0.43)
            Layout.preferredHeight: root.toggleRow ? 26 : root.numberRow ? 26 : 36
            sourceComponent: !root.entry ? null : root.toggleRow ? switchEditor
                : root.numberRow ? sliderEditor : root.choiceRow ? choiceEditor : textEditor
        }
    }

    Component {
        id: switchEditor
        ValoraSwitch {
            Accessible.ignored: true
            checked: !!root.currentValue
            enabled: false
            opacity: 1
        }
    }
    Component {
        id: sliderEditor
        ValoraSlider {
            Accessible.name: root.entry?.label ?? ""
            from: Number(root.entry?.min ?? 0)
            to: Number(root.entry?.max ?? 1)
            stepSize: Number(root.entry?.step ?? 1)
            value: Number(root.currentValue ?? 0)
            trackHeight: 8
            wheelEnabled: false
            onMoved: value => root.writeValue(value)
        }
    }
    Component {
        id: choiceEditor
        ValoraSettingsChoice {
            model: root.choiceOptions
            currentIndex: root.currentChoiceIndex()
            Accessible.name: root.entry?.label ?? ""
            onActivated: index => root.setChoice(index)
        }
    }
    Component {
        id: textEditor
        ValoraSurface {
            function focusInput(): void { field.forceActiveFocus(Qt.TabFocusReason) }
            surfaceRadius: ValoraTheme.radiusSmall
            raised: false
            active: field.activeFocus
            showSheen: false
            showInnerRim: false
            idleColor: ValoraTheme.backgroundElevated
            activeColor: ValoraTheme.surfaceHover
            idleBorderColor: ValoraTheme.borderStrong
            activeBorderColor: ValoraTheme.accent
            TextInput {
                id: field
                objectName: "field-" + (root.entry?.key ?? "")
                Accessible.name: root.entry?.label ?? ""
                font.family: ValoraTheme.interfaceFont
                activeFocusOnTab: true
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                verticalAlignment: TextInput.AlignVCenter
                text: String(root.currentValue ?? "")
                color: ValoraTheme.text
                selectionColor: ValoraTheme.accentSoft
                selectedTextColor: ValoraTheme.text
                font.pixelSize: ValoraTheme.typeBody
                clip: true
                onEditingFinished: root.writeValue(text.trim())
                Keys.onEscapePressed: {
                    text = Qt.binding(() => String(root.currentValue ?? ""))
                    root.forceActiveFocus()
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    visible: !field.text && !field.activeFocus
                    font: field.font
                    color: ValoraTheme.textMuted
                    text: root.entry?.placeholder ?? qsTr("Default")
                    elide: Text.ElideRight
                }
            }
        }
    }

    ValoraDivider {
        visible: !root.lastRow && !root.standalone
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            leftMargin: ValoraTheme.panelPadding
            rightMargin: ValoraTheme.panelPadding
        }
        height: 1
        color: ValoraTheme.borderFaint
        opacity: 0.62
    }

    HoverHandler {
        id: rowHover
    }

    MouseArea {
        id: settingMouse
        anchors.fill: parent
        enabled: root.toggleRow
        acceptedButtons: Qt.LeftButton
        cursorShape: Qt.PointingHandCursor
        onPressed: root.forceActiveFocus()
        onClicked: {
            if (root.entry)
                root.writeValue(!Boolean(root.currentValue))
        }
    }

    Keys.onPressed: event => {
        if (!root.entry)
            return
        if (root.toggleRow && (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
            root.writeValue(!Boolean(root.currentValue))
            event.accepted = true
        } else if (root.numberRow && event.key === Qt.Key_Left) {
            root.changeNumber(-Number(root.entry?.step ?? 0))
            event.accepted = true
        } else if (root.numberRow && event.key === Qt.Key_Right) {
            root.changeNumber(Number(root.entry?.step ?? 0))
            event.accepted = true
        } else if (root.choiceRow && event.key === Qt.Key_Left) {
            root.changeChoice(-1)
            event.accepted = true
        } else if (root.choiceRow && event.key === Qt.Key_Right) {
            root.changeChoice(1)
            event.accepted = true
        }
    }
}
