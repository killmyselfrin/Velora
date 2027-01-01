pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects

Rectangle {
    id: root

    required property string identity
    property alias source: photo.source
    property alias sourceSize: photo.sourceSize
    property int inset: 0
    property Component fallback: null
    readonly property string initial: (Array.from(identity.trim())[0] ?? "").toUpperCase()
    implicitWidth: 36
    implicitHeight: implicitWidth
    radius: Math.min(width, height) / 2
    color: ValoraTheme.accentSoft
    Accessible.ignored: true

    Image {
        id: photo
        anchors.fill: parent
        anchors.margins: root.inset
        sourceSize: Qt.size(96, 96)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        autoTransform: true
        visible: status === Image.Ready
        layer.enabled: visible
        layer.effect: MultiEffect { maskEnabled: true; maskSource: mask }
    }

    Rectangle {
        id: mask
        anchors.fill: photo
        radius: Math.min(width, height) / 2
        visible: false
        layer.enabled: photo.visible
    }

    Loader {
        anchors.centerIn: parent
        active: root.visible && root.fallback !== null && photo.status !== Image.Ready
        sourceComponent: root.fallback
    }

    Text {
        anchors.centerIn: parent
        visible: !root.fallback && !photo.visible && root.initial.length > 0
        text: root.initial
        textFormat: Text.PlainText
        color: ValoraTheme.accent
        font.family: ValoraTheme.interfaceFont
        font.pixelSize: Math.round(root.height * 0.46)
        font.weight: Font.DemiBold
    }

    ValoraIcon {
        anchors.centerIn: parent
        visible: !root.fallback && !photo.visible && !root.initial
        text: "person"
        color: ValoraTheme.accent
        iconSize: Math.round(root.height * 0.6)
    }
}
