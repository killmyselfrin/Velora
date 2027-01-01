pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.modules.valora.config

ColumnLayout {
    id: root
    property string wallpaperPreviewUrl: ""
    spacing: 10

    readonly property var presets: [
        {
            id: "nocturne", label: "Nocturne", detail: qsTr("Split wings with a central clock"),
            surface: "float", group: "pills", height: 44, radius: 16,
            opacity: 0.96, margin: 14, spacing: 5, padding: 9, background: true, shadow: true
        },
        {
            id: "silk", label: qsTr("Silk"), detail: qsTr("A slim continuous panel"),
            surface: "panel", group: "transparent", height: 38, radius: 0,
            opacity: 0.92, margin: 0, spacing: 6, padding: 8, background: true, shadow: false
        },
        {
            id: "eclipse", label: qsTr("Eclipse"), detail: qsTr("A low profile bottom panel with central workspaces"),
            surface: "panel", group: "transparent", height: 38, radius: 0,
            opacity: 0.96, margin: 0, spacing: 7, padding: 8, background: true, shadow: false
        },
        {
            id: "prism", label: qsTr("Prism"), detail: qsTr("Separate tiles with the player in the middle"),
            surface: "islands", group: "separated", height: 48, radius: 12,
            opacity: 0.96, margin: 12, spacing: 7, padding: 6, background: true, shadow: true
        },
        {
            id: "mosaic", label: qsTr("Mosaic"), detail: qsTr("Compact modules with a two-line clock"),
            surface: "hug", group: "segmented", height: 44, radius: 7,
            opacity: 1, margin: 0, spacing: 5, padding: 6, background: true, shadow: false
        },
        {
            id: "ether", label: "Éther", detail: qsTr("Floating glass with a centered clock"),
            surface: "float", group: "pills", height: 46, radius: 23,
            opacity: 0.92, margin: 16, spacing: 8, padding: 12, background: true, shadow: true
        },
        {
            id: "nova", label: "Nova", detail: qsTr("Expand the island on track changes"),
            surface: "float", group: "pills", height: 48, radius: 20,
            opacity: 0.97, margin: 12, spacing: 6, padding: 9, background: true, shadow: true
        },
        {
            id: "minimal", label: qsTr("Minimal"), detail: qsTr("Workspaces, clock and essential controls"),
            surface: "panel", group: "transparent", height: 36, radius: 0,
            opacity: 1, margin: 0, spacing: 4, padding: 5, background: true, shadow: false
        },
        {
            id: "classic", label: qsTr("Classic"), detail: qsTr("Calm edge-hugging groups with consistent spacing"),
            surface: "hug", group: "pills", height: 42, radius: 12,
            opacity: 0.96, margin: 0, spacing: 6, padding: 8, background: true, shadow: false
        },
        {
            id: "floating", label: qsTr("Float"), detail: qsTr("Three quiet glass islands with comfortable gaps"),
            surface: "float", group: "pills", height: 44, radius: 18,
            opacity: 0.92, margin: 18, spacing: 6, padding: 9, background: true, shadow: true
        },
        {
            id: "cinematic", label: qsTr("Cinematic"), detail: qsTr("Soft accent highlights and balanced floating pods"),
            surface: "float", group: "pills", height: 44, radius: 22,
            opacity: 0.91, margin: 20, spacing: 7, padding: 10, background: true, shadow: true
        },
        {
            id: "halo", label: qsTr("Halo"), detail: qsTr("One centered, muted adaptive-glass capsule"),
            surface: "float", group: "transparent", height: 44, radius: 22,
            opacity: 0.90, margin: 24, spacing: 6, padding: 10, background: true, shadow: true
        },
        {
            id: "islands", label: qsTr("Islands"), detail: qsTr("Distinct module cards and open breathing room"),
            surface: "islands", group: "separated", height: 44, radius: 16,
            opacity: 0.92, margin: 16, spacing: 8, padding: 7, background: true, shadow: true
        },
        {
            id: "compact", label: qsTr("Compact"), detail: qsTr("A compact bar with simplified clock and context"),
            surface: "float", group: "segmented", height: 38, radius: 11,
            opacity: 0.94, margin: 10, spacing: 3, padding: 5, background: true, shadow: false
        },
        {
            id: "orbit", label: qsTr("Orbit"), detail: qsTr("A compact centered capsule for a focused desktop"),
            surface: "float", group: "transparent", height: 44, radius: 22,
            opacity: 0.94, margin: 18, spacing: 5, padding: 8, background: true, shadow: false
        },
        {
            id: "ribbon", label: qsTr("Ribbon"), detail: qsTr("A slim continuous panel with crisp edges"),
            surface: "panel", group: "transparent", height: 36, radius: 0,
            opacity: 0.98, margin: 0, spacing: 5, padding: 8, background: true, shadow: false
        },
        {
            id: "ink", label: qsTr("Ink"), detail: qsTr("Only the essential modules over your wallpaper"),
            surface: "float", group: "transparent", height: 40, radius: 12,
            opacity: 1, margin: 18, spacing: 6, padding: 8, background: false, shadow: false
        },
        {
            id: "panel", label: qsTr("Panel"), detail: qsTr("Simple continuous edge-to-edge system panel"),
            surface: "panel", group: "transparent", height: 42, radius: 0,
            opacity: 0.96, margin: 0, spacing: 6, padding: 8, background: true, shadow: false
        }
    ]

    // The miniatures and Apply use the same three zones. A style-only
    // preset keeps the user's modules, including intentionally empty zones.
    readonly property var centeredLayout: ({
        left: ["launcher", "workspaces"],
        center: ["clock", "context"],
        right: ["tray", "system", "control"]
    })
    readonly property var composedLayouts: ({
        nocturne: { left: ["launcher", "workspaces", "context"], center: ["clock"], right: ["tray", "network", "bluetooth", "audio", "control"] },
        silk: { left: ["launcher", "workspaces"], center: ["clock"], right: ["tray", "network", "bluetooth", "audio", "control"] },
        eclipse: { left: ["launcher", "context"], center: ["workspaces"], right: ["tray", "system", "clock", "control"] },
        prism: { left: ["settings", "launcher", "workspaces"], center: ["context"], right: ["network", "audio", "clock", "control", "session"] },
        ether: { left: ["launcher", "workspaces"], center: ["clock"], right: ["network", "bluetooth", "audio", "control"] },
        nova: { left: ["launcher", "workspaces"], center: ["context"], right: ["audio", "clock", "control"] },
        minimal: { left: ["workspaces"], center: ["clock"], right: ["audio", "control"] },
        mosaic: ValoraConfig.defaultBarModuleLayout(),
        halo: root.centeredLayout,
        orbit: root.centeredLayout
    })

    function applyPreset(preset): void {
        const layout = root.composedLayouts[preset.id]
        const changes = {
            barStylePreset: preset.id, barSurfaceStyle: preset.surface, barGroupStyle: preset.group,
            barHeight: preset.height, barRadius: preset.radius, barOpacity: preset.opacity,
            barEdgeMargin: preset.margin, barModuleSpacing: preset.spacing, barHorizontalPadding: preset.padding,
            barShowBackground: preset.background, barShadow: preset.shadow
        }
        if (!ValoraConfig.barKeepLayout && ValoraConfig.barStylePreset === "eclipse")
            changes.barBottom = false
        if (layout && !ValoraConfig.barKeepLayout) {
            changes.barVertical = false
            if (layout !== root.centeredLayout)
                changes.barBottom = preset.id === "eclipse"
            changes.barModuleLayout = {
                left: layout.left.slice(), center: layout.center.slice(), right: layout.right.slice()
            }
        }
        if (!ValoraConfig.barKeepLayout && ["nocturne", "silk", "eclipse", "prism", "mosaic"].includes(preset.id)) {
            changes.barClockShowSeconds = preset.id === "mosaic"
            changes.barClockDateFormat = "compact"
        }
        ValoraConfig.editGroup(changes)
    }

    readonly property var collections: [
        { title: qsTr("Signature"), ids: ["nocturne", "mosaic", "prism", "halo", "silk", "eclipse"] },
        { title: qsTr("Floating"), ids: ["nova", "ether", "orbit", "cinematic", "islands", "floating"] },
        { title: qsTr("Essential"), ids: ["classic", "compact", "minimal", "ribbon", "ink", "panel"] }
    ]
    property int page: 0
    readonly property var collection: collections[page]
    readonly property bool compact: width < 745
    readonly property bool keepLayout: ValoraConfig.barKeepLayout
    Component.onCompleted: page = Math.max(0, collections.findIndex(c => c.ids.includes(ValoraConfig.barStylePreset)))

    function controlTarget(key: string): Item {
        if (key === "barKeepLayout") return keep
        if (key !== "barStylePreset") return null
        const current = root.collection.ids.indexOf(ValoraConfig.barStylePreset)
        return cards.itemAt(Math.max(0, current))
    }

    function step(delta: int): void {
        page = (page + delta + collections.length) % collections.length
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 7

        ValoraIconButton {
            icon: "chevron_left"
            Accessible.name: qsTr("Previous collection")
            onClicked: root.step(-1)
        }
        Text {
            text: root.collection.title
            color: ValoraTheme.text
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: 14
            font.weight: Font.DemiBold
        }
        Text {
            text: (root.page + 1) + " / " + root.collections.length
            color: ValoraTheme.textMuted
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: 12
        }
        ValoraIconButton {
            icon: "chevron_right"
            Accessible.name: qsTr("Next collection")
            onClicked: root.step(1)
        }
        Item { Layout.fillWidth: true }
        Text {
            Layout.minimumWidth: 0
            text: qsTr("Keep my layout")
            color: ValoraTheme.text
            font.family: ValoraTheme.interfaceFont
            font.pixelSize: 12
            elide: Text.ElideRight
        }
        ValoraSwitch {
            id: keep
            checked: root.keepLayout
            Accessible.name: qsTr("Keep my layout")
            Accessible.description: qsTr("Keep module order, clock settings and panel position.")
            onToggled: value => ValoraConfig.editGroup({ barKeepLayout: value })
        }
    }

    GridLayout {
        id: grid
        Layout.fillWidth: true
        columns: root.width < 414 ? 1 : root.compact ? 2 : 3
        columnSpacing: 10
        rowSpacing: 10
        Repeater {
            id: cards
            model: root.collection.ids
            delegate: ValoraBarStyleCard {
                required property string modelData
                required property int index
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.minimumWidth: 0
                Layout.preferredHeight: root.compact ? 123 : 138
                wallpaper: root.wallpaperPreviewUrl
                preset: root.presets.find(p => p.id === modelData)
                layout: root.keepLayout || !root.composedLayouts[modelData]
                    ? ValoraConfig.barModuleLayout : root.composedLayouts[modelData]
                selected: modelData === ValoraConfig.barStylePreset
                atBottom: root.keepLayout ? ValoraConfig.barBottom : modelData === "eclipse"
                onChosen: root.applyPreset(preset)
            }
        }
    }

    Text {
        Layout.fillWidth: true
        text: root.keepLayout ? qsTr("Keep module order, clock settings and panel position.")
            : qsTr("Styles with a layout can move the bar and rearrange modules.")
        font.family: ValoraTheme.interfaceFont
        font.pixelSize: 12
        color: ValoraTheme.textMuted
        wrapMode: Text.Wrap
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown) {
            root.step(event.key === Qt.Key_PageUp ? -1 : 1)
            event.accepted = true
        }
    }
}
