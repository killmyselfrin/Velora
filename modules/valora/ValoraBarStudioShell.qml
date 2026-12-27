pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

Item {
    id: root
    property int subpage: -1

    implicitHeight: shellColumn.implicitHeight

    function controlTarget(group: string): var {
        return editor.controlTarget(group)
    }

    ColumnLayout {
        id: shellColumn
        width: parent.width
        spacing: 12

        Loader {
            Layout.fillWidth: true
            active: root.subpage === 1 || root.subpage === 2
            visible: active
            sourceComponent: ValoraBarPreview { orientation: editor.orientation }
        }

        ValoraBarStudio {
            id: editor
            subpage: root.subpage
            Layout.fillWidth: true
            Layout.preferredHeight: implicitHeight
        }
    }
}
