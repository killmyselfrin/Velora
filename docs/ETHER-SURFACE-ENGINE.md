# Éther Surface Engine

The horizontal context pod and Launcher, and the bar-anchored Control Center,
now share a localized material connection. The behavior remains an independent
Wayland layer for each panel, not one compositor window.

- The bar publishes its actual context pod width per output. Search uses the
  same integer logical attachment line, panel width budget and shoulder
  calculation. Overwide pods or insufficient shoulder room fall back to a
  normal standalone Search panel. Other outputs, privacy priority, vertical
  bars, hidden/destroyed layers and incompatible presets do not supply a
  phantom connection.
- A connected rim opens only the joined straight span; other sides and outer
  rounded corners stay outlined. The bar's curved shoulders share the same
  base pigment and rim. A hidden bar snaps to the logical docking edge when
  Search attaches. Closing, reversing and reduced motion still use the
  existing panel animation/state and never extend the input region.
- The bar-anchored Control Center uses the same localized rim and directional
  locator on all four bar edges. Its two-pixel physical gap remains intentional
  and distinct from the continuously painted Search join.
- Attached Search can use the existing bounded wallpaper/poster texture with the
  selected optical material. The top coating blends into the actual base
  pigment at an attached edge, so a connected bar does not need its own blur
  texture or another decoder. The shader's refraction and grain use logical
  output coordinates and avoid a displacement discontinuity at joined edges.
  Standalone Search retains its existing theme material: other layer windows
  may reserve space, and layer-shell does not expose the real global position.
  This is wallpaper refraction, not a capture of the windows behind the panel.
- Off, conserving, Game Mode and the software renderer avoid the optional
  optical loader and retain the rounded theme surface. A failed shader,
  unavailable poster or unfinished image simply leaves the underlying shell
  pigment. There is no frame timer or new end-user dependency.

From a top centered floating Context Island, open Search with the normal
shortcut/button and close/reopen before the reveal settles. Check the visible
shoulders and shared seam, especially with a narrow output and custom module
layout. Open Control Center from the bar on each configured edge; contact is
shown at the actual invoking module. Compare Clear, Prism, Satin and Sand in
Settings > Appearance > Materials; Off and reduced motion retain usable
geometry.

The offscreen Qt system-panel test uses the real shared components and checks
both the logical constraints and actual rendered pixels: the joined center
has no painted line, while the other shoulders and side rims remain visible.
The actual launcher coordinator also receives native key input and exercises
both output widths, a removed/oversized island, vertical fallback and interrupted
reveal. The shader baker validates the deployed QSB reflection and backend targets.
The Control Center fixture exercises the real coordinator, bar-origin target,
navigation, pointer path and lock/output disconnect. Real layer-shell
placement and fractional scale on physical Hyprland, GPU pacing and shader
appearance still require live verification; these tests do not certify Stable.
