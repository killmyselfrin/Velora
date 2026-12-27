pragma ComponentBehavior: Bound
import QtQuick

Item {
    id: root
    property bool showWindows: false
    property string pendingTarget: ""

    function focusTarget(): void {
        if (root.pendingTarget === "appTransparency" && windows.item && root.showWindows) {
            windows.item.focusSearch()
        } else if (["fish", "cursor"].includes(root.pendingTarget) && catalog.item && !root.showWindows) {
            catalog.item.showIntegration(root.pendingTarget)
        } else {
            return
        }
        root.pendingTarget = ""
    }

    function goTo(key: string): void {
        root.pendingTarget = key
        root.showWindows = key === "appTransparency"
        Qt.callLater(root.focusTarget)
    }

    ValoraSettingsTabs {
        id: tabs
        anchors.horizontalCenter: parent.horizontalCenter
        y: 8
        width: Math.min(parent.width - 24, 540)
        labels: [qsTr("Shell style"), qsTr("App transparency")]
        currentIndex: root.showWindows ? 1 : 0
        onChosen: index => {
            root.pendingTarget = ""
            root.showWindows = index === 1
        }
    }

    // A background deep link should not build the entire theme library.
    // Once visited, retain the gallery's scroll position between tabs.
    Loader {
        id: catalog
        property bool visited: false
        anchors.fill: parent
        anchors.topMargin: 52
        active: !root.showWindows || visited
        visible: !root.showWindows
        sourceComponent: ValoraThemeCatalog { appearanceOnly: true }
        onLoaded: {
            visited = true
            Qt.callLater(root.focusTarget)
        }
    }

    Loader {
        id: windows
        anchors.fill: parent
        anchors.topMargin: 52
        active: root.showWindows
        sourceComponent: ValoraAppTransparency {}
        onLoaded: Qt.callLater(root.focusTarget)
    }
}
