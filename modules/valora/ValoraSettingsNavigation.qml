pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import qs.modules.valora.config
import qs.modules.valora.services

Item {
    id: root

    property var pages: []
    property int currentPage: 0
    property bool compact: false
    property bool flyingHome: false
    readonly property alias homeMark: mark
    readonly property int homeIndex: ValoraSettingsPageRegistry.resolvePageIndex("home")
    readonly property int profileIndex: ValoraSettingsPageRegistry.resolvePageIndex("profile")

    signal pageRequested(int index)

    implicitWidth: compact ? 58 : 244
    readonly property int rowHeight: compact ? 42 : 40

    property var collapsed: ({})

    function setCollapsed(group: string, value: bool): void {
        const next = Object.assign({}, root.collapsed)
        next[group] = value
        root.collapsed = next
    }

    function expandPage(index: int): void {
        const group = root.pages[index]?.group
        if (group && root.collapsed[group])
            root.setCollapsed(group, false)
    }

    function revealPage(index: int): void {
        const item = navRepeater.itemAt(index)
        if (!item || !item.visible)
            return
        const top = item.y
        const bottom = item.y + item.height
        const nextY = top < navigation.contentY ? top
            : bottom > navigation.contentY + navigation.height ? bottom - navigation.height
            : navigation.contentY
        navigation.contentY = Math.max(0, Math.min(Math.max(0, navigation.contentHeight - navigation.height), nextY))
    }

    function focusPage(index: int): void {
        if (index === root.homeIndex || index === root.profileIndex) {
            const item = index === root.homeIndex ? homeButton : profileButton
            item.forceActiveFocus(Qt.TabFocusReason)
            return
        }
        root.expandPage(index)
        navRepeater.itemAt(index)?.focusControl()
    }

    function focusNext(index: int, step: int): void {
        for (let i = index + step; i >= 0 && i < root.pages.length; i += step) {
            const row = navRepeater.itemAt(i)
            if (row && !row.folded) {
                root.focusPage(i)
                return
            }
        }
        root.focusPage(step < 0 ? root.homeIndex : root.profileIndex)
    }

    onCurrentPageChanged: {
        root.expandPage(root.currentPage)
        Qt.callLater(() => root.revealPage(root.currentPage))
    }
    onCompactChanged: Qt.callLater(() => root.revealPage(root.currentPage))

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: ValoraTheme.spacingSmall
        spacing: ValoraTheme.spacingSmall

        ValoraSurface {
            id: homeButton
            Layout.fillWidth: true
            Layout.preferredHeight: 44
            surfaceRadius: ValoraTheme.radius
            active: root.currentPage === root.homeIndex
            activeColor: ValoraTheme.accentSoft
            showSheen: false
            showStateRail: false
            transparentIdle: true
            interactive: true
            hovered: homeMouse.containsMouse || activeFocus
            pressed: homeMouse.pressed
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: root.pages[root.homeIndex]?.name ?? ""
            Accessible.selected: active
            Accessible.onPressAction: root.pageRequested(root.homeIndex)
            Keys.onReturnPressed: root.pageRequested(root.homeIndex)
            Keys.onEnterPressed: root.pageRequested(root.homeIndex)
            Keys.onSpacePressed: root.pageRequested(root.homeIndex)
            Keys.onDownPressed: root.focusNext(root.homeIndex, 1)
            ToolTip.visible: root.compact && (homeMouse.containsMouse || activeFocus)
            ToolTip.text: Accessible.name
            border.width: activeFocus ? 2 : 0
            border.color: ValoraTheme.accent

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: root.compact ? 0 : ValoraTheme.spacing
                spacing: ValoraTheme.spacing
                Image {
                    id: mark
                    opacity: root.flyingHome ? 0 : 1
                    Layout.preferredWidth: 26
                    Layout.preferredHeight: 26
                    Layout.alignment: Qt.AlignCenter
                    source: Qt.resolvedUrl("../../assets/icons/valora.svg")
                    fillMode: Image.PreserveAspectFit
                }
                Text {
                    visible: !root.compact
                    Layout.fillWidth: true
                    font.family: ValoraTheme.interfaceFont
                    text: homeButton.Accessible.name
                    color: homeButton.active ? ValoraTheme.accent : ValoraTheme.text
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                }
            }

            MouseArea {
                id: homeMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPressed: homeButton.forceActiveFocus(Qt.MouseFocusReason)
                onClicked: root.pageRequested(root.homeIndex)
            }
        }

        Flickable {
            id: navigation
            objectName: "settingsNavViewport"
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: navContent.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            onHeightChanged: Qt.callLater(() => root.revealPage(root.currentPage))
            flickDeceleration: 2600

            ScrollBar.vertical: ScrollBar {
                policy: ScrollBar.AsNeeded
                width: 3
                contentItem: Rectangle {
                    implicitWidth: 3
                    radius: 2
                    color: ValoraTheme.accent
                    opacity: 0.42
                }
            }

            Item {
                id: navContent
                width: navigation.width
                height: navColumn.implicitHeight

                readonly property var selectedDelegate: navRepeater.count ? navRepeater.itemAt(root.currentPage) : null
                readonly property real selectedY: selectedDelegate
                    ? selectedDelegate.y + selectedDelegate.height - root.rowHeight
                    : 0

                ValoraSurface {
                    id: selectionRail
                    z: 0
                    x: 0
                    y: navContent.selectedY
                    width: navContent.width
                    height: root.rowHeight
                    visible: navContent.selectedDelegate !== null && !navContent.selectedDelegate.folded
                    opacity: visible ? 1 : 0
                    surfaceRadius: ValoraTheme.radius
                    active: true
                    raised: false
                    showSheen: false
                    showInnerRim: false
                    activeColor: ValoraTheme.accentSoft
                    activeBorderColor: "transparent"
                    showStateRail: !root.compact
                    stateRailWidth: 3
                    stateRailLength: 16
                    stateRailInset: 2

                    Behavior on y {
                        enabled: ValoraMotion.transformMotionEnabled
                        NumberAnimation {
                            duration: ValoraMotion.selectionTravel
                            easing.type: ValoraMotion.easeEmphasized
                        }
                    }

                    Behavior on opacity {
                        NumberAnimation { duration: ValoraMotion.micro }
                    }
                }

                Column {
                    id: navColumn
                    z: 1
                    width: navContent.width
                    spacing: 1

                    Repeater {
                        id: navRepeater
                        model: root.pages

                        delegate: Item {
                            id: navDelegate
                            required property var modelData
                            required property int index
                            readonly property bool firstInGroup: ValoraSettingsPageRegistry.isFirstInGroup(index)
                            readonly property bool selected: root.currentPage === navDelegate.index

                            function focusControl(): void { navItem.forceActiveFocus(Qt.TabFocusReason) }

                            width: navColumn.width
                            readonly property bool pinned: index === root.homeIndex || index === root.profileIndex
                            readonly property bool folded: pinned || (!root.compact && Boolean(root.collapsed[modelData.group]))
                            readonly property bool heading: !pinned && !root.compact && firstInGroup
                            visible: heading || !folded
                            height: (heading ? 34 : 0) + (folded ? 0 : root.rowHeight)

                            Item {
                                id: section
                                visible: navDelegate.heading
                                width: parent.width
                                height: 34
                                activeFocusOnTab: visible
                                Accessible.role: Accessible.Button
                                onActiveFocusChanged: if (activeFocus) root.revealPage(navDelegate.index)
                                Accessible.name: navDelegate.modelData.group
                                Accessible.onPressAction: toggle()
                                ToolTip.visible: groupLabel.truncated && (groupMouse.containsMouse || activeFocus)
                                ToolTip.delay: 650
                                ToolTip.text: Accessible.name
                                function toggle(): void {
                                    root.setCollapsed(navDelegate.modelData.group, !navDelegate.folded)
                                }
                                Keys.onSpacePressed: toggle()
                                Keys.onReturnPressed: toggle()
                                Keys.onEnterPressed: toggle()
                                Keys.onRightPressed: root.setCollapsed(navDelegate.modelData.group, false)
                                Keys.onLeftPressed: root.setCollapsed(navDelegate.modelData.group, true)
                                Text {
                                    id: groupLabel
                                    font.family: ValoraTheme.interfaceFont
                                    anchors.left: parent.left
                                    anchors.leftMargin: ValoraTheme.spacing + 2
                                    anchors.right: groupArrow.left
                                    anchors.rightMargin: ValoraTheme.spacingSmall
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                    font.letterSpacing: 0.65
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: navDelegate.modelData.group
                                    color: section.activeFocus || groupMouse.containsMouse ? ValoraTheme.accent : ValoraTheme.textMuted
                                    font.pixelSize: ValoraTheme.typeLabel
                                    font.weight: Font.DemiBold
                                }
                                ValoraIcon {
                                    id: groupArrow
                                    anchors.right: parent.right
                                    anchors.rightMargin: ValoraTheme.spacing
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "expand_more"
                                    iconSize: 17
                                    color: ValoraTheme.textMuted
                                    rotation: navDelegate.folded ? -90 : 0
                                    Behavior on rotation {
                                        enabled: ValoraMotion.transformMotionEnabled
                                        NumberAnimation { duration: ValoraMotion.micro }
                                    }
                                }
                                MouseArea {
                                    id: groupMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: section.toggle()
                                }
                            }

                            ValoraSurface {
                                id: navItem
                                objectName: "settingsNavPage-" + navDelegate.index
                                visible: !navDelegate.folded
                                anchors {
                                    left: parent.left
                                    right: parent.right
                                    bottom: parent.bottom
                                }
                                height: root.rowHeight
                                surfaceRadius: ValoraTheme.radiusSmall
                                active: false
                                transparentIdle: true
                                showSheen: false
                                showInnerRim: false
                                interactive: true
                                hovered: !navDelegate.selected && (navMouse.containsMouse || activeFocus)
                                pressed: !navDelegate.selected && navMouse.pressed
                                hoverScale: 1
                                pressedScale: 1
                                activeFocusOnTab: visible
                                Accessible.selected: navDelegate.selected
                                Accessible.role: Accessible.Button
                                Accessible.name: navDelegate.modelData.name
                                Accessible.onPressAction: root.pageRequested(navDelegate.index)
                                onActiveFocusChanged: { if (activeFocus) root.revealPage(navDelegate.index) }
                                ToolTip.visible: visible && (root.compact || navLabel.truncated) && (navMouse.containsMouse || activeFocus)
                                ToolTip.text: navDelegate.modelData.name
                                ToolTip.delay: 500
                                hoverColor: ValoraTheme.surfaceSubtle
                                hoverBorderColor: "transparent"
                                border.width: activeFocus ? 1 : 0
                                border.color: activeFocus ? ValoraTheme.accent : "transparent"

                                RowLayout {
                                    id: navRow
                                    anchors.fill: parent
                                    anchors.leftMargin: root.compact ? 0 : ValoraTheme.spacing + 2
                                    anchors.rightMargin: root.compact ? 0 : ValoraTheme.spacing
                                    spacing: ValoraTheme.spacing

                                    transform: Translate {
                                        x: navItem.hovered && ValoraMotion.transformMotionEnabled ? 2 : 0
                                        Behavior on x {
                                            NumberAnimation {
                                                duration: ValoraMotion.micro
                                                easing.type: ValoraMotion.easeStandard
                                            }
                                        }
                                    }

                                    ValoraIcon {
                                        Layout.alignment: root.compact ? Qt.AlignCenter : Qt.AlignVCenter
                                        text: navDelegate.modelData.icon
                                        iconSize: root.compact ? 19 : 17
                                        fill: navDelegate.selected ? 1 : navItem.hovered ? 0.30 : 0
                                        symbolWeight: navDelegate.selected ? 550 : navItem.hovered ? 490 : 420
                                        color: navDelegate.selected ? ValoraTheme.accent : ValoraTheme.textMuted

                                        Behavior on color {
                                            ColorAnimation { duration: ValoraMotion.micro }
                                        }
                                        Behavior on fill {
                                            NumberAnimation { duration: ValoraMotion.micro }
                                        }
                                    }

                                    Text {
                                        font.family: ValoraTheme.interfaceFont
                                        Layout.fillWidth: true
                                        id: navLabel
                                        visible: !root.compact
                                        text: navDelegate.modelData.name
                                        color: navDelegate.selected || navItem.activeFocus ? ValoraTheme.text : ValoraTheme.textMuted
                                        font.pixelSize: ValoraTheme.typeBody
                                        font.weight: navDelegate.selected ? Font.DemiBold : Font.Normal
                                        elide: Text.ElideRight

                                        Behavior on color {
                                            ColorAnimation { duration: ValoraMotion.micro }
                                        }
                                    }
                                }

                                MouseArea {
                                    id: navMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onPressed: navItem.forceActiveFocus()
                                    onClicked: root.pageRequested(navDelegate.index)
                                }

                                Keys.onPressed: event => {
                                    if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
                                        root.focusNext(navDelegate.index, event.key === Qt.Key_Up ? -1 : 1)
                                        event.accepted = true
                                    } else if (event.key === Qt.Key_Home) {
                                        root.focusPage(0)
                                        event.accepted = true
                                    } else if (event.key === Qt.Key_End) {
                                        root.focusPage(root.pages.length - 1)
                                        event.accepted = true
                                    } else if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                        root.pageRequested(navDelegate.index)
                                        event.accepted = true
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: ValoraTheme.borderFaint
        }

        ValoraSurface {
            id: profileButton
            Layout.fillWidth: true
            Layout.preferredHeight: 44
            active: root.currentPage === root.profileIndex
            activeColor: ValoraTheme.accentSoft
            showStateRail: false
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: root.pages[root.profileIndex]?.name ?? ""
            Accessible.selected: active
            Accessible.onPressAction: root.pageRequested(root.profileIndex)
            Keys.onReturnPressed: root.pageRequested(root.profileIndex)
            Keys.onSpacePressed: root.pageRequested(root.profileIndex)
            Keys.onEnterPressed: root.pageRequested(root.profileIndex)
            Keys.onUpPressed: root.focusNext(root.pages.length, -1)
            ToolTip.visible: root.compact && (profileMouse.containsMouse || activeFocus)
            ToolTip.text: Accessible.name
            border.width: activeFocus ? 2 : 0
            border.color: ValoraTheme.accent
            surfaceRadius: ValoraTheme.radiusLarge
            transparentIdle: true
            showSheen: false
            interactive: true
            hovered: profileMouse.containsMouse || activeFocus
            pressed: profileMouse.pressed
            hoverScale: 1
            pressedScale: 1
            hoverColor: ValoraTheme.surfaceSubtle
            hoverBorderColor: "transparent"

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: root.compact ? ValoraTheme.spacingSmall : ValoraTheme.spacingSmall + 1
                anchors.rightMargin: ValoraTheme.spacingSmall + 1
                spacing: ValoraTheme.spacing

                transform: Translate {
                    x: profileMouse.containsMouse && ValoraMotion.transformMotionEnabled ? 2 : 0
                    Behavior on x {
                        NumberAnimation {
                            duration: ValoraMotion.micro
                            easing.type: ValoraMotion.easeStandard
                        }
                    }
                }

                ValoraProfileAvatar {
                    Layout.preferredWidth: 30
                    Layout.preferredHeight: 30
                    identity: profileName.text
                    source: ValoraConfig.profileAvatarPath !== ""
                        ? ValoraPaths.fileUrl(ValoraConfig.profileAvatarPath)
                        : identity ? "" : ValoraPaths.defaultAvatarUrl
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    visible: !root.compact
                    spacing: 0

                    Text {
                        font.family: ValoraTheme.interfaceFont
                        Layout.fillWidth: true
                        id: profileName
                        textFormat: Text.PlainText
                        text: ValoraConfig.profileDisplayName === ""
                            ? ValoraSystemInfo.username
                            : ValoraConfig.profileDisplayName
                        color: ValoraTheme.text
                        font.pixelSize: ValoraTheme.typeClock
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }

                    Text {
                        font.family: ValoraTheme.interfaceFont
                        Layout.fillWidth: true
                        text: ValoraSystemInfo.distroName || qsTr("Hyprland")
                        color: ValoraTheme.textFaint
                        font.pixelSize: ValoraTheme.typeCaption
                        elide: Text.ElideRight
                    }
                }

                ValoraIcon {
                    visible: !root.compact
                    text: "chevron_right"
                    iconSize: 13
                    color: profileMouse.containsMouse ? ValoraTheme.accent : ValoraTheme.textFaint

                    Behavior on color {
                        ColorAnimation { duration: ValoraMotion.micro }
                    }
                }
            }

            MouseArea {
                id: profileMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPressed: profileButton.forceActiveFocus(Qt.MouseFocusReason)
                onClicked: root.pageRequested(root.profileIndex)
            }
        }
    }
}
