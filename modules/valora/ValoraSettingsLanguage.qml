pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.modules.valora.config

Item {
    id: root
    readonly property string current: ValoraLocale.language
    readonly property bool compactLayout: width < 524

    Flickable {
        anchors.fill: parent
        contentWidth: width
        contentHeight: body.implicitHeight + 24
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        ColumnLayout {
            id: body
            anchors.horizontalCenter: parent.horizontalCenter
            width: ValoraTheme.settingsWidth(root.width)
            y: 10
            spacing: 10

            ValoraSettingsSummary {
                Layout.fillWidth: true
                icon: ValoraLocale.saveFailed || ValoraLocale.catalogFailed ? "warning" : "translate"
                highlighted: ValoraLocale.saveFailed || ValoraLocale.catalogFailed
                title: qsTr("Interface language")
                detail: ValoraLocale.saveFailed
                    ? qsTr("Language changed for this session only. Check write access to the Valora configuration folder.")
                    : ValoraLocale.catalogFailed ? qsTr("Russian translations could not be loaded. Check the installed files.")
                    : qsTr("Changes apply to Valora immediately. Your keyboard layout and system language stay the same.")
            }

            GridLayout {
                Layout.fillWidth: true
                columns: root.compactLayout ? 1 : 2
                columnSpacing: 10
                rowSpacing: 10

                Repeater {
                    model: ValoraLocale.supportedLanguages
                    delegate: ValoraSurface {
                        id: languageCard
                        required property var modelData
                        readonly property bool selected: root.current === modelData.code
                        readonly property var locale: Qt.locale(modelData.code)
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        implicitHeight: sample.implicitHeight + 28
                        objectName: "language-" + modelData.code
                        surfaceRadius: ValoraTheme.radiusLarge
                        active: selected
                        interactive: true
                        pressed: pointer.pressed
                        hovered: pointer.containsMouse
                        hoverScale: 1
                        pressedScale: 1
                        showSheen: false
                        showStateRail: false
                        idleColor: ValoraTheme.surfaceDeep
                        activeColor: ValoraTheme.accentSoft
                        border.width: activeFocus ? 2 : 1
                        border.color: activeFocus || selected ? ValoraTheme.accent : ValoraTheme.borderFaint
                        activeFocusOnTab: true
                        Accessible.role: Accessible.RadioButton
                        Accessible.name: modelData.nativeName
                        Accessible.checked: selected
                        Accessible.onPressAction: choose()

                        function choose(): void {
                            forceActiveFocus()
                            ValoraLocale.setLanguage(languageCard.modelData.code)
                        }

                        ColumnLayout {
                            id: sample
                            width: parent.width - 30
                            anchors.centerIn: parent
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    Layout.fillWidth: true
                                    text: languageCard.modelData.nativeName
                                    font.family: ValoraTheme.interfaceFont
                                    font.pixelSize: ValoraTheme.typeBody + 2
                                    font.weight: Font.DemiBold
                                    color: ValoraTheme.text
                                    elide: Text.ElideRight
                                }
                                ValoraIcon {
                                    text: languageCard.selected ? "radio_button_checked" : "radio_button_unchecked"
                                    color: languageCard.selected ? ValoraTheme.accent : ValoraTheme.textMuted
                                    iconSize: 20
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: languageSample.implicitHeight + 20
                                radius: ValoraTheme.radius
                                color: ValoraTheme.surfaceRaised
                                ColumnLayout {
                                    id: languageSample
                                    width: Math.max(0, parent.width - 18)
                                    anchors.centerIn: parent
                                    spacing: 5
                                    Text {
                                        Layout.fillWidth: true
                                        // The sample is deliberately localized per card,
                                        // independently of the active interface language.
                                        text: languageCard.modelData.code.startsWith("ru") ? "Добро пожаловать!" : "Welcome!"
                                        color: ValoraTheme.text
                                        font.family: ValoraTheme.interfaceFont
                                        font.pixelSize: ValoraTheme.typeTitle
                                        font.weight: Font.DemiBold
                                        wrapMode: Text.Wrap
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: new Date().toLocaleDateString(languageCard.locale, "dddd, d MMMM")
                                            + "  ·  " + Number(1234.5).toLocaleString(languageCard.locale, "f", 1)
                                        color: ValoraTheme.textMuted
                                        font.family: ValoraTheme.interfaceFont
                                        font.pixelSize: ValoraTheme.typeClock
                                        wrapMode: Text.Wrap
                                    }
                                }
                            }
                            Text {
                                Layout.fillWidth: true
                                text: languageCard.modelData.code + "   ·   "
                                    + (languageCard.selected ? qsTr("Selected") : modelData.nativeName)
                                font.family: ValoraTheme.interfaceFont
                                font.pixelSize: ValoraTheme.typeClock
                                color: ValoraTheme.textMuted
                                wrapMode: Text.Wrap
                            }
                        }

                        MouseArea {
                            id: pointer
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: languageCard.choose()
                        }
                        Keys.onPressed: event => {
                            if ([Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space].includes(event.key)) {
                                event.accepted = true
                                if (!event.isAutoRepeat) languageCard.choose()
                            }
                        }
                    }
                }
            }
        }
    }
}
