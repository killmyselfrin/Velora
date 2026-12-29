pragma Singleton

import QtQuick

// Native file, folder and color dialogs sit below layer-shell overlays.
// Keep the invoking surface mounted and let the dialog receive all input.
QtObject {
    id: root

    property QtObject current: null
    property string owner: ""
    readonly property bool active: current?.visible === true

    function show(dialog, surface: string): void {
        if (root.active || !dialog)
            return
        root.owner = surface
        root.current = dialog
        dialog.open()
    }

    function close(surface: string): void {
        // A previous surface may still be playing its exit transition.
        if (root.owner !== surface)
            return
        const dialog = root.current
        root.owner = ""
        root.current = null
        if (dialog?.visible)
            dialog.close()
    }
}
