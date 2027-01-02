pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.modules.valora.config
import "ValoraShortcuts.js" as Shortcuts

Item {
    id: root

    property string section: "keybinds"
    property string target: ""
    property string feedback: ""
    readonly property var actions: ValoraSettingsPageRegistry.shellBindings
    readonly property var presets: [
        { id: "zen", label: qsTr("Zen"), icon: "spa", scale: 0.92, spring: 1.0, inertia: 0.5, curve: "balanced", timing: [240, 300, 220, 170, 14] },
        { id: "snappy", label: qsTr("Snappy"), icon: "bolt", scale: 0.78, spring: 1.2, inertia: 0.25, curve: "snappy", timing: [170, 220, 160, 120, 10] },
        { id: "fluid", label: qsTr("Fluid"), icon: "waves", scale: 1.05, spring: 0.8, inertia: 0.75, curve: "soft", timing: [330, 420, 300, 240, 18] },
        { id: "off", label: qsTr("Off"), icon: "motion_photos_off", scale: 0 }
    ]

    function goTo(control: string): void {
        const name = control.toLowerCase()
        const styleTarget = ["motionScale", "motionAmount", "motionSpring", "motionInertia", "settingsTransition"]
            .find(key => key.toLowerCase() === name)
        section = name === "motion" || styleTarget !== undefined || name.startsWith("timing-")
            ? "motion" : name === "applications" ? "applications" : "keybinds"
        target = styleTarget ?? control
        feedback = ""
        viewport.contentY = 0
        Qt.callLater(root.reveal)
    }

    function reveal(): void {
        const item = body.item?.select(root.target)
        if (!item || !item.visible) {
            viewport.contentY = 0
            return
        }
        const destination = item.mapToItem(viewport.contentItem, 0, 0).y - 10
        viewport.contentY = Math.max(0, Math.min(destination, viewport.contentHeight - viewport.height))
        if (item instanceof ValoraSettingsControlRow) item.focusEditor()
        else if (item.enabled) item.forceActiveFocus(Qt.ShortcutFocusReason)
    }

    function keybindValue(key: string): string {
        return String(ValoraConfig.keybinds?.[key] ?? "")
    }

    function ownerName(key: string): string {
        const action = root.actions.find(row => row.key === key)
        if (action) return action.label
        return root.keybindValue(key.replace(/Keys$/, "Name")) || qsTr("Application shortcuts")
    }

    function editBinding(key: string, value: string): void {
        const next = Object.assign({}, ValoraConfig.keybinds)
        next[key] = value.trim()
        ValoraConfig.editGroup({ keybinds: ValoraConfig.sanitizeKeybinds(next) })
    }

    function resetActions(): void {
        // Reset only shell actions. An app command must keep both its text and its binding.
        const next = ValoraConfig.defaultKeybinds()
        for (const key of Object.keys(next)) {
            if (key.startsWith("app")) next[key] = root.keybindValue(key)
        }
        for (const row of root.actions) {
            const owner = Shortcuts.owner(next, row.key, next[row.key])
            if (owner) {
                root.feedback = qsTr("%1 is already used by %2").arg(next[row.key]).arg(root.ownerName(owner))
                return
            }
        }
        ValoraConfig.editGroup({ keybinds: next })
        root.feedback = ""
    }

    function animationsFor(preset): var {
        if (preset.id === "off")
            return Object.assign({}, ValoraConfig.animations, { enabled: false })
        const [windowMs, workspaceMs, layerMs, fadeMs, workspaceDistance] = preset.timing
        return ValoraConfig.sanitizeAnimations({ enabled: true, windowMs, workspaceMs, layerMs, fadeMs, workspaceDistance, curve: preset.curve })
    }

    function matches(preset): bool {
        const settings = root.animationsFor(preset)
        return Math.abs(Number(ValoraConfig.style.motionScale) - preset.scale) < 0.001
            && (preset.id === "off" || (Math.abs(Number(ValoraConfig.style.motionSpring ?? 1) - preset.spring) < 0.001
                && Math.abs(Number(ValoraConfig.style.motionInertia ?? 0.5) - preset.inertia) < 0.001))
            && Object.keys(settings).every(key => ValoraConfig.animations[key] === settings[key])
    }

    function applyMotionPreset(preset): void {
        const next = Object.assign({}, ValoraConfig.style)
        next.motionScale = preset.scale
        if (preset.id !== "off") {
            next.motionSpring = preset.spring
            next.motionInertia = preset.inertia
        }
        ValoraConfig.editGroup({ animations: root.animationsFor(preset), style: ValoraConfig.sanitizeStyle(next) })
    }

    function setAnimation(key: string, value): void {
        const next = Object.assign({}, ValoraConfig.animations)
        next[key] = value
        ValoraConfig.editGroup({ animations: ValoraConfig.sanitizeAnimations(next) })
    }

    ValoraSettingsTabs {
        id: tabs
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(ValoraTheme.settingsWidth(root.width), 590)
        y: 8
        labels: [qsTr("Keybinds"), qsTr("Apps"), qsTr("Motion")]
        currentIndex: root.section === "keybinds" ? 0 : root.section === "motion" ? 2 : 1
        onChosen: index => root.goTo(["keybinds", "applications", "motion"][index])
    }

    Flickable {
        id: viewport
        anchors.fill: parent
        anchors.topMargin: tabs.y + tabs.height + 2
        contentWidth: width
        contentHeight: body.implicitHeight + 24
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        Loader {
            id: body
            anchors.horizontalCenter: parent.horizontalCenter
            width: ValoraTheme.settingsWidth(root.width)
            y: 10
            sourceComponent: root.section === "keybinds" ? shellPage
                : root.section === "motion" ? motionPage : applicationsPage
        }
    }

    component Hint: Text {
        property bool warning: false
        Layout.fillWidth: true
        color: warning ? ValoraTheme.critical : ValoraTheme.textMuted
        font.family: ValoraTheme.interfaceFont
        font.pixelSize: ValoraTheme.typeClock
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
    }

    Component {
        id: shellPage

        ColumnLayout {
            id: bindings
            spacing: 9

            property string category: ""
            readonly property var matches: {
                const text = filter.text.trim()
                const available = category ? root.actions.filter(entry => entry.category === category) : root.actions
                if (!text) return category ? available.map(entry => entry.key) : null
                const entries = available.map(entry => ValoraSettingsPageRegistry.indexEntry(
                    entry, [entry.category, root.keybindValue(entry.key), Shortcuts.canonical(root.keybindValue(entry.key))]))
                return ValoraSettingsPageRegistry.rankedSearch(entries, text).map(row => row.key)
            }

            function select(key: string): Item {
                filter.clear()
                category = ""
                if (!key.startsWith("bind-")) return null
                const i = root.actions.findIndex(row => row.key === key.slice(5))
                return rows.itemAt(i)?.recorder ?? null
            }

            // The shortcut map can be filtered by its real action categories.
            // Unlike reset, choosing a category does not edit any bindings.
            GridLayout {
                Layout.fillWidth: true
                columns: width < 430 ? 2 : 3
                columnSpacing: 6
                rowSpacing: 6
                Repeater {
                    model: [...new Set(root.actions.map(action => action.category))]
                    delegate: ValoraActionButton {
                        required property string modelData
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        dense: true
                        objectName: "shortcut-category-" + modelData
                        label: modelData + " · " + root.actions.filter(action => action.category === modelData).length
                        selected: bindings.category === modelData
                        onTriggered: {
                            bindings.category = selected ? "" : modelData
                            viewport.contentY = 0
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                ValoraSettingsFilter {
                    id: filter
                    Layout.fillWidth: true
                    Layout.minimumWidth: 40
                    placeholderText: qsTr("Find an action or a shortcut")
                    onTextChanged: {
                        root.feedback = ""
                        root.target = ""
                        viewport.contentY = 0
                    }
                    onAccepted: {
                        const key = bindings.matches?.[0]
                        if (key) rows.itemAt(root.actions.findIndex(row => row.key === key))?.recorder.forceActiveFocus()
                    }
                }
                ValoraActionButton {
                    label: root.width < 465 ? qsTr("Reset") : qsTr("Reset shortcuts")
                    icon: "restart_alt"
                    onTriggered: root.resetActions()
                }
            }

            Hint {
                text: root.feedback || (bindings.matches?.length === 0 ? qsTr("No matching shortcuts")
                    : qsTr("Press a shortcut to edit it. Backspace clears it. Esc cancels."))
                warning: root.feedback !== ""
            }

            ValoraSurface {
                Layout.fillWidth: true
                visible: bindings.matches?.length !== 0
                implicitHeight: actionColumn.implicitHeight + 10
                showSheen: false
                showInnerRim: false
                idleColor: ValoraTheme.surfaceDeep
                surfaceRadius: ValoraTheme.radiusLarge

                Column {
                    id: actionColumn
                    width: parent.width - 18
                    anchors.centerIn: parent
                    Repeater {
                        id: rows
                        model: root.actions
                        delegate: Rectangle {
                            id: row
                            required property var modelData
                            property alias recorder: shortcut
                            visible: !bindings.matches || bindings.matches.includes(modelData.key)
                            width: actionColumn.width
                            height: labels.implicitHeight + 16
                            radius: ValoraTheme.radiusSmall
                            color: shortcut.activeFocus || root.target === "bind-" + modelData.key
                                ? ValoraTheme.accentSoft : hover.hovered ? ValoraTheme.surfaceHover : "transparent"
                            HoverHandler { id: hover }
                            GridLayout {
                                id: labels
                                anchors.centerIn: parent
                                width: parent.width - 14
                                columns: width < 330 ? 1 : 2
                                columnSpacing: 12
                                rowSpacing: 6

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 11
                                    ValoraIcon {
                                        visible: row.width > 452
                                        text: row.modelData.icon
                                        color: shortcut.activeFocus ? ValoraTheme.accent : ValoraTheme.textMuted
                                        iconSize: 18
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 3
                                        Text {
                                            Layout.fillWidth: true
                                            text: row.modelData.label
                                            color: ValoraTheme.text
                                            font.family: ValoraTheme.interfaceFont
                                            font.pixelSize: ValoraTheme.typeBody
                                            font.weight: Font.DemiBold
                                            wrapMode: Text.Wrap
                                        }
                                        Hint {
                                            text: shortcut.warning || row.modelData.detail
                                            warning: shortcut.warning !== ""
                                            visible: warning || row.width >= 525 || shortcut.recording
                                        }
                                    }
                                }

                                ShortcutRecorder {
                                    id: shortcut
                                    Layout.preferredWidth: Math.min(204, labels.width * 0.52)
                                    Layout.fillWidth: labels.columns === 1
                                    configKey: row.modelData.key
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    component ShortcutRecorder: ValoraActionButton {
        id: recorder
        required property string configKey
        readonly property string current: root.keybindValue(configKey)
        readonly property string owner: Shortcuts.owner(ValoraConfig.keybinds, configKey, current)
        readonly property bool recording: capture.activeFocus
        property string refused: ""
        readonly property string warning: refused || (owner ? qsTr("%1 is already used by %2")
            .arg(current).arg(root.ownerName(owner)) : "")

        objectName: "shortcut-" + configKey
        label: recording ? qsTr("Press shortcut…") : current || qsTr("Disabled")
        icon: recording ? "keyboard_alt" : warning ? "warning" : "keyboard"
        selected: recording
        destructive: warning !== ""
        Accessible.name: root.ownerName(configKey) + " · " + label
        Accessible.description: warning
        onTriggered: {
            refused = ""
            capture.forceActiveFocus()
        }

        // Keep navigation and shortcut capture separate. Losing focus to
        // another row or page cancels the recording without saving anything.
        Item {
            id: capture
            anchors.fill: parent
            Keys.onShortcutOverride: event => event.accepted = true
            Keys.onPressed: event => {
                event.accepted = true
                if (event.isAutoRepeat) return
                const plain = event.modifiers === Qt.NoModifier
                if (plain && event.key === Qt.Key_Escape) {
                    recorder.forceActiveFocus()
                    return
                }
                const clear = plain && event.key === Qt.Key_Backspace
                const combo = clear ? "" : Shortcuts.fromEvent(event)
                if (!clear && !combo) return
                const owner = Shortcuts.owner(ValoraConfig.keybinds, recorder.configKey, combo)
                if (owner)
                    recorder.refused = qsTr("%1 is already used by %2").arg(combo).arg(root.ownerName(owner))
                else
                    root.editBinding(recorder.configKey, combo)
                recorder.forceActiveFocus()
            }
        }
    }

    Component {
        id: applicationsPage
        ColumnLayout {
            spacing: 10
            function select(key: string): Item { return null }
            Hint {
                text: qsTr("Give each command a shortcut. Clear the shortcut with Backspace to keep the command for later.")
            }
            Repeater {
                model: 4
                delegate: ValoraSurface {
                    id: app
                    required property int index
                    readonly property string prefix: "app" + (index + 1)
                    implicitHeight: appFields.implicitHeight + 20
                    Layout.fillWidth: true
                    surfaceRadius: ValoraTheme.radiusLarge
                    showInnerRim: false
                    showSheen: false
                    idleColor: ValoraTheme.surfaceDeep
                    ColumnLayout {
                        id: appFields
                        anchors.centerIn: parent
                        width: parent.width - 22
                        spacing: 3
                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                Layout.fillWidth: true
                                color: ValoraTheme.text
                                font.family: ValoraTheme.interfaceFont
                                font.pixelSize: ValoraTheme.typeBody
                                font.weight: Font.DemiBold
                                text: qsTr("Application %1").arg(app.index + 1)
                                wrapMode: Text.Wrap
                            }
                            ShortcutRecorder {
                                id: appKey
                                Layout.preferredWidth: Math.min(204, appFields.width * 0.56)
                                configKey: app.prefix + "Keys"
                            }
                        }
                        Hint {
                            visible: text !== ""
                            warning: true
                            text: appKey.warning || (appKey.current && !root.keybindValue(app.prefix + "Command")
                                ? qsTr("Add a command to activate this shortcut.") : "")
                        }
                        Repeater {
                            model: ["Name", "Command"]
                            delegate: ValoraSettingsControlRow {
                                id: field
                                required property string modelData
                                readonly property bool command: modelData === "Command"
                                Layout.fillWidth: true
                                lastRow: command
                                entry: ({
                                    key: app.prefix + modelData, type: "text", icon: command ? "terminal" : "apps",
                                    label: command ? qsTr("Command") : qsTr("Application name"),
                                    placeholder: command ? qsTr("Command, e.g. firefox or kitty") : qsTr("Application name")
                                })
                                serviceBinding: ({
                                    value: root.keybindValue(field.entry.key),
                                    write: value => root.editBinding(field.entry.key, value)
                                })
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: motionPage
        ColumnLayout {
            spacing: 9

            function select(key: string): Item {
                if (key === "settingsTransition") return opening
                if (key === "motionScale") return durationScale
                if (key === "motionAmount") return amplitude
                if (key === "motionSpring") return springResponse
                if (key === "motionInertia") return springInertia
                const rows = ValoraSettingsPageRegistry.animationRows
                const index = rows.findIndex(row => "timing-" + row.key === key)
                return index < 0 ? null : timings.itemAt(index)
            }

            ValoraSettingsSummary {
                Layout.fillWidth: true
                icon: "animation"
                title: qsTr("Motion Studio")
                detail: qsTr("Tune Valora feedback and compositor transitions independently.")
            }

            GridLayout {
                Layout.fillWidth: true
                columns: width < 515 ? 2 : 4
                columnSpacing: 7
                rowSpacing: 7
                Repeater {
                    model: root.presets
                    delegate: ValoraActionButton {
                        required property var modelData
                        objectName: "motion-preset-" + modelData.id
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        label: modelData.label
                        icon: modelData.icon
                        selected: root.matches(modelData)
                        onTriggered: root.applyMotionPreset(modelData)
                    }
                }
            }

            ValoraSurface {
                id: motionGallery
                objectName: "motion-gallery"
                Layout.fillWidth: true
                implicitHeight: motionContent.implicitHeight + 20
                idleColor: ValoraTheme.surfaceDeep
                surfaceRadius: ValoraTheme.radiusLarge
                showSheen: false
                showInnerRim: false
                property real phase: 1
                readonly property bool canMove: ValoraMotion.panelTransformEnabled
                readonly property bool canFade: ValoraMotion.panelMotionEnabled

                function play(): void {
                    if (!visible || !canFade) return
                    // A second click retargets the current frame. The
                    // miniature stays readable while the preview rewinds.
                    pulse.stop()
                    pulse.start()
                }
                onCanFadeChanged: if (!canFade) {
                    pulse.stop()
                    phase = 1
                }
                onVisibleChanged: if (!visible) {
                    pulse.stop()
                    phase = 1
                }

                ColumnLayout {
                    id: motionContent
                    anchors.centerIn: parent
                    width: Math.max(0, parent.width - 22)
                    spacing: 9

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            color: ValoraTheme.text
                            font.family: ValoraTheme.interfaceFont
                            font.weight: Font.DemiBold
                            font.pixelSize: ValoraTheme.typeTitle
                            text: qsTr("Motion preview")
                            wrapMode: Text.Wrap
                        }
                        ValoraActionButton {
                            objectName: "motion-replay"
                            label: qsTr("Replay")
                            icon: "replay"
                            enabled: motionGallery.canFade
                            onTriggered: motionGallery.play()
                        }
                    }
                    // Show a miniature of the same three floating pod surfaces,
                    // center sheet and workspace marker as the shell rather than
                    // a generic row of rectangles. Replay remains the real
                    // motion policy and interruptible spring preview below.
                    ValoraSurface {
                        Layout.fillWidth: true
                        implicitHeight: 138
                        surfaceRadius: ValoraTheme.radiusLarge
                        idleColor: ValoraTheme.background
                        showInnerRim: false
                        showSheen: false
                        idleBorderColor: ValoraTheme.borderFaint
                        clip: true
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 9
                            spacing: 5
                            Repeater {
                                model: ["apps", "search", "tune"]
                                delegate: ValoraSurface {
                                    required property int index
                                    required property string modelData
                                    width: index === 1 ? 64 : 34
                                    height: 23
                                    surfaceRadius: ValoraTheme.radiusLarge
                                    idleColor: ValoraTheme.surfaceRaised
                                    idleBorderColor: ValoraTheme.borderStrong
                                    opacity: motionGallery.phase
                                    showSheen: false
                                    transform: Translate {
                                        x: motionGallery.canMove ? (index - 1) * 12 * (1 - motionGallery.phase) * ValoraMotion.strength : 0
                                        y: motionGallery.canMove ? -8 * (1 - motionGallery.phase) * ValoraMotion.strength : 0
                                    }
                                    ValoraIcon {
                                        anchors.centerIn: parent
                                        text: parent.modelData
                                        iconSize: 13
                                        color: index === 1 ? ValoraTheme.accent : ValoraTheme.textMuted
                                    }
                                }
                            }
                        }
                        ValoraSurface {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 36
                            width: Math.min(parent.width - 18, 244)
                            height: 91
                            surfaceRadius: ValoraTheme.radiusLarge
                            idleColor: ValoraTheme.surfaceRaised
                            idleBorderColor: ValoraTheme.borderStrong
                            showSheen: false
                            showInnerRim: false
                            opacity: motionGallery.phase
                            scale: motionGallery.canMove ? 1 - 0.045 * (1 - motionGallery.phase) * ValoraMotion.strength : 1
                            transform: Translate {
                                y: motionGallery.canMove ? 12 * (1 - motionGallery.phase) * ValoraMotion.strength : 0
                            }
                            Column {
                                anchors.centerIn: parent
                                width: parent.width - 16
                                spacing: 5
                                Rectangle {
                                    width: parent.width
                                    height: 22
                                    radius: ValoraTheme.radiusSmall
                                    color: ValoraTheme.surfaceDeep
                                    border.color: ValoraTheme.borderFaint
                                    ValoraIcon { anchors.left: parent.left; anchors.leftMargin: 7; anchors.verticalCenter: parent.verticalCenter; text: "search"; iconSize: 12; color: ValoraTheme.textMuted }
                                }
                                Repeater {
                                    model: 2
                                    delegate: Rectangle {
                                        required property int index
                                        width: parent.width
                                        height: 16
                                        radius: ValoraTheme.radiusSmall
                                        color: index === 0 ? ValoraTheme.accentSoft : ValoraTheme.surfaceDeep
                                        Row {
                                            anchors.left: parent.left
                                            anchors.leftMargin: 6
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 6
                                            ValoraIcon { text: index === 0 ? "apps" : "tune"; iconSize: 12; color: ValoraTheme.accent }
                                            Rectangle { width: Math.max(12, Math.min(80, parent.parent.width - 42)); height: 3; anchors.verticalCenter: parent.verticalCenter; radius: 2; color: ValoraTheme.textMuted }
                                        }
                                    }
                                }
                            }
                        }
                    }
                    Hint {
                        text: qsTr("Choose a workspace or toggle the switch to try spring feedback.")
                    }
                    Rectangle {
                        id: workspaceTrack
                        objectName: "motion-workspace-track"
                        Layout.fillWidth: true
                        implicitHeight: 46
                        radius: ValoraTheme.radius
                        color: ValoraTheme.surfaceRaised
                        clip: true
                        property int currentIndex: 0

                        ValoraSelectionHighlight {
                            objectName: "motion-workspace-marker"
                            delegates: workspaceDots
                            currentIndex: workspaceTrack.currentIndex
                            stretchAxis: Qt.Horizontal
                            ink: ValoraTheme.accentSoft
                        }
                        Row {
                            id: workspaceRow
                            anchors.fill: parent
                            anchors.margins: 6
                            spacing: 6
                            Repeater {
                                id: workspaceDots
                                model: 3
                                ValoraActionButton {
                                    required property int index
                                    objectName: "motion-workspace-" + index
                                    Accessible.name: qsTr("Workspace preview %1").arg(index + 1)
                                    width: Math.max(0, (workspaceRow.width - 12) / 3)
                                    height: workspaceRow.height
                                    label: String(index + 1)
                                    dense: true
                                    selected: index === workspaceTrack.currentIndex
                                    idleColor: "transparent"
                                    activeColor: "transparent"
                                    border.width: activeFocus ? 2 : 0
                                    onTriggered: workspaceTrack.currentIndex = index
                                }
                            }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        Hint {
                            text: qsTr("Toggle sample")
                        }
                        ValoraSwitch {
                            id: sampleSwitch
                            objectName: "motion-switch-sample"
                            Accessible.name: qsTr("Toggle sample")
                            onToggled: value => checked = value
                        }
                    }
                    Hint {
                        visible: !motionGallery.canMove
                        text: qsTr("Transform motion is paused by your settings, battery policy or Gaming Mode.")
                    }
                    Hint {
                        text: motionGallery.canFade
                            ? qsTr("Valora shell motion") + " · " + String(ValoraMotion.panelEnterDuration) + " " + qsTr("ms")
                            : qsTr("Animations off")
                    }
                }

                SequentialAnimation {
                    id: pulse
                    NumberAnimation {
                        target: motionGallery
                        property: "phase"
                        to: 0.32
                        duration: Math.round(ValoraMotion.panelEnterDuration * 0.32)
                        easing.type: ValoraMotion.easeStandard
                    }
                    NumberAnimation {
                        target: motionGallery
                        property: "phase"
                        to: 1
                        duration: Math.round(ValoraMotion.panelEnterDuration * 0.68)
                        easing.type: ValoraMotion.easeEnter
                    }
                }
            }

            ValoraSettingsControlRow {
                id: opening
                Layout.fillWidth: true
                standalone: true
                highlighted: root.target === "settingsTransition"
                entry: ({
                    key: "settingsTransition", type: "choice", style: true, icon: "picture_in_picture",
                    label: qsTr("Opening settings"),
                    detail: ValoraConfig.style.settingsTransition === "off"
                        ? qsTr("Open settings directly over your desktop.")
                        : ValoraConfig.style.settingsTransition === "wallpaper"
                        ? qsTr("Animate the wallpaper without capturing open windows.")
                        : qsTr("Zoom out and blur one frame of this display. The frame stays in memory during the transition."),
                    options: [
                        { value: "desktop", label: qsTr("Desktop view") },
                        { value: "wallpaper", label: qsTr("Wallpaper only") },
                        { value: "off", label: qsTr("No backdrop") }
                    ]
                })
            }

            ValoraSurface {
                Layout.fillWidth: true
                implicitHeight: physicsControls.implicitHeight + 10
                idleColor: ValoraTheme.surfaceDeep
                surfaceRadius: ValoraTheme.radiusLarge
                showSheen: false
                showInnerRim: false
                ColumnLayout {
                    id: physicsControls
                    anchors.centerIn: parent
                    width: parent.width - 12
                    spacing: 0
                    ValoraSettingsControlRow {
                        id: durationScale
                        Layout.fillWidth: true
                        highlighted: root.target === "motionScale"
                        entry: ({
                            key: "motionScale", style: true, type: "number", icon: "speed",
                            label: qsTr("Valora shell motion"),
                            detail: qsTr("Scale shell transition durations; smaller values are faster."),
                            min: 0, max: 1.4, step: 0.05, unit: "percent"
                        })
                    }

                    ValoraSettingsControlRow {
                        id: amplitude
                        Layout.fillWidth: true
                        highlighted: root.target === "motionAmount"
                        entry: ({
                            key: "motionAmount", style: true, type: "number", icon: "swap_horiz",
                            label: qsTr("Movement intensity"),
                            detail: qsTr("Adjust travel and spring feedback. Zero keeps fades without movement."),
                            min: 0, max: 1, step: 0.05, unit: "percent"
                        })
                    }

                    ValoraSettingsControlRow {
                        id: springResponse
                        Layout.fillWidth: true
                        highlighted: root.target === "motionSpring"
                        entry: ({
                            key: "motionSpring", style: true, type: "number", icon: "animation",
                            label: qsTr("Spring response"),
                            detail: qsTr("Adjust the stiffness of switches, sliders and workspace markers."),
                            min: 0.65, max: 1.35, step: 0.05, unit: "percent"
                        })
                    }

                    ValoraSettingsControlRow {
                        id: springInertia
                        lastRow: true
                        Layout.fillWidth: true
                        highlighted: root.target === "motionInertia"
                        entry: ({
                            key: "motionInertia", style: true, type: "number", icon: "motion_photos_on",
                            label: qsTr("Spring inertia"),
                            detail: qsTr("Higher inertia lets spring feedback settle more gradually."),
                            min: 0, max: 1, step: 0.05, unit: "percent"
                        })
                    }
                }
            }

            ValoraSurface {
                Layout.fillWidth: true
                implicitHeight: details.implicitHeight + 10
                idleColor: ValoraTheme.surfaceDeep
                surfaceRadius: ValoraTheme.radiusLarge
                showSheen: false
                showInnerRim: false
                Column {
                    id: details
                    anchors.centerIn: parent
                    width: parent.width - 12
                    Repeater {
                        id: timings
                        model: ValoraSettingsPageRegistry.animationRows
                        delegate: ValoraSettingsControlRow {
                            id: timing
                            required property int index
                            required property var modelData
                            width: details.width
                            entry: modelData
                            highlighted: root.target === "timing-" + modelData.key
                            lastRow: index === timings.count - 1
                            enabled: modelData.type === "toggle" || Boolean(ValoraConfig.animations.enabled)
                            serviceBinding: ({
                                value: ValoraConfig.animations[modelData.key],
                                write: value => root.setAnimation(timing.modelData.key, value)
                            })
                        }
                    }
                }
            }
        }
    }
}
