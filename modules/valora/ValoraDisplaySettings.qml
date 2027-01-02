pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts

import qs.modules.valora.services
import "services/MonitorModes.js" as Modes

Item {
    id: root

    readonly property var manager: ValoraMonitorManager
    readonly property var outputs: manager.monitors.filter(Modes.editable)
    property string selectedName: ""
    property var drafts: ({})
    readonly property var screenInfo: outputs.find(item => item.name === selectedName) ?? null
    readonly property var saved: manager.profiles[selectedName] ?? null
    readonly property var original: Modes.draft(screenInfo, manager.currentConfiguration(selectedName), saved)
    readonly property var draft: manager.pendingVerified && manager.pendingMonitorName === selectedName
        ? Modes.draft(screenInfo, Object.assign({}, original, { vrr: manager.pendingConfig?.vrr }), manager.pendingConfig)
        : (drafts[selectedName] ?? original)
    readonly property var resolutions: Modes.options(screenInfo)
    readonly property var group: resolutions.find(item => item.resolution === draft?.resolution) ?? null
    readonly property var timing: Modes.nearest(group, draft?.targetRate)
    readonly property var requested: Modes.request(draft, timing)
    readonly property bool substituted: !!draft && !!timing && !Modes.sameRate(timing.rate, draft.targetRate)
    readonly property bool changed: !!requested && !Modes.equivalent(requested, Modes.request(original, Modes.current(screenInfo)))
    readonly property bool stored: Modes.sameDisplay(screenInfo, saved) && Modes.equivalent(requested, saved)
    readonly property bool busy: manager.busy
    readonly property bool canApply: !busy && !manager.pending && !!requested && !manager.errorMessage && manager.profilesReady
    readonly property string problem: manager.errorMessage || manager.profileError || manager.actionError
    // A previous hyprctl result can outlive a disconnected display. Never
    // show it as editable while the compositor is unavailable. A live trial
    // must keep its Revert button and countdown.
    readonly property bool readOnly: !screenInfo || (!!manager.errorMessage && !manager.pending)
    property bool colors: false
    readonly property bool shortPage: height < 406
    readonly property real inset: (width - ValoraTheme.settingsWidth(width)) / 2
    readonly property var layout: Modes.arrangement(outputs, selectedName, draft, timing)
    readonly property int gap: shortPage ? 7 : ValoraTheme.spacing
    property string focusTarget: ""

    function refreshSelection(): void {
        const keep = ({})
        for (const monitor of root.outputs) {
            const edit = root.drafts[monitor.name]
            if (Modes.sameDisplay(monitor, edit)
                    && Modes.options(monitor).some(g => g.resolution === edit.resolution))
                keep[monitor.name] = edit
        }
        root.drafts = keep
        if (!root.outputs.some(item => item.name === root.selectedName))
            root.selectedName = (root.outputs.find(item => item.focused) ?? root.outputs[0])?.name ?? ""
        Qt.callLater(root.focusRequestedControl)
    }

    function choose(index: int): void {
        if (root.manager.pending || !root.outputs[index]) return
        root.selectedName = root.outputs[index].name
        form.contentY = 0
        monitorList.positionViewAtIndex(index, ListView.Contain)
    }

    function edit(changes): void {
        if (root.manager.pending || !root.draft) return
        const next = Object.assign({}, root.drafts)
        next[root.selectedName] = Object.assign({}, root.draft, changes)
        root.drafts = next
        root.manager.actionError = ""
    }

    function reset(name: string): void {
        const next = Object.assign({}, root.drafts)
        delete next[name]
        root.drafts = next
    }

    function goTo(key: string): void {
        root.colors = !root.manager.pending && ["displayBrightness", "nightLightEnabled", "colorTemperature", "nightLightAutomatic"].includes(key)
        root.focusTarget = key
        Qt.callLater(root.focusRequestedControl)
    }

    function focusRequestedControl(): void {
        if (!root.focusTarget || !root.enabled) return
        if (root.colors) {
            if (!lighting.item) return
            lighting.item.goTo(root.focusTarget)
        } else {
            if (root.readOnly) return
            const target = ({ refreshRate: rateField, resolution: sizeField, displayScale: scaleField,
                rotation: rotationField, adaptiveSync: syncField, colorDepth: depthField })[root.focusTarget]
            if (target) {
                form.contentY = Math.max(0, Math.min(form.contentHeight - form.height, target.y - 6))
                target.focusEditor()
            }
        }
        root.focusTarget = ""
    }

    function frequency(rate: real): string {
        return qsTr("%1 Hz").arg(Modes.formatRate(rate))
    }

    function modeLabel(mode): string {
        return mode ? mode.width + " × " + mode.height + "  ·  " + root.frequency(mode.rate) : ""
    }

    function choices(values, labels): var {
        return values.map((value, i) => ({ value, label: labels[i] }))
    }

    function scales(): var {
        const list = [0.75, 1, 1.25, 1.5, 1.75, 2, 2.5, 3]
        if (root.draft && !list.includes(root.draft.scale)) list.push(root.draft.scale)
        return list.sort((a, b) => a - b).map(value =>
            ({ value, label: Number((value * 100).toFixed(2)) + " %" }))
    }

    Component.onCompleted: {
        root.refreshSelection()
        root.manager.refresh()
    }

    Connections {
        target: ValoraMonitorManager
        function onPendingChanged(): void { if (root.manager.pending) root.colors = false }
        function onMonitorsChanged(): void { root.refreshSelection() }
        function onConfigurationConfirmed(name): void { root.reset(name) }
        function onConfigurationReverted(name): void { root.reset(name) }
    }

    ValoraSettingsTabs {
        id: categories
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(parent.width - 24, 510)
        y: 6
        enabled: !root.manager.pending
        labels: [qsTr("Monitor layout"), qsTr("Brightness & color")]
        currentIndex: root.colors ? 1 : 0
        onChosen: index => {
            root.focusTarget = ""
            root.colors = index === 1
        }
    }

    Loader {
        id: lighting
        anchors.fill: parent
        anchors.topMargin: 50
        active: root.colors
        source: Qt.resolvedUrl("ValoraDisplayColorSettings.qml")
        onLoaded: Qt.callLater(root.focusRequestedControl)
    }

    Flickable {
        id: readout
        objectName: "displayReadout"
        anchors.fill: parent
        anchors.topMargin: 43 + root.gap
        visible: root.readOnly && !root.colors
        enabled: visible
        clip: true
        contentWidth: width
        contentHeight: overview.implicitHeight + 2 * root.gap
        boundsBehavior: Flickable.StopAtBounds
        Controls.ScrollBar.vertical: Controls.ScrollBar { policy: Controls.ScrollBar.AsNeeded }

        ColumnLayout {
            id: overview
            x: root.inset
            width: ValoraTheme.settingsWidth(root.width)
            spacing: root.gap

            ValoraSettingsSummary {
                Layout.fillWidth: true
                icon: "monitor"
                title: root.busy ? qsTr("Detecting displays…")
                    : ValoraDisplay.monitors.length ? qsTr("Display layout is read-only") : qsTr("No active displays found.")
                detail: root.problem || (ValoraDisplay.monitors.length && !root.busy
                    ? qsTr("Refresh to check which display modes Hyprland can change.") : "")
                actions: ValoraActionButton {
                    objectName: "retryDisplays"
                    label: qsTr("Refresh")
                    icon: "refresh"
                    enabled: !root.busy
                    onTriggered: root.manager.refresh()
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: width >= 580 && ValoraDisplay.monitors.length > 1 ? 2 : 1
                uniformCellWidths: true
                columnSpacing: root.gap
                rowSpacing: root.gap
                Repeater {
                    model: readout.visible ? ValoraDisplay.monitors : []
                    delegate: ValoraSettingsSummary {
                        required property var modelData
                        readonly property var output: modelData?.screen
                        Layout.fillWidth: true
                        title: modelData?.name ?? ""
                        detail: output?.width > 0 && output?.height > 0
                            ? qsTr("%1 × %2 logical pixels").arg(output.width).arg(output.height) : ""
                    }
                }
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: root.inset
        anchors.rightMargin: root.inset
        anchors.topMargin: 43 + root.gap
        anchors.bottomMargin: root.gap
        spacing: root.gap
        visible: !root.readOnly && !root.colors

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: root.shortPage ? 52 : 68
            Layout.maximumHeight: Layout.preferredHeight
            Layout.fillHeight: false
            spacing: root.gap
            ListView {
                id: monitorList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                orientation: ListView.Horizontal
                model: root.outputs
                currentIndex: root.outputs.findIndex(item => item.name === root.selectedName)
                boundsBehavior: Flickable.StopAtBounds
                spacing: root.gap
                enabled: !root.manager.pending
                activeFocusOnTab: enabled && count > 1
                keyNavigationEnabled: false
                Accessible.role: Accessible.PageTabList
                Accessible.name: qsTr("Displays")
                Keys.onLeftPressed: root.choose(currentIndex - 1)
                Keys.onRightPressed: root.choose(currentIndex + 1)
                Keys.onPressed: event => {
                    if (event.key !== Qt.Key_Home && event.key !== Qt.Key_End) return
                    root.choose(event.key === Qt.Key_Home ? 0 : monitorList.count - 1)
                    event.accepted = true
                }
                readonly property int slotsVisible: Math.max(1, Math.min(count, Math.floor((width + spacing) / 235)))
                readonly property bool overflow: count > slotsVisible

                delegate: ValoraSurface {
                    id: outputCard
                    required property var modelData
                    required property int index
                    readonly property string modelName: String(modelData.model || "")
                    readonly property string title: modelData.name + (modelName ? "   " + modelName : "")
                    readonly property string status: root.modeLabel(Modes.current(modelData))
                    width: Math.floor((monitorList.width + monitorList.spacing) / monitorList.slotsVisible) - monitorList.spacing
                    height: monitorList.height
                    active: root.selectedName === modelData.name
                    hovered: selectMouse.containsMouse
                    pressed: selectMouse.pressed
                    interactive: true
                    showInnerRim: false
                    border.width: active && monitorList.activeFocus ? 2 : 1
                    activeBorderColor: monitorList.activeFocus ? ValoraTheme.accent : ValoraTheme.accentBorder
                    Accessible.role: Accessible.PageTab
                    Accessible.name: title + " " + status
                    Accessible.selected: active
                    Accessible.onPressAction: root.choose(index)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: ValoraTheme.panelPadding
                        anchors.rightMargin: ValoraTheme.panelPadding
                        spacing: ValoraTheme.spacing
                        Item {
                            Layout.preferredWidth: 42
                            Layout.preferredHeight: 34
                            readonly property bool portrait: outputCard.modelData.transform % 2 !== 0
                            Rectangle {
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: -2
                                width: parent.portrait ? 18 : 40
                                height: parent.portrait ? 30 : 24
                                radius: 4
                                color: outputCard.active ? ValoraTheme.accent : ValoraTheme.surfaceDeep
                                border.color: outputCard.active ? ValoraTheme.accent : ValoraTheme.borderStrong
                                LabelText {
                                    anchors.centerIn: parent
                                    text: outputCard.index + 1
                                    font.weight: Font.DemiBold
                                    color: outputCard.active ? ValoraTheme.onAccent : ValoraTheme.text
                                }
                            }
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                width: 18
                                height: 2
                                radius: 1
                                color: outputCard.active ? ValoraTheme.accent : ValoraTheme.textMuted
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            LabelText {
                                Layout.fillWidth: true
                                text: outputCard.title
                                font.weight: Font.DemiBold
                            }
                            LabelText {
                                Layout.fillWidth: true
                                text: outputCard.status
                                color: ValoraTheme.textMuted
                                font.pixelSize: ValoraTheme.typeClock
                            }
                        }
                    }
                    MouseArea {
                        id: selectMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            monitorList.forceActiveFocus()
                            root.choose(outputCard.index)
                        }
                    }
                }
            }
            Tool {
                visible: monitorList.overflow
                enabled: !root.manager.pending && monitorList.currentIndex > 0
                icon: "chevron_left"
                hint: qsTr("Previous display")
                onClicked: root.choose(monitorList.currentIndex - 1)
            }
            Tool {
                visible: monitorList.overflow
                enabled: !root.manager.pending && monitorList.currentIndex < monitorList.count - 1
                icon: "chevron_right"
                hint: qsTr("Next display")
                onClicked: root.choose(monitorList.currentIndex + 1)
            }
            Tool {
                icon: root.screenInfo?.dpmsStatus ? "bedtime" : "light_mode"
                hint: root.screenInfo?.dpmsStatus ? qsTr("Turn off display") : qsTr("Wake")
                enabled: !root.manager.pending && !root.busy
                onClicked: root.manager.dpms(root.selectedName, !root.screenInfo.dpmsStatus)
            }
            Tool {
                icon: "refresh"
                hint: qsTr("Refresh")
                enabled: !root.busy
                onClicked: root.manager.refresh()
            }
        }

        Flickable {
            id: form
            objectName: "displayForm"
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredHeight: fields.implicitHeight
            Layout.minimumHeight: 0
            contentHeight: fields.implicitHeight
            contentWidth: width
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            enabled: !root.manager.pending
            Controls.ScrollIndicator.vertical: Controls.ScrollIndicator {}
            opacity: enabled ? 1 : 0.62
            Behavior on opacity { NumberAnimation { duration: ValoraMotion.micro } }

            GridLayout {
                id: fields
                width: form.width - (form.contentHeight > form.height ? 8 : 0)
                columnSpacing: ValoraTheme.spacingLarge
                rowSpacing: root.shortPage ? 7 : ValoraTheme.spacingLarge
                columns: width < 390 ? 1 : (width >= 706 || (root.shortPage && width >= 550) ? 3 : 2)
                uniformCellWidths: true

                Rectangle {
                    id: arrangement
                    Layout.fillWidth: true
                    Layout.columnSpan: fields.columns
                    Layout.preferredHeight: Math.min(138, Math.max(80, form.height - 222))
                    visible: root.height >= 440 && fields.width >= 706 && root.layout.items.length > 0
                    radius: ValoraTheme.radiusLarge
                    color: ValoraTheme.surfaceDeep
                    border.color: ValoraTheme.borderFaint
                    clip: true

                    Column {
                        id: extent
                        anchors.left: parent.left
                        anchors.leftMargin: 18
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 5
                        LabelText {
                            text: qsTr("Desktop size")
                            color: ValoraTheme.textMuted
                            font.pixelSize: ValoraTheme.typeClock
                        }
                        LabelText {
                            text: root.layout.width + " × " + root.layout.height
                            color: ValoraTheme.text
                            font.pixelSize: ValoraTheme.typeTitle
                            font.weight: Font.DemiBold
                        }
                    }

                    Item {
                        id: diagram
                        anchors.left: extent.right
                        anchors.leftMargin: 16
                        anchors.right: parent.right
                        anchors.rightMargin: 16
                        anchors.verticalCenter: parent.verticalCenter
                        height: parent.height - 20
                        readonly property real unit: Math.min(width / Math.max(1, root.layout.width),
                            height / Math.max(1, root.layout.height))
                        Repeater {
                            model: arrangement.visible ? root.layout.items : []
                            delegate: Rectangle {
                                id: tile
                                required property int index
                                required property var modelData
                                readonly property bool selected: modelData.name === root.selectedName
                                objectName: "display-tile-" + modelData.name
                                x: (diagram.width - root.layout.width * diagram.unit) / 2
                                    + (modelData.x - root.layout.x) * diagram.unit + 1
                                y: (diagram.height - root.layout.height * diagram.unit) / 2
                                    + (modelData.y - root.layout.y) * diagram.unit + 1
                                width: Math.max(1, modelData.width * diagram.unit - 2)
                                height: Math.max(1, modelData.height * diagram.unit - 2)
                                radius: Math.min(ValoraTheme.radiusSmall, width / 4, height / 4)
                                color: selected ? ValoraTheme.accentSoft : over.hovered ? ValoraTheme.surfaceHover : ValoraTheme.surfaceRaised
                                border.color: selected ? ValoraTheme.accent : ValoraTheme.borderStrong
                                clip: true
                                Accessible.role: Accessible.RadioButton
                                Accessible.name: modelData.name
                                Accessible.checked: selected
                                Accessible.onPressAction: root.choose(index)
                                HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: root.choose(tile.index) }
                                LabelText {
                                    anchors.centerIn: parent
                                    width: Math.max(1, parent.width - 4)
                                    horizontalAlignment: Text.AlignHCenter
                                    text: tile.width > 84 ? tile.modelData.name : String(tile.index + 1)
                                    color: tile.selected ? ValoraTheme.accent : ValoraTheme.text
                                    font.weight: Font.DemiBold
                                    font.pixelSize: ValoraTheme.typeClock
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                }

                Setting {
                    id: sizeField
                    editorId: "displayResolution"
                    title: qsTr("Resolution")
                    labelIcon: "aspect_ratio"
                    options: root.resolutions.map(g => ({ value: g.resolution, label: g.width + " × " + g.height }))
                    selected: root.group?.resolution
                    onPicked: value => root.edit({ resolution: value })
                }
                Setting {
                    id: rateField
                    editorId: "displayRate"
                    title: qsTr("Refresh rate")
                    labelIcon: "speed"
                    options: (root.group?.rates ?? []).map(item => ({ value: item.rate, label: root.frequency(item.rate) }))
                    selected: root.timing?.rate
                    onPicked: value => root.edit({ targetRate: value })
                }
                Setting {
                    id: scaleField
                    editorId: "displayScale"
                    title: qsTr("Scale")
                    labelIcon: "zoom_in"
                    options: root.scales()
                    selected: root.draft?.scale
                    onPicked: value => root.edit({ scale: value })
                }
                Setting {
                    id: rotationField
                    editorId: "displayRotation"
                    title: qsTr("Rotation")
                    labelIcon: "screen_rotation"
                    options: root.choices([0, 1, 2, 3, 4, 5, 6, 7], [
                        qsTr("Normal"), "90°", "180°", "270°", qsTr("Flipped"),
                        qsTr("Flipped 90°"), qsTr("Flipped 180°"), qsTr("Flipped 270°")])
                    selected: root.draft?.transform
                    onPicked: value => root.edit({ transform: value })
                }
                Setting {
                    id: syncField
                    editorId: "displaySync"
                    title: qsTr("Adaptive sync (VRR)")
                    labelIcon: "sync"
                    options: root.choices([-1, 0, 1, 2, 3], [qsTr("Global setting"), qsTr("Off"), qsTr("Always on"),
                        qsTr("Fullscreen"), qsTr("Video / game fullscreen")])
                    selected: root.draft?.vrr
                    onPicked: value => root.edit({ vrr: value })
                }
                Setting {
                    id: depthField
                    editorId: "displayDepth"
                    title: qsTr("Color depth")
                    labelIcon: "palette"
                    options: root.choices([8, 10], [qsTr("8 bit"), qsTr("10 bit")])
                    selected: root.draft?.bitdepth
                    onPicked: value => root.edit({ bitdepth: value })
                }

                GridLayout {
                    Layout.columnSpan: fields.columns
                    Layout.fillWidth: true
                    columns: width >= 445 ? 2 : 1
                    columnSpacing: ValoraTheme.spacingLarge
                    rowSpacing: root.gap
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: ValoraTheme.spacingSmall
                        ValoraIcon {
                            text: "open_with"
                            iconSize: 16
                            color: ValoraTheme.textMuted
                        }
                        LabelText {
                            Layout.fillWidth: true
                            text: qsTr("Automatic position")
                            wrapMode: Text.Wrap
                            font.pixelSize: ValoraTheme.typeClock
                        }
                        ValoraSwitch {
                            checked: !!root.draft?.automatic
                            Accessible.name: qsTr("Automatic position")
                            onToggled: checked => root.edit({ automatic: checked })
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredWidth: parent.columns === 2 ? (fields.width - parent.columnSpacing) / 2 : fields.width
                        spacing: root.gap
                        enabled: !root.draft?.automatic
                        opacity: enabled ? 1 : ValoraMotion.disabledOpacity
                        PositionField {
                            axis: "X"
                            value: root.draft?.x ?? 0
                            onEdited: value => root.edit({ x: value })
                        }
                        PositionField {
                            axis: "Y"
                            value: root.draft?.y ?? 0
                            onEdited: value => root.edit({ y: value })
                        }
                    }
                }
            }
        }

        // Always reachable, including after a resolution or scale change.
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: ValoraTheme.borderFaint
            Rectangle {
                height: 2
                width: parent.width * Math.max(0, root.manager.revertSeconds) / 15
                color: root.manager.revertSeconds <= 5 ? ValoraTheme.warning : ValoraTheme.accent
                visible: root.manager.pending
                Behavior on width {
                    enabled: ValoraMotion.panelTransformEnabled && root.manager.pending
                    NumberAnimation { duration: ValoraMotion.standard; easing.type: ValoraMotion.easeStandard }
                }
            }
        }
        GridLayout {
            id: footer
            Layout.fillWidth: true
            columns: width < 480 ? 1 : 2
            columnSpacing: root.gap
            rowSpacing: root.gap
            LabelText {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                font.pixelSize: ValoraTheme.typeClock
                wrapMode: Text.Wrap
                maximumLineCount: 2
                color: root.manager.pending ? ValoraTheme.accent : root.problem ? ValoraTheme.error
                    : root.substituted ? ValoraTheme.warning : ValoraTheme.textMuted
                text: {
                    if (root.manager.pending)
                        return qsTr("Reverting in %1 s").arg(root.manager.revertSeconds)
                            + (root.problem ? " · " + root.problem : "")
                    if (root.problem) return root.problem
                    if (root.substituted && root.draft && root.timing)
                        return qsTr("%1 is unavailable here. Closest rate: %2.")
                            .arg(root.frequency(root.draft.targetRate)).arg(root.frequency(root.timing.rate))
                    if (root.changed) return qsTr("Changes revert in 15 s unless you confirm.")
                    if (root.stored) return qsTr("This mode will be restored at login.")
                    return qsTr("Save this mode for the next login.")
                }
                Accessible.role: Accessible.StaticText
                Accessible.name: text
            }
            RowLayout {
                Layout.alignment: Qt.AlignRight
                spacing: root.gap
                ValoraActionButton {
                    label: root.manager.pending ? qsTr("Revert") : qsTr("Preferred mode")
                    enabled: root.manager.pending || root.canApply
                    onTriggered: {
                        if (root.manager.pending) root.manager.revertTemporary()
                        else root.manager.resetToPreferred(root.selectedName)
                    }
                }
                ValoraActionButton {
                    id: applyButton
                    Layout.minimumWidth: 108
                    objectName: "displayApply"
                    emphasized: !root.stored || root.manager.pending || root.changed
                    label: root.manager.pending ? (root.manager.pendingVerified ? qsTr("Keep") : qsTr("Checking…"))
                        : root.changed ? qsTr("Test changes") : root.stored ? qsTr("Forget profile") : qsTr("Save profile")
                    enabled: root.manager.pending ? root.manager.pendingVerified : root.canApply
                    onTriggered: {
                        if (root.manager.pending) root.manager.confirmTemporary()
                        else if (root.changed) root.manager.applyTemporary(root.requested)
                        else if (root.stored) root.manager.removeProfile(root.selectedName)
                        else root.manager.saveCurrent(root.selectedName)
                    }
                }
            }
        }
    }

    component LabelText: Text {
        font.family: ValoraTheme.interfaceFont
        font.pixelSize: ValoraTheme.typeBody
        color: ValoraTheme.text
        elide: Text.ElideRight
        textFormat: Text.PlainText
    }

    component Tool: ValoraIconButton {
        id: tool
        required property string hint
        buttonSize: 32
        Accessible.role: Accessible.Button
        Accessible.name: hint
        Accessible.onPressAction: clicked()
        HoverHandler { id: over }
        ValoraHint {
            visible: (over.hovered || tool.activeFocus) && tool.enabled
            text: tool.hint
        }
    }

    component Setting: ColumnLayout {
        id: field
        required property string title
        required property string labelIcon
        property string editorId: ""
        required property var options
        required property var selected
        signal picked(var value)
        function focusEditor(): void { combo.forceActiveFocus() }

        Layout.fillWidth: true
        Layout.minimumWidth: 0
        spacing: 4
        RowLayout {
            Layout.fillWidth: true
            spacing: ValoraTheme.spacingSmall
            ValoraIcon {
                text: field.labelIcon
                iconSize: 16
                color: combo.activeFocus ? ValoraTheme.accent : ValoraTheme.textMuted
            }
            LabelText {
                Layout.fillWidth: true
                text: field.title
                color: combo.activeFocus ? ValoraTheme.accent : ValoraTheme.text
                font.pixelSize: ValoraTheme.typeClock
                font.weight: Font.Medium
            }
        }
        ValoraSettingsChoice {
            id: combo
            objectName: field.editorId
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredHeight: root.shortPage ? 33 : 37
            Accessible.name: field.title
            model: field.options
            currentIndex: field.options.findIndex(item => item.value === field.selected)
            onActivated: index => {
                if (field.options[index]) field.picked(field.options[index].value)
            }
        }
    }

    component PositionField: Rectangle {
        id: position
        required property string axis
        required property int value
        signal edited(int value)

        implicitHeight: 34
        radius: ValoraTheme.radiusSmall
        color: ValoraTheme.surfaceDeep
        border.color: input.activeFocus ? ValoraTheme.accentBorder : ValoraTheme.borderFaint
        Layout.fillWidth: true
        Layout.minimumWidth: 84
        LabelText {
            id: axisLabel
            anchors.left: parent.left
            anchors.leftMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            text: position.axis
            color: ValoraTheme.textMuted
            font.pixelSize: ValoraTheme.typeClock
        }
        TextInput {
            id: input
            ValoraInputPulse { field: input }
            anchors.fill: parent
            anchors.leftMargin: 30
            anchors.rightMargin: 10
            activeFocusOnTab: true
            clip: true
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: ValoraTheme.typeBody
            color: ValoraTheme.text
            selectionColor: ValoraTheme.accent
            selectedTextColor: ValoraTheme.onAccent
            verticalAlignment: TextInput.AlignVCenter
            horizontalAlignment: TextInput.AlignRight
            selectByMouse: true
            Accessible.name: qsTr("Position %1").arg(position.axis)
            validator: RegularExpressionValidator { regularExpression: /-?\d{1,6}/ }
            text: String(position.value)
            onTextEdited: {
                if (acceptableInput) position.edited(Number(text))
            }
            onActiveFocusChanged: {
                if (!activeFocus) text = Qt.binding(() => String(position.value))
            }
            Keys.onUpPressed: position.edited(Math.min(999999, position.value + 1))
            Keys.onDownPressed: position.edited(Math.max(-999999, position.value - 1))
        }
    }
}
