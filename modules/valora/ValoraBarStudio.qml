pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.modules.valora.config

Item {
    id: root
    property string highlightedControl: ""
    property string wallpaperPreviewUrl: ""
    property int subpage: -1
    property string moduleOutput: ""
    readonly property var moduleEditor: modules.item
    readonly property bool modulesOnly: subpage === 2

    property string moduleOrientation: ValoraConfig.barVertical ? "vertical" : "horizontal"
    readonly property string orientation: modulesOnly ? moduleOrientation
        : ValoraConfig.barVertical ? "vertical" : "horizontal"

    function controlTarget(group: string, key: string): var {
        if (group === "modules") return orientationTabs
        if (group === "winter") return winter.item?.controlTarget(key)
        if (group === "presets") return styles.item?.controlTarget(key)
        return appearance.item?.controlTarget(group, key)
    }

    implicitHeight: studioColumn.implicitHeight

    ColumnLayout {
        id: studioColumn
        width: parent.width
        spacing: 10

        ValoraSettingsTabs {
            id: orientationTabs
            enabled: !root.moduleEditor?.draft
            visible: root.modulesOnly
            Layout.fillWidth: true
            Layout.maximumWidth: 420
            Layout.alignment: Qt.AlignHCenter
            labels: [qsTr("Horizontal"), qsTr("Vertical")]
            Accessible.name: qsTr("Editing layout")
            currentIndex: root.orientation === "vertical" ? 1 : 0
            onChosen: index => root.moduleOrientation = index ? "vertical" : "horizontal"
        }

        Loader {
            id: styles
            active: root.subpage === 0
            visible: active
            Layout.fillWidth: true
            sourceComponent: ValoraBarStyles { wallpaperPreviewUrl: root.wallpaperPreviewUrl }
        }

        Loader {
            id: winter
            active: root.subpage === 4
            visible: active
            Layout.fillWidth: true
            sourceComponent: ValoraWinterSettings { target: root.highlightedControl }
        }

        Loader {
            id: appearance
            active: root.subpage === 1
            visible: active
            Layout.fillWidth: true
            sourceComponent: ValoraBarAppearanceSettings { target: root.highlightedControl }
        }

        Loader {
            id: modules
            active: root.modulesOnly
            visible: active
            Layout.fillWidth: true
            sourceComponent: ValoraBarLayoutEditor {
                orientation: root.orientation
                outputName: root.moduleOutput
            }
        }
    }
}
