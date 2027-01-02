# Motion Studio

Open **Settings → Keyboard & Motion → Motion** (Russian: **Настройки → Клавиатура и анимации → Анимация**).
Valora's QML controls and compositor animations have separate owners, so
changing a shell spring does not reload Hyprland or rewrite its configuration.

- **Zen** uses the previous default duration and spring; **Snappy** has a
  firmer response and shorter durations. **Fluid** has softer stiffness,
  longer timings and more gradual settling. **Off** disables the
  shell/compositor animations while retaining the last spring tuning.
- **Valora shell motion** scales existing QML durations; zero turns them off.
  **Movement intensity** reduces translation and tactile transforms
  independently; zero allows opacity feedback without movement.
- **Spring response** (65–135%) scales the stiffness of the shared Qt spring.
  **Spring inertia** (0–100%) controls its damping. The neutral defaults
  (100% and 50%) preserve the old response and damping. These values drive
  actual switches, sliders and workspace markers through ValoraMotion.
- The interactive preview uses the same workspace selection marker and
  switch as the shell. Pick different numbered targets rapidly or toggle the
  switch; Replay shows the shared panel cadence and movement magnitude.
  There is no loop or additional service. Gaming Mode and low battery
  suppress transforms; disabling motion settles the sample. The preview
  does not invoke a real workspace or change a system switch.
- **Compositor easing** chooses balanced, snappy or soft entry/movement
  curves for Hyprland windows, layers and workspaces, independently of
  their duration and travel. Exits and fades keep their existing curves.
  The Lua and legacy generators share one bounded allowlist. The balanced
  default generates the unchanged previous curve. The section controls
  actual managed compositor settings, not a simulated Hyprland preview.
  Direct pointer dragging/resizing remains immediate rather than applying a
  potentially laggy spring to the pointer position.

The new fields are stored in the existing style and animations groups. Old
profiles without them use the neutral defaults; malformed values are bounded,
and unsupported curve names fall back to balanced. Editing one motion
control preserves the other style fields, and scene cadence temporarily
modifies duration without overwriting motion preferences.

## Verification

The extended offscreen Settings test uses the real motion singleton and
configuration sanitizers with fixture host services, exercises pointer and
keyboard interactions and checks neutral migration, changed coefficients,
presets, narrow layout, low-battery/Gaming and cancellation. The localized
Settings route test covers English and Russian. The compositor-generator tests
cover both renderers, malformed values, unchanged default curve and existing
entry/exit behavior. These tests are not physical Hyprland verification:
real window transitions, frame pacing and monitor refresh rates still require
a compositor session on hardware.

```bash
python tests/test-settings-previews.py
python tests/test-settings-routes.py
python tests/hyprland-motion-audit.py
python tests/localization-boundary-audit.py
```
