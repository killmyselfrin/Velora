import QtQuick

Item {
    function goTo(key: string): void {
        if (key === "wallpaperAdaptiveTheme")
            editor.focusSource()
    }

    ValoraMaterialYouEditor {
        id: editor
        anchors.fill: parent
    }
}
