# Valora theme format

Valora themes are data-only JSON palettes with an optional portable appearance group. They do not load QML, shell code, commands, services, or runtime files from another desktop shell.

The Settings **Material You** page is the single interactive palette workspace. It uses Matugen for wallpaper-derived dark/light semantic roles and allows per-role manual overrides. Appearance → Themes is the preset gallery and Theme Studio for creating a fixed, portable design. It does not duplicate the adaptive role editor. User presets are stored in:

```text
~/.config/valora/themes.json
```

The file is watched by `ValoraThemeLibrary`, so valid catalog changes are picked up without maintaining a second theme database. Valora's built-in product presets are defined in the shell itself; this file is only for user themes.

## Single-theme file

A portable exported theme is one JSON object:

```json
{
  "id": "user-nocturne-blue",
  "name": "Nocturne Blue",
  "description": "My Valora palette",
  "tone": "Custom · Dark",
  "dark": true,
  "source": "user",
  "background": "#080a14",
  "backgroundElevated": "#0d1020",
  "surface": "#dc111524",
  "surfaceRaised": "#ef171c2e",
  "surfaceDeep": "#f3070912",
  "surfaceSubtle": "#921c2237",
  "surfaceHover": "#e9232a44",
  "surfacePressed": "#ef2c3553",
  "border": "#3a59627f",
  "borderStrong": "#6a7b86aa",
  "borderFaint": "#2059627f",
  "highlight": "#40ffffff",
  "text": "#f2f1fa",
  "textMuted": "#aaa9bd",
  "textFaint": "#73758c",
  "accent": "#aa91ff",
  "accentSecondary": "#8b7bd8",
  "accentBlue": "#899dff",
  "success": "#7fd7aa",
  "warning": "#d7b26e",
  "critical": "#e5889a",
  "info": "#8eb8ff"
}
```

`id` is normalized to a lowercase slug. `name` is required for a useful UI label. `description`, `tone`, `dark`, and `source` are metadata. Every color token must be a six- or eight-digit hexadecimal color. Eight-digit colors use the same alpha-first representation used by Valora, for example `#dc111524`.

The required native color tokens are:

```text
background
backgroundElevated
surface
surfaceRaised
surfaceDeep
surfaceSubtle
surfaceHover
surfacePressed
border
borderStrong
borderFaint
highlight
text
textMuted
textFaint
accent
accentSecondary
accentBlue
success
warning
critical
info
```

Legacy theme presets intentionally contain colors only. Their selection continues to preserve the existing appearance settings, including wallpaper-adaptive colors. A fixed design explicitly opts into a portable appearance group; motion, Dock sizing, notification density, display and application settings still remain independent in `~/.config/valora/native.json`.

## Fixed design (Theme Studio)

Open Settings → Appearance → Themes → Theme Studio → Create a fixed design. The editor starts from the selected base palette and the current portable appearance. It lets you edit each native color token, light/dark mode, a font family, finish, opacity, rounding, density, border and material strengths. The sample updates only inside the editor: it shows actual draft colors, type, geometry, one bounded sample of the wallpaper with the shared glass shader (or matte fallback), and a solid-token contrast estimate. The sample unloads below the viewport, never starts a second video player and is not a compositor screenshot. Discarding the draft or leaving the tab performs no writes. Name the design and choose Save and apply design. A failed save keeps the draft intact. Selecting a fixed design from the gallery requires separate confirmation. Saving or applying a fixed design turns off wallpaper-derived colors and clears prior manual color overrides so the selected palette is actually used. This is one Settings edit and supports the existing undo control; changing the palette source again is available in Material You. An active automatic scene can temporarily override the base preset without applying the design's appearance.

To export a fixed design use Export selected in the same manager. The ordinary Save current action continues to save a palette-only preset. Toolkit styling is deliberately separate: in Appearance → Applications, export colors to qt6ct or launch individual GTK 3 apps with the supported theme. Nothing in a design modifies arbitrary application files or installs fonts.

A fixed design adds an `appearance` property to the native object above. It must use a `user-` ID and contain all the fields below (unknown fields, nonfinite/out-of-range values and file/URL-valued font selections are rejected):

```json
{
  "glassOpacity": 1,
  "borderStrength": 1,
  "radiusScale": 1,
  "densityScale": 1,
  "glassBlur": 0.56,
  "glassTint": 0.44,
  "glassDepth": 0.64,
  "glassGloss": 0.7,
  "glassGrain": 0.28,
  "accentStrength": 1,
  "frostedWallpaper": true,
  "liquidGlass": true,
  "sheenEnabled": true,
  "glassFinish": "satin",
  "interfaceFont": "Sans Serif"
}
```

Numeric values use the same bounds as Valora's native style sanitizer. Valid finishes are `clear`, `satin`, `grain`, `prism`; the two material switches distinguish solid/frosted from liquid glass. Font families can be empty (system default) or a name without path separators. Imported files are catalog data only; they never apply on import. The existing schema v1 catalog accepts both palette-only and fixed designs, allowing earlier files to round-trip unchanged.

## Catalog file

Valora also accepts a catalog wrapper when importing:

```json
{
  "schemaVersion": 1,
  "presets": [
    { "id": "example-a", "name": "Example A", "...": "..." },
    { "id": "example-b", "name": "Example B", "...": "..." }
  ]
}
```

Each entry is validated with the same native token rules as a single-theme file. Imported presets are merged by `id`; importing the same `id` again updates that user preset atomically.

## CLI

The CLI uses `scripts/theme-catalog.py` for backward-compatible import/export and atomic catalog writes. Adaptive visual customization is managed through Material You Studio and the shared semantic role resolver; fixed designs use the appearance manager.

```bash
valora theme list
valora theme import ~/Downloads/nocturne-blue.json
valora theme export user-nocturne-blue ~/Downloads/nocturne-blue.json
valora theme remove user-nocturne-blue
```

The UI additionally uses internal `upsert-json` and `export-json` tool commands to pass an already materialized native palette to the same backend. Those commands do not bypass validation.

## Import boundary

The stable theme importer accepts Valora's native single-theme format or a Valora catalog. It does not contain converters or runtime integration for other desktop shells. This keeps the stable theme path deterministic, self-contained, and easy to validate.


## Material You Studio

The Settings > Material You page is the only editing surface for the shared **adaptive semantic palette**.
Wallpaper-derived Matugen/built-in roles remain the generated baseline; validated manual
role overrides are stored inside the existing Style Studio object in native.json and take
priority in ValoraTheme.materialColor(). The editor exposes primary, secondary, tertiary,
surface, status and outline roles, separate dark/light inspection, a live component preview,
per-role reset and reset-all. It does not run Matugen itself or duplicate the wallpaper
palette extraction pipeline. Generated palette production remains owned by Wallpaper Studio.
