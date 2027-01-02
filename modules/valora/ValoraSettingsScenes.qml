pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts
import qs.modules.valora.services
import qs.modules.valora.config

Item {
    id: root

    property int tab: 0
    property string behaviorScene: ValoraScenes.editableSceneIds.includes(ValoraScenes.activeSceneId)
        ? ValoraScenes.activeSceneId : "gaming"
    property string rulePattern: ""
    property string ruleScene: "gaming"
    property string ruleMatch: "exact"
    property string wallpaperDraft: ""
    property string wallpaperDraftScene: ""
    function stageWallpaper(path): void {
        const clean = ValoraPaths.cleanPath(path)
        root.wallpaperDraft = ValoraScenes.validWallpaperPath(clean) ? clean : ""
        root.wallpaperDraftScene = root.wallpaperDraft ? root.behaviorScene : ""
    }
    function clearWallpaperDraft(): void {
        root.wallpaperDraft = ""
        root.wallpaperDraftScene = ""
    }
    onBehaviorSceneChanged: clearWallpaperDraft()
    onTabChanged: clearWallpaperDraft()

    FileDialog {
        id: sceneFileDialog
        property string targetScene: ""
        title: qsTr("Choose scene wallpaper")
        fileMode: FileDialog.OpenFile
        currentFolder: ValoraPaths.fileUrl(ValoraPaths.pictures || ValoraPaths.home)
        nameFilters: ["PNG · JPEG · WebP · AVIF · BMP (*.png *.jpg *.jpeg *.webp *.avif *.bmp *.PNG *.JPG *.JPEG *.WEBP *.AVIF *.BMP)"]
        onAccepted: if (targetScene === root.behaviorScene && root.tab === 0)
            root.stageWallpaper(selectedFile)
    }

    property string scheduleStart: "09:00"
    property string scheduleEnd: "18:00"
    property string scheduleDays: "weekdays"
    property string scheduleScene: "work"
    property var editingTimeRule: null
    property string scheduleFeedback: ""
    readonly property var dayChoices: [
        { id: "daily", label: qsTr("Every day") },
        { id: "weekdays", label: qsTr("Weekdays") },
        { id: "weekends", label: qsTr("Weekends") }
    ]
    readonly property var themeChoices: [{value: "", label: qsTr("Use regular theme")}]
        .concat(ValoraTheme.presets.map(preset => ({value: preset.id, label: preset.name})))
    readonly property bool validSchedule: ValoraScenes.minuteFromText(scheduleStart) >= 0
        && ValoraScenes.minuteFromText(scheduleEnd) >= 0
        && ValoraScenes.minuteFromText(scheduleStart) !== ValoraScenes.minuteFromText(scheduleEnd)
    readonly property bool scheduleFull: !editingTimeRule && ValoraScenes.timeRules.length >= ValoraScenes.timeRuleLimit
        && !ValoraScenes.timeRules.some(rule => rule.days === root.scheduleDays
            && rule.start === ValoraScenes.minuteFromText(root.scheduleStart)
            && rule.end === ValoraScenes.minuteFromText(root.scheduleEnd))
    readonly property var policy: ValoraScenes.policyFor(behaviorScene)
    readonly property var matchChoices: [
        { id: "exact", label: qsTr("Exact appId"), icon: "target" },
        { id: "prefix", label: qsTr("Starts with"), icon: "first_page" },
        { id: "contains", label: qsTr("Contains text"), icon: "manage_search" }
    ]
    readonly property var switches: [
        { key: "notificationPolicy", label: qsTr("Do Not Disturb"), icon: "notifications_off",
            detail: qsTr("Pause notification popups while this Scene is active"), onValue: "dnd" },
        { key: "keepAwake", label: qsTr("Keep Awake"), icon: "bedtime_off",
            detail: qsTr("Temporarily inhibit idle and sleep") },
        { key: "gameMode", label: qsTr("Game Mode"), icon: "sports_esports",
            detail: qsTr("Use the low-latency Hyprland profile") },
        { key: "dockPolicy", label: qsTr("Hide Dock"), icon: "dock_to_bottom",
            detail: qsTr("Keep the Dock hidden unless you reveal it"), onValue: "hide" },
        { key: "widgetPolicy", label: qsTr("Hide desktop widgets"), icon: "widgets",
            detail: qsTr("Keep your widget layout but hide the desktop faces"), onValue: "hide" },
        { key: "soundPolicy", label: qsTr("Quiet interface sounds"), icon: "volume_off",
            detail: qsTr("Pause only Valora interface sounds; system audio stays unchanged"), onValue: "quiet" },
        { key: "osdPolicy", label: qsTr("Quiet automatic OSD"), icon: "notifications_paused",
            detail: qsTr("Hide automatic volume and brightness popups; manual OSD remains available"), onValue: "quiet" }
    ]
    readonly property var activeMatchRule: ValoraScenes.matchingRuleFor(ValoraScenes.activeAppId)
    readonly property string normalized: rulePattern.trim().toLowerCase()
    readonly property bool existing: ValoraScenes.appRules.some(rule =>
        rule.match === root.ruleMatch && rule.pattern === root.normalized)
    readonly property bool full: !existing && ValoraScenes.appRules.length >= ValoraScenes.ruleLimit
    readonly property bool resumable: ValoraScenes.autoSwitchEnabled && ValoraScenes.manualOverride
    property string feedback: ""

    function goTo(control: string): void {
        root.tab = control === "sceneSchedule" ? 2 : ["sceneAutoSwitch", "sceneRules"].includes(control) ? 1 : 0
        list.contentY = 0
        if (control === "sceneRules") Qt.callLater(root.focusPattern)
        else if (control === "sceneAutoSwitch") autoRow.focusEditor()
        else if (control === "sceneSchedule") Qt.callLater(root.focusSchedule)
    }

    function focusSchedule(): void {
        if (root.tab === 2) page.item?.startField?.forceActiveFocus(Qt.ShortcutFocusReason)
    }

    function focusPattern(): void {
        const input = page.item?.patternInput
        if (!input) return
        input.forceActiveFocus(Qt.ShortcutFocusReason)
        input.selectAll()
    }

    function fill(rule): void {
        root.ruleScene = rule.scene
        root.ruleMatch = rule.match
        root.rulePattern = rule.pattern
        root.feedback = ""
        list.contentY = 0
        root.focusPattern()
    }

    function saveRule(): void {
        const pattern = root.normalized
        if (!pattern || root.full) return
        if (!ValoraScenes.setRule(pattern, root.ruleMatch, root.ruleScene)) {
            root.feedback = qsTr("Check the application ID.")
            return
        }
        root.feedback = qsTr("Saved %1 · %2").arg(pattern).arg(ValoraScenes.describe(root.ruleScene).label)
        root.rulePattern = ""
    }

    function editSchedule(rule): void {
        root.editingTimeRule = rule
        root.scheduleStart = ValoraScenes.timeText(rule.start)
        root.scheduleEnd = ValoraScenes.timeText(rule.end)
        root.scheduleDays = rule.days
        root.scheduleScene = rule.scene
        root.scheduleFeedback = ""
        list.contentY = 0
    }

    function saveSchedule(): void {
        if (!root.validSchedule || root.scheduleFull) return
        if (!ValoraScenes.setTimeRule(root.scheduleStart, root.scheduleEnd, root.scheduleDays,
                root.scheduleScene, root.editingTimeRule)) {
            root.scheduleFeedback = qsTr("Check the time range and existing rules.")
            return
        }
        root.editingTimeRule = null
        root.scheduleFeedback = qsTr("Schedule saved")
    }

    ValoraSettingsTabs {
        id: tabs
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(ValoraTheme.settingsWidth(root.width), 520)
        y: 8
        labels: [qsTr("Scene behavior"), qsTr("Application rules"), qsTr("Schedule")]
        currentIndex: root.tab
        onChosen: index => {
            root.tab = index
            list.contentY = 0
        }
    }

    Flickable {
        id: list
        anchors.fill: parent
        anchors.topMargin: tabs.y + tabs.height + 2
        contentWidth: width
        contentHeight: page.y + page.implicitHeight + 14
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        // The two rule editors share one automation policy. Keep its
        // switch and focus target alive when the loader changes pages.
        ValoraSettingsControlRow {
            id: autoRow
            y: 10
            width: ValoraTheme.settingsWidth(list.width)
            anchors.horizontalCenter: parent.horizontalCenter
            visible: root.tab !== 0
            standalone: true
            entry: ({ type: "toggle", key: "sceneAutoSwitch", icon: "auto_mode",
                label: qsTr("Automatic scene switching"),
                detail: qsTr("Scheduled scenes and application rules use the same switch.") })
            serviceBinding: ({ value: ValoraScenes.autoSwitchEnabled,
                write: checked => ValoraScenes.setAutoSwitch(checked) })
        }

        Loader {
            id: page
            y: autoRow.visible ? autoRow.y + autoRow.height + ValoraTheme.spacing : 10
            anchors.horizontalCenter: parent.horizontalCenter
            width: ValoraTheme.settingsWidth(list.width)
            sourceComponent: root.tab === 0 ? modes : root.tab === 1 ? rules : schedules
        }
    }

    Component {
        id: modes

        ColumnLayout {
            spacing: ValoraTheme.spacing

            ValoraSettingsSummary {
                Layout.fillWidth: true
                icon: ValoraScenes.describe(ValoraScenes.activeSceneId).icon
                title: ValoraScenes.autoSceneActive
                    ? qsTr("%1 · Automatic").arg(ValoraScenes.describe(ValoraScenes.activeSceneId).label)
                    : qsTr("Current scene") + " · " + ValoraScenes.describe(ValoraScenes.activeSceneId).label
                detail: (ValoraScenes.autoTimeRule ? ValoraScenes.scheduleSummary(ValoraScenes.autoTimeRule) + "  ·  "
                    : root.resumable ? qsTr("Manual override") + "  ·  " : "")
                    + ValoraScenes.policySummary(ValoraScenes.activeSceneId)
                actions: root.resumable ? resume : null
                Component {
                    id: resume
                    ValoraActionButton {
                        label: qsTr("Resume automatic switching")
                        icon: "auto_mode"
                        onTriggered: ValoraScenes.clearManualOverride()
                    }
                }
            }

            ValoraSceneSwitcher {
                Layout.fillWidth: true
                activationSource: "settings"
                showAutoSwitch: false
                onChosen: sceneId => {
                    if (ValoraScenes.editableSceneIds.includes(sceneId)) root.behaviorScene = sceneId
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 6
                spacing: 8

                Caption {
                    visible: list.width >= 575
                    Layout.fillWidth: true
                    text: qsTr("Edit without switching")
                }
                ValoraSettingsChoice {
                    Layout.fillWidth: list.width < 575
                    Layout.minimumWidth: 0
                    model: ValoraScenes.catalog.filter(scene => ValoraScenes.editableSceneIds.includes(scene.id))
                    currentIndex: model.findIndex(option => option.id === root.behaviorScene)
                    Accessible.name: qsTr("Edit without switching")
                    onActivated: index => root.behaviorScene = model[index].id
                }
                ValoraActionButton {
                    label: qsTr("Reset defaults")
                    icon: "restart_alt"
                    enabled: ValoraScenes.hasPolicyOverride(root.behaviorScene)
                    onTriggered: ValoraScenes.resetScenePolicy(root.behaviorScene)
                }
            }

            ValoraSurface {
                Layout.fillWidth: true
                implicitHeight: policyGrid.implicitHeight + 10
                surfaceRadius: ValoraTheme.radiusLarge
                idleColor: ValoraTheme.surfaceDeep
                showSheen: false
                showInnerRim: false
                GridLayout {
                    id: policyGrid
                    anchors.centerIn: parent
                    width: parent.width - 12
                    columns: width < 602 ? 1 : 2
                    columnSpacing: ValoraTheme.spacingSmall
                    rowSpacing: 0
                    Repeater {
                        model: root.switches
                        delegate: ValoraSettingsControlRow {
                            required property var modelData
                            required property int index
                            lastRow: index >= root.switches.length - policyGrid.columns
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            Layout.minimumWidth: 0
                            entry: Object.assign({ type: "toggle" }, modelData)
                            serviceBinding: ({
                                value: root.policy[modelData.key] === (modelData.onValue ?? true),
                                write: checked => ValoraScenes.setPolicyValue(root.behaviorScene, modelData.key,
                                    modelData.onValue ? (checked ? modelData.onValue : "inherit") : checked)
                            })
                        }
                    }
                }
            }

            ValoraSettingsControlRow {
                Layout.fillWidth: true
                standalone: true
                entry: ({type: "choice", key: "sceneThemePreset", icon: "palette",
                    label: qsTr("Scene theme"),
                    detail: qsTr("Temporarily use a base preset; Material You and manual role colors still apply."),
                    options: root.themeChoices})
                serviceBinding: ({
                    value: root.themeChoices.some(item => item.value === root.policy.themePreset) ? root.policy.themePreset : "",
                    write: value => ValoraScenes.setPolicyValue(root.behaviorScene, "themePreset", value)
                })
            }

            ValoraSurface {
                Layout.fillWidth: true
                implicitHeight: wallpaperBody.implicitHeight + 20
                surfaceRadius: ValoraTheme.radius
                idleColor: ValoraTheme.surfaceDeep
                idleBorderColor: ValoraTheme.borderFaint
                showSheen: false
                showInnerRim: false

                ColumnLayout {
                    id: wallpaperBody
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 10
                    spacing: ValoraTheme.spacingSmall
                    Caption {
                        Layout.fillWidth: true
                        text: qsTr("Scene wallpaper")
                    }
                    Image {
                        id: scenePreview
                        objectName: "sceneWallpaperPreview"
                        Layout.fillWidth: true
                        Layout.preferredHeight: source.toString() ? Math.min(200, width * 0.42) : 0
                        visible: !!source.toString()
                        source: ValoraPaths.fileUrl(root.wallpaperDraft || root.policy.wallpaperPath || "")
                        sourceSize: Qt.size(512, 288)
                        asynchronous: true
                        cache: false
                        fillMode: Image.PreserveAspectCrop
                    }
                    ValoraLabel {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        text: scenePreview.status === Image.Error
                            ? qsTr("Image unavailable. Your regular wallpaper will be used.")
                            : root.wallpaperDraft
                            ? root.wallpaperDraft.split("/").pop()
                            : root.policy.wallpaperPath ? root.policy.wallpaperPath.split("/").pop()
                            : qsTr("Use your regular wallpapers")
                    }
                    ValoraLabel {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        color: ValoraTheme.textMuted
                        text: qsTr("A still image temporarily covers all displays. Saved backgrounds and lock screen stay unchanged.")
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        ValoraActionButton {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            label: qsTr("Choose image")
                            icon: "image"
                            onTriggered: {
                                sceneFileDialog.targetScene = root.behaviorScene
                                ValoraDialogs.show(sceneFileDialog, "settings")
                            }
                        }
                        ValoraActionButton {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            label: qsTr("Use regular wallpaper")
                            visible: !!root.policy.wallpaperPath || !!root.wallpaperDraft
                            onTriggered: {
                                root.clearWallpaperDraft()
                                ValoraScenes.setPolicyValue(root.behaviorScene, "wallpaperPath", "")
                            }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        visible: !!root.wallpaperDraft
                        ValoraActionButton {
                            objectName: "sceneWallpaperApply"
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            label: qsTr("Apply")
                            emphasized: true
                            enabled: scenePreview.status === Image.Ready && root.wallpaperDraftScene === root.behaviorScene
                            onTriggered: {
                                if (ValoraScenes.setPolicyValue(root.behaviorScene, "wallpaperPath", root.wallpaperDraft))
                                    root.clearWallpaperDraft()
                            }
                        }
                        ValoraActionButton {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            label: qsTr("Cancel")
                            onTriggered: root.clearWallpaperDraft()
                        }
                    }
                }
            }

            ValoraSettingsControlRow {
                Layout.fillWidth: true
                standalone: true
                entry: ({ type: "choice", key: "motionHint", icon: "animation",
                    label: qsTr("Motion cadence"), detail: qsTr("Reduced motion always takes priority."),
                    options: [
                        { value: "balanced", label: qsTr("Balanced motion") },
                        { value: "fast", label: qsTr("Fast motion") },
                        { value: "quiet", label: qsTr("Quiet motion") }
                    ] })
                serviceBinding: ({
                    value: root.policy.motionHint,
                    write: value => ValoraScenes.setPolicyValue(root.behaviorScene, "motionHint", value)
                })
            }
        }
    }

    Component {
        id: rules

        ColumnLayout {
            readonly property alias patternInput: patternField
            spacing: ValoraTheme.spacing

            ValoraSettingsSummary {
                Layout.fillWidth: true
                icon: "apps"
                title: ValoraScenes.activeAppId || qsTr("No active application")
                detail: !ValoraScenes.activeAppId ? qsTr("Enter the Wayland application ID below.")
                    : root.activeMatchRule
                    ? qsTr("Matching rule · %1").arg(ValoraScenes.describe(root.activeMatchRule.scene).label)
                    : qsTr("No scene rule matches this application")
                actions: ValoraActionButton {
                    label: qsTr("Use current app")
                    icon: "add"
                    enabled: !!ValoraScenes.activeAppId
                    onTriggered: root.fill({ scene: root.ruleScene, match: "exact", pattern: ValoraScenes.activeAppId })
                }
            }

            GridLayout {
                id: form
                Layout.fillWidth: true
                columns: width < 390 ? 1 : width < 780 ? 2 : 4
                columnSpacing: ValoraTheme.spacingSmall
                rowSpacing: ValoraTheme.spacingSmall
                ValoraSettingsFilter {
                    id: patternField
                    objectName: "scenePatternField"
                    Accessible.name: qsTr("Application ID")
                    Layout.columnSpan: form.columns === 2 ? 2 : 1
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    maximumLength: 180
                    placeholderText: qsTr("Application ID")
                    text: root.rulePattern
                    onTextChanged: {
                        if (text === root.rulePattern) return
                        root.rulePattern = text
                        root.feedback = ""
                    }
                    onAccepted: root.saveRule()
                }
                ValoraSettingsChoice {
                    Layout.fillWidth: form.columns !== 4
                    Layout.minimumWidth: 0
                    objectName: "sceneMatchChoice"
                    model: root.matchChoices
                    currentIndex: model.findIndex(choice => choice.id === root.ruleMatch)
                    Accessible.name: qsTr("Match mode")
                    onActivated: index => root.ruleMatch = model[index].id
                }
                ValoraSettingsChoice {
                    Layout.fillWidth: form.columns !== 4
                    Layout.minimumWidth: 0
                    model: ValoraScenes.catalog
                    currentIndex: model.findIndex(choice => choice.id === root.ruleScene)
                    Accessible.name: qsTr("Scene")
                    onActivated: index => root.ruleScene = model[index].id
                }
                ValoraActionButton {
                    Layout.columnSpan: form.columns === 2 ? 2 : 1
                    Layout.fillWidth: form.columns !== 4
                    enabled: !!root.normalized && !root.full
                    label: root.existing ? qsTr("Update rule") : qsTr("Add rule")
                    icon: root.existing ? "check" : "add"
                    emphasized: enabled
                    onTriggered: root.saveRule()
                }
            }

            Text {
                Layout.fillWidth: true
                font.family: ValoraTheme.interfaceFont
                font.pixelSize: ValoraTheme.typeClock
                color: root.full ? ValoraTheme.error : ValoraTheme.textMuted
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                text: root.full ? qsTr("Limit reached. Remove a rule before adding another.")
                    : root.feedback || qsTr("The first match wins. New rules go to the top.")
            }

            Caption {
                Layout.fillWidth: true
                visible: ValoraScenes.appRules.length > 0
                text: qsTr("Your rules") + "  ·  " + ValoraScenes.appRules.length + " / " + ValoraScenes.ruleLimit
            }

            Repeater {
                model: ValoraScenes.appRules
                delegate: Rule { builtin: false }
            }

            Caption {
                Layout.fillWidth: true
                text: qsTr("Built-in rules")
            }
            Repeater {
                model: ValoraScenes.defaultRules()
                delegate: Rule { builtin: true }
            }
        }
    }

    Component {
        id: schedules

        ColumnLayout {
            readonly property alias startField: scheduleStartField
            spacing: ValoraTheme.spacing

            ValoraSettingsSummary {
                Layout.fillWidth: true
                icon: "schedule"
                title: ValoraScenes.autoTimeRule
                    ? qsTr("%1 · Automatic").arg(ValoraScenes.describe(ValoraScenes.activeSceneId).label)
                    : qsTr("Scheduled scenes")
                detail: ValoraScenes.autoTimeRule
                    ? ValoraScenes.scheduleSummary(ValoraScenes.autoTimeRule)
                    : qsTr("Application rules take priority. A manual selection pauses automation until you switch apps or resume.")
                actions: root.resumable ? resumeSchedule : null
                Component {
                    id: resumeSchedule
                    ValoraActionButton {
                        label: qsTr("Resume automatic switching")
                        icon: "auto_mode"
                        onTriggered: ValoraScenes.clearManualOverride()
                    }
                }
            }

            ValoraSurface {
                Layout.fillWidth: true
                implicitHeight: scheduleForm.implicitHeight + 2 * ValoraTheme.spacing
                surfaceRadius: ValoraTheme.radiusLarge
                idleColor: ValoraTheme.surfaceDeep
                showSheen: false
                showInnerRim: false
                ColumnLayout {
                    id: scheduleForm
                    anchors.centerIn: parent
                    width: Math.max(0, parent.width - 2 * ValoraTheme.spacing)
                    spacing: ValoraTheme.spacingSmall
                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: ValoraTheme.spacingSmall
                        rowSpacing: ValoraTheme.spacingSmall

                        Caption { Layout.fillWidth: true; text: qsTr("Start time") }
                        Caption { Layout.fillWidth: true; text: qsTr("End time") }
                        ValoraSettingsFilter {
                            id: scheduleStartField
                            objectName: "sceneScheduleStart"
                            leadingIcon: "schedule"
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            maximumLength: 5
                            placeholderText: "09:00"
                            Accessible.name: qsTr("Start time")
                            text: root.scheduleStart
                            onTextChanged: {
                                if (text !== root.scheduleStart) root.scheduleStart = text
                            }
                            onAccepted: root.saveSchedule()
                        }
                        ValoraSettingsFilter {
                            objectName: "sceneScheduleEnd"
                            leadingIcon: "schedule"
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            maximumLength: 5
                            placeholderText: "18:00"
                            Accessible.name: qsTr("End time")
                            text: root.scheduleEnd
                            onTextChanged: {
                                if (text !== root.scheduleEnd) root.scheduleEnd = text
                            }
                            onAccepted: root.saveSchedule()
                        }
                        ValoraSettingsChoice {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            model: root.dayChoices
                            currentIndex: model.findIndex(option => option.id === root.scheduleDays)
                            Accessible.name: qsTr("Schedule days")
                            onActivated: index => root.scheduleDays = model[index].id
                        }
                        ValoraSettingsChoice {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            model: ValoraScenes.catalog
                            currentIndex: model.findIndex(option => option.id === root.scheduleScene)
                            Accessible.name: qsTr("Scene")
                            onActivated: index => root.scheduleScene = model[index].id
                        }
                        ValoraActionButton {
                            objectName: "sceneScheduleSave"
                            Layout.columnSpan: 2
                            Layout.fillWidth: true
                            enabled: root.validSchedule && !root.scheduleFull
                            label: root.editingTimeRule ? qsTr("Update rule") : qsTr("Add rule")
                            icon: root.editingTimeRule ? "check" : "add"
                            emphasized: enabled
                            onTriggered: root.saveSchedule()
                        }
                        ValoraActionButton {
                            Layout.columnSpan: 2
                            Layout.fillWidth: true
                            visible: !!root.editingTimeRule
                            label: qsTr("Cancel")
                            icon: "close"
                            onTriggered: {
                                root.editingTimeRule = null
                                root.scheduleFeedback = ""
                            }
                        }
                    }

                    ValoraLabel {
                        Layout.fillWidth: true
                        color: !root.validSchedule || root.scheduleFull ? ValoraTheme.error : ValoraTheme.textMuted
                        wrapMode: Text.Wrap
                        text: !root.validSchedule ? qsTr("Use HH:mm (24-hour time); start and end must differ.")
                            : root.scheduleFull ? qsTr("Limit reached. Remove a rule before adding another.")
                            : root.scheduleFeedback || qsTr("Overnight ranges end on the following day. The newest matching schedule wins.")
                    }
                }
            }

            Caption {
                Layout.fillWidth: true
                text: qsTr("Your rules") + " · " + ValoraScenes.timeRules.length + " / " + ValoraScenes.timeRuleLimit
            }

            Repeater {
                model: ValoraScenes.timeRules
                delegate: ValoraSurface {
                    id: scheduleCard
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: Math.max(74, scheduleInner.implicitHeight + 20)
                    surfaceRadius: ValoraTheme.radius
                    raised: false
                    showSheen: false
                    showInnerRim: false
                    idleBorderColor: ValoraTheme.borderFaint
                    active: !!ValoraScenes.autoTimeRule
                        && ValoraScenes.timeRuleKey(ValoraScenes.autoTimeRule) === ValoraScenes.timeRuleKey(modelData)
                    activeBorderColor: ValoraTheme.accentBorder
                    ColumnLayout {
                        id: scheduleInner
                        anchors.centerIn: parent
                        width: parent.width - 20
                        spacing: 5
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: ValoraTheme.spacingSmall
                            ValoraIcon {
                                text: ValoraScenes.describe(scheduleCard.modelData.scene).icon
                                color: ValoraTheme.accent
                                iconSize: 18
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                Caption {
                                    Layout.fillWidth: true
                                    text: ValoraScenes.describe(scheduleCard.modelData.scene).label
                                }
                                ValoraLabel {
                                    Layout.fillWidth: true
                                    text: ValoraScenes.scheduleSummary(scheduleCard.modelData)
                                    wrapMode: Text.Wrap
                                    font.pixelSize: ValoraTheme.typeLabel
                                }
                            }
                            ValoraIconButton {
                                icon: "edit"
                                buttonSize: 32
                                Accessible.name: qsTr("Edit rule") + " · " + ValoraScenes.scheduleSummary(scheduleCard.modelData)
                                onClicked: root.editSchedule(scheduleCard.modelData)
                            }
                            ValoraIconButton {
                                icon: "delete"
                                buttonSize: 32
                                emphasisColor: ValoraTheme.error
                                Accessible.name: qsTr("Remove") + " · " + ValoraScenes.scheduleSummary(scheduleCard.modelData)
                                onClicked: {
                                    if (root.editingTimeRule && ValoraScenes.timeRuleKey(root.editingTimeRule)
                                            === ValoraScenes.timeRuleKey(scheduleCard.modelData))
                                        root.editingTimeRule = null
                                    ValoraScenes.removeTimeRule(scheduleCard.modelData)
                                    root.scheduleFeedback = ""
                                }
                            }
                        }
                        Rectangle {
                            objectName: "sceneScheduleTimeline"
                            Layout.fillWidth: true
                            Layout.preferredHeight: 5
                            radius: 2.5
                            color: ValoraTheme.surfaceRaised
                            readonly property real start: scheduleCard.modelData.start / 1440
                            readonly property real end: scheduleCard.modelData.end / 1440
                            Rectangle {
                                objectName: "sceneScheduleDaySpan"
                                x: parent.width * parent.start
                                width: parent.width * (parent.end > parent.start ? parent.end - parent.start : 1 - parent.start)
                                height: parent.height
                                radius: parent.radius
                                color: ValoraTheme.accent
                                opacity: scheduleCard.active ? 1 : 0.65
                            }
                            Rectangle {
                                objectName: "sceneScheduleNextDaySpan"
                                visible: parent.end < parent.start
                                width: parent.width * parent.end
                                height: parent.height
                                radius: parent.radius
                                color: ValoraTheme.accent
                                opacity: scheduleCard.active ? 1 : 0.65
                            }
                        }

                    }
                }
            }
        }
    }

    component Caption: ValoraLabel { font.weight: Font.DemiBold }

    component Rule: ValoraSurface {
        id: ruleCard

        required property var modelData
        required property bool builtin
        readonly property var scene: ValoraScenes.describe(modelData.scene)
        Layout.fillWidth: true
        implicitHeight: 56
        surfaceRadius: ValoraTheme.radius
        raised: false
        showSheen: false
        showInnerRim: false
        idleColor: ValoraTheme.surfaceDeep
        idleBorderColor: ValoraTheme.borderFaint

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 10
            spacing: 8
            ValoraIcon {
                text: ruleCard.scene.icon
                color: ValoraTheme.accent
                iconSize: 18
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 2

                Caption {
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                    text: ruleCard.modelData.pattern
                }
                Text {
                    Layout.fillWidth: true
                    text: root.matchChoices.find(choice => choice.id === ruleCard.modelData.match)?.label
                        + "  ·  " + ruleCard.scene.label
                    font.family: ValoraTheme.interfaceFont
                    font.pixelSize: ValoraTheme.typeLabel
                    color: ValoraTheme.textMuted
                    elide: Text.ElideRight
                }
            }
            ValoraIconButton {
                icon: ruleCard.builtin ? "content_copy" : "edit"
                buttonSize: 32
                Accessible.name: (ruleCard.builtin ? qsTr("Copy rule") : qsTr("Edit rule")) + " · " + ruleCard.modelData.pattern
                onClicked: root.fill(ruleCard.modelData)
            }
            ValoraIconButton {
                visible: !ruleCard.builtin
                icon: "delete"
                buttonSize: 32
                emphasisColor: ValoraTheme.error
                Accessible.name: qsTr("Remove") + " · " + ruleCard.modelData.pattern
                onClicked: {
                    root.feedback = ""
                    ValoraScenes.removeRule(ruleCard.modelData.pattern, ruleCard.modelData.match)
                }
            }
        }
    }
}
