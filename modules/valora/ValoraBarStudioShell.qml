pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

Item {
    id: root
    property string wallpaperPreviewUrl: ""
    property string highlightedControl: ""
    property int subpage: -1

    implicitHeight: shellColumn.implicitHeight

    function controlTarget(group: string, key: string): var {
        return editor.controlTarget(group, key)
    }

    ColumnLayout {
        id: shellColumn
        width: parent.width
        spacing: 12

        Loader {
            Layout.fillWidth: true
            active: root.subpage === 1 || root.subpage === 2
            visible: active
            sourceComponent: ValoraBarPreview {
                orientation: editor.orientation
                wallpaper: root.wallpaperPreviewUrl
            }
        }

        ValoraBarStudio {
            id: editor
            subpage: root.subpage
            wallpaperPreviewUrl: root.wallpaperPreviewUrl
            highlightedControl: root.highlightedControl
            Layout.fillWidth: true
            Layout.preferredHeight: implicitHeight
        }
    }
}
