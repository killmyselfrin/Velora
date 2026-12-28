pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: root

    property string initialControl: ""
    property string pendingTarget: ""
    property int currentIndex: root.tabFor(initialControl)
    property var offsets: ({})
    property string outputName: ""
    property string wallpaperPreviewUrl: ""
    readonly property var sources: ["ValoraThemeCatalog.qml", "ValoraInterfaceSettings.qml",
        "ValoraMaterialsEditor.qml", "ValoraAppTransparency.qml"]

    function tabFor(key: string): int {
        if (key === "appTransparency" || key === "toolkits") return 3
        if (key === "materials" || key.startsWith("glass")) return 2
        if (["interfaceFont", "cursor", "fish", "geometry"].includes(key)) return 1
        return 0
    }

    function choose(index: int, target: string): void {
        if (page.item?.hasOwnProperty("contentY"))
            offsets[root.currentIndex] = page.item.contentY
        root.pendingTarget = target
        root.currentIndex = index
        Qt.callLater(root.focusTarget)
    }

    function focusTarget(): void {
        if (!page.item || root.pendingTarget === "") return
        const target = root.pendingTarget
        root.pendingTarget = ""
        if (target === "appTransparency")
            page.item.focusSearch()
        else if (typeof page.item.goTo === "function")
            page.item.goTo(target)
    }

    function goTo(key: string): void {
        root.choose(root.tabFor(key), key)
    }

    ValoraSettingsTabs {
        id: tabs
        anchors.horizontalCenter: parent.horizontalCenter
        y: 8
        width: Math.min(parent.width - 24, 548)
        labels: [qsTr("Themes"), qsTr("Interface"), qsTr("Materials"), qsTr("Applications")]
        currentIndex: root.currentIndex
        onChosen: index => root.choose(index, "")
    }

    // Only the active editor exists. Live wallpaper samples, font browsing and
    // app discovery are released as soon as the user leaves their tab.
    Loader {
        id: page
        anchors.fill: parent
        anchors.topMargin: 52
        source: Qt.resolvedUrl(root.sources[root.currentIndex])
        onLoaded: {
            if (item.hasOwnProperty("outputName"))
                item.outputName = Qt.binding(() => root.outputName)
            if (item.hasOwnProperty("wallpaperPreviewUrl"))
                item.wallpaperPreviewUrl = Qt.binding(() => root.wallpaperPreviewUrl)
            if (item.hasOwnProperty("contentY"))
                item.contentY = root.offsets[root.currentIndex] ?? 0
            Qt.callLater(root.focusTarget)
        }
    }
}
