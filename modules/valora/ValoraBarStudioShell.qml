pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

Item {
    id: root
    property bool modulesOnly: false

    implicitHeight: shellColumn.implicitHeight

    function controlTarget(group: string): var {
        return editor.controlTarget(group)
    }

    ColumnLayout {
        id: shellColumn
        width: parent.width
        spacing: 12

        ValoraBarPreview {
            Layout.fillWidth: true
            orientation: editor.orientation
        }

        ValoraBarStudio {
            id: editor
            modulesOnly: root.modulesOnly
            Layout.fillWidth: true
            Layout.preferredHeight: implicitHeight
        }
    }
}
