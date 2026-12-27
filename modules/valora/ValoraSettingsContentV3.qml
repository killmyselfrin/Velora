pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.modules.valora.services

Item {
    id: root

    property int gap: ValoraTheme.spacing
    property real split: 0
    property string outputName: ""
    property string wallpaperPreviewUrl: ""
    property bool opening: false
    property bool deferLoading: false
    property alias flyingHome: navigation.flyingHome
    readonly property alias homeMark: navigation.homeMark
    property real arrival: 1
    readonly property int railWidth: navigation.implicitWidth
    readonly property bool pageReady: pageLoader.status === Loader.Ready || pageLoader.status === Loader.Error
    property int currentPage: 0
    property int transitionDirection: 1
    property string pendingControl: ""
    property bool initialPageLoaded: false
    readonly property bool compactNav: width < 900
    readonly property var pages: ValoraSettingsPageRegistry.pages
    readonly property var currentPageInfo: root.pages[root.currentPage] ?? null
    readonly property bool pageOwnsHeader: Boolean(root.currentPageInfo?.hideHeader)
    readonly property Item focusedControl: root.Window.window?.activeFocusItem ?? null
    onFocusedControlChanged: Qt.callLater(root.revealFocus)

    // Keep Tab and Shift+Tab visible in long forms. Only move the page's
    // scroller, leaving the sidebar, search popup and nested lists alone.
    function revealFocus(): void {
        const control = root.focusedControl
        if (!control || !control.visible || pageExit.running)
            return
        let current = control.parent
        let viewport = null
        while (current && current !== pageFrame) {
            if (current instanceof Flickable)
                viewport = current
            current = current.parent
        }
        if (!current || !viewport || viewport instanceof ListView || viewport instanceof GridView)
            return
        const top = control.mapToItem(viewport.contentItem, 0, 0).y
        const bottom = top + control.height
        const offset = viewport.contentY
        const edge = ValoraTheme.spacing
        if (top >= offset && bottom <= offset + viewport.height)
            return
        const next = top < offset ? top - edge : bottom + edge - viewport.height
        viewport.contentY = Math.max(viewport.originY, Math.min(next,
            viewport.originY + viewport.contentHeight - viewport.height))
    }

    function showPage(pageKey: string, controlKey: string): void {
        const index = ValoraSettingsPageRegistry.resolvePageIndex(pageKey)
        if (index < 0 || index >= root.pages.length)
            return
        root.pendingControl = String(controlKey ?? "")
        if (root.currentPage === index) {
            Qt.callLater(root.configureLoadedPage)
            return
        }
        root.transitionDirection = index > root.currentPage ? 1 : -1
        root.currentPage = index
    }

    function restoreRememberedRoute(): bool {
        const pageKey = String(ValoraSettingsRouter.requestedPageKey ?? "")
        if (pageKey === "")
            return false

        const index = ValoraSettingsPageRegistry.resolvePageIndex(pageKey)
        if (index < 0 || index >= root.pages.length)
            return false

        const revision = ValoraSettingsRouter.routeRevision
        root.pendingControl = String(ValoraSettingsRouter.requestedControlKey ?? "")
        root.currentPage = index
        root.setPageSource(root.currentPageInfo?.source ?? "")
        ValoraSettingsRouter.acknowledgeRoute(revision)
        return true
    }

    function configureLoadedPage(): void {
        const page = root.currentPageInfo
        if (!page || pageExit.running || !root.isLoaded(page.source))
            return
        if (pageLoader.item.hasOwnProperty("outputName"))
            pageLoader.item.outputName = Qt.binding(() => root.outputName)
        if (pageLoader.item.hasOwnProperty("wallpaperPreviewUrl"))
            pageLoader.item.wallpaperPreviewUrl = Qt.binding(() => root.wallpaperPreviewUrl)
        if (pageLoader.item.hasOwnProperty("sectionKey"))
            pageLoader.item.openSection(page.key, root.pendingControl)
        else if (root.pendingControl !== "" && typeof pageLoader.item.goTo === "function")
            pageLoader.item.goTo(root.pendingControl)
        root.pendingControl = ""
    }

    function resolvedSource(source: string): string {
        const value = String(source ?? "")
        return value.length > 0 ? String(Qt.resolvedUrl(value)) : ""
    }

    function setPageSource(nextSource: string): void {
        if (root.currentPageInfo?.key === "interface" && root.pendingControl === "appTransparency")
            pageLoader.setSource(nextSource, { showWindows: true })
        else
            pageLoader.source = nextSource
    }

    function isLoaded(source: string): bool {
        // Quickshell may resolve the same URL with a qs: or file: prefix.
        // Registry pages are siblings with unique filenames.
        return source !== "" && pageLoader.item !== null
            && String(pageLoader.source).split("/").pop() === root.resolvedSource(source).split("/").pop()
    }

    function preparePageEnter(): void {
        pageFrame.opacity = 0
        pageTranslate.x = ValoraMotion.transformMotionEnabled ? root.transitionDirection * 14 : 0
        pageEnter.restart()
    }

    function loadCurrentPage(animated: bool): void {
        pageExit.stop()
        pageEnter.stop()

        const nextSource = String(root.currentPageInfo?.source ?? "")
        const sameSource = root.isLoaded(nextSource)

        if (!animated || !ValoraMotion.enabled || String(pageLoader.source) === "") {
            pageFrame.opacity = 1
            pageTranslate.x = 0
            if (sameSource && pageLoader.item)
                Qt.callLater(root.configureLoadedPage)
            else
                root.setPageSource(nextSource)
            return
        }

        pageExit.restart()
    }

    // The index changes before the descriptor binding is refreshed. With
    // motion off there is no exit animation to defer reading its source.
    onCurrentPageInfoChanged: {
        if (root.currentPageInfo?.key === "about" && ValoraSystemInfo.cpu === "")
            ValoraSystemInfo.refresh()
        // On startup restoreRememberedRoute assigns the source itself.
        if (root.initialPageLoaded)
            root.loadCurrentPage(true)
    }

    Component.onCompleted: {
        if (!root.restoreRememberedRoute())
            pageLoader.source = root.currentPageInfo?.source ?? ""
        root.initialPageLoaded = true
    }

    Connections {
        target: ValoraSettingsRouter

        function onPageRequested(pageKey: string, controlKey: string): void {
            const revision = ValoraSettingsRouter.routeRevision
            root.showPage(pageKey, controlKey)
            ValoraSettingsRouter.acknowledgeRoute(revision)
        }
    }

    RowLayout {
        anchors.fill: parent
        spacing: root.gap

        ValoraSettingsNavigation {
            id: navigation
            Layout.fillHeight: true
            Layout.preferredWidth: root.railWidth
            opacity: Math.min(1, root.arrival * 1.7)
            transform: Translate { x: -root.split }
            pages: root.pages
            currentPage: root.currentPage
            compact: root.compactNav
            onPageRequested: index => {
                if (index >= 0 && index < root.pages.length)
                    ValoraSettingsRouter.request(root.pages[index].key, "")
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            opacity: Math.max(0, Math.min(1, (root.arrival - 0.18) * 1.6))
            transform: Translate { x: root.split; y: (1 - root.arrival) * 12 }

            ColumnLayout {
                anchors.fill: parent
                spacing: 0

                ValoraSettingsPageHeader {
                    Layout.fillWidth: true
                    Layout.preferredHeight: visible ? implicitHeight : 0
                    visible: !root.pageOwnsHeader
                    pageInfo: root.currentPageInfo
                    compact: root.compactNav
                    direction: root.transitionDirection
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true

                    Item {
                        id: pageFrame
                        anchors.fill: parent
                        opacity: 1
                        enabled: !pageExit.running

                        transform: Translate {
                            id: pageTranslate
                        }

                        Text {
                            visible: pageLoader.status === Loader.Error
                            anchors.centerIn: parent
                            text: qsTr("This settings page could not be loaded.")
                            color: ValoraTheme.error
                            font.family: ValoraTheme.interfaceFont
                            font.pixelSize: 13
                        }

                        Loader {
                            id: pageLoader
                            asynchronous: root.deferLoading
                            anchors.fill: parent
                            anchors.leftMargin: 0
                            anchors.rightMargin: 0
                            anchors.bottomMargin: 0

                            onStatusChanged: {
                                if (status === Loader.Error) pageFrame.opacity = 1
                            }
                            onLoaded: {
                                Qt.callLater(root.configureLoadedPage)
                                if (root.opening || !root.initialPageLoaded || !ValoraMotion.enabled) {
                                    pageFrame.opacity = 1
                                    pageTranslate.x = 0
                                    return
                                }
                                root.preparePageEnter()
                            }
                        }
                    }

                    ParallelAnimation {
                        id: pageExit

                        NumberAnimation {
                            target: pageFrame
                            property: "opacity"
                            to: 0
                            duration: ValoraMotion.micro
                            easing.type: ValoraMotion.easeExit
                        }

                        NumberAnimation {
                            target: pageTranslate
                            property: "x"
                            to: ValoraMotion.transformMotionEnabled ? -root.transitionDirection * 8 : 0
                            duration: ValoraMotion.micro
                            easing.type: ValoraMotion.easeExit
                        }

                        onFinished: {
                            const nextSource = String(root.currentPageInfo?.source ?? "")
                            if (nextSource === "") {
                                pageLoader.source = ""
                                pageTranslate.x = 0
                                pageFrame.opacity = 1
                                return
                            }

                            if (root.isLoaded(nextSource) && pageLoader.item) {
                                root.configureLoadedPage()
                                root.preparePageEnter()
                            } else {
                                root.setPageSource(nextSource)
                            }
                        }
                    }

                    ParallelAnimation {
                        id: pageEnter

                        NumberAnimation {
                            target: pageFrame
                            property: "opacity"
                            from: 0
                            to: 1
                            duration: ValoraMotion.standard
                            easing.type: ValoraMotion.easeStandard
                        }

                        NumberAnimation {
                            target: pageTranslate
                            property: "x"
                            from: ValoraMotion.transformMotionEnabled ? root.transitionDirection * 14 : 0
                            to: 0
                            duration: ValoraMotion.relaxed
                            easing.type: ValoraMotion.easeEmphasized
                        }
                    }
                }
            }
        }
    }

}
