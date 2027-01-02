pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.modules.valora.config

Item {
    id: root

    required property string widgetId
    property bool compact: false
    property real cardOpacity: 1
    property bool shown: true
    // Catalog faces are read-only and never repair or persist preferences.
    property bool preview: false
    Accessible.ignored: root.preview
    // Keep the face loaded to receive changes from its own service. Only
    // free placement reserves a permanent target for an empty face.
    property bool reserveSpace: false
    readonly property bool present: (widgetEnabled || preview) && shown
        && (reserveSpace || contentLoader.item?.emptyFace !== true)

    signal widgetMenuRequested(string widgetId, real screenX, real screenY)

    readonly property var definition: ValoraDesktopWidgetRegistry.definition(root.widgetId)
    readonly property string configKey: String(root.definition?.key ?? "")
    readonly property bool widgetEnabled: root.configKey.length > 0 && Boolean(ValoraConfig[root.configKey])
    readonly property string faceStyle: ValoraConfig.desktopWidgetStyle(root.widgetId)

    Layout.fillWidth: true
    Layout.preferredHeight: root.present ? contentLoader.height : 0
    implicitHeight: Layout.preferredHeight
    visible: root.present

    Loader {
        id: contentLoader

        width: parent.width
        height: item?.implicitHeight ?? 0
        active: (root.widgetEnabled || root.preview) && root.shown && root.definition !== null
        source: ValoraDesktopWidgetRegistry.sourceFor(root.widgetId, root.faceStyle)
        onStatusChanged: {
            if (!root.preview && status === Loader.Error && root.faceStyle !== "classic") {
                console.warn("[Valora] Widget face failed to load; restoring Classic:", root.widgetId)
                ValoraConfig.setDesktopWidgetStyle(root.widgetId, "classic")
            }
        }
    }

    // Only right-clicks are intercepted. Media and other widget controls
    // continue receiving their normal left-button/touch interactions.
    MouseArea {
        anchors.fill: parent
        z: 50
        acceptedButtons: Qt.RightButton
        enabled: !root.preview && root.widgetEnabled && root.shown && !ValoraState.desktopWidgetEditMode
        onClicked: mouse => {
            const p = mapToItem(null, mouse.x, mouse.y)
            root.widgetMenuRequested(root.widgetId, p.x, p.y)
        }
    }

    Binding {
        target: contentLoader.item
        property: "compact"
        value: root.compact
        when: contentLoader.item !== null
    }
    Binding {
        target: contentLoader.item
        property: "materialOpacity"
        value: root.cardOpacity
        when: contentLoader.item !== null && contentLoader.item.hasOwnProperty("materialOpacity")
    }
    Binding {
        target: contentLoader.item
        property: "faceStyle"
        value: root.faceStyle
        when: contentLoader.item !== null && root.faceStyle !== "classic"
            && contentLoader.item.hasOwnProperty("faceStyle")
    }
}
