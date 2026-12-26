pragma ComponentBehavior: Bound
import QtQuick

Item {
    id: root
    property bool showWindows: false

    function goTo(key: string): void {
        root.showWindows = key === "appTransparency"
        if (root.showWindows) Qt.callLater(() => windows.item?.focusSearch())
        else if (key === "fish" || key === "cursor") Qt.callLater(() => catalog.showIntegration(key))
    }

    ValoraSettingsTabs {
        id: tabs
        anchors.horizontalCenter: parent.horizontalCenter
        y: 8
        width: Math.min(parent.width - 24, 540)
        labels: [qsTr("Shell style"), qsTr("App transparency")]
        currentIndex: root.showWindows ? 1 : 0
        onChosen: index => root.showWindows = index === 1
    }

    ValoraThemeCatalog {
        id: catalog
        anchors.fill: parent
        anchors.topMargin: 52
        visible: !root.showWindows
        appearanceOnly: true
    }

    Loader {
        id: windows
        anchors.fill: parent
        anchors.topMargin: 52
        active: root.showWindows
        sourceComponent: ValoraAppTransparency {}
    }
}
