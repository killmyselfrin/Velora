# Éther design validation

This checklist distinguishes the implemented design changes from the remaining
work and hardware-dependent acceptance checks. A successful CI run is not
evidence of compositor visuals or frame pacing.

## Implemented in this iteration

| Area | Actual implementation | How to exercise it |
| --- | --- | --- |
| Desktop editor | Shared, aspect-preserving desktop transform; unscaled scrollable catalog; live, read-only native widget faces; catalog drag activates and places in one undo step; compact bottom tray on narrow outputs. | Right-click the desktop → Widgets; add, drag, resize, grid, undo/redo, Done. |
| Lock editor | The shared native lock stage supports normalized, separately persisted clock/date and side-card positions per display. Style and dimming may inherit global settings or be overridden per display; privacy remains global. The protected authentication area remains fixed and unsuitable geometry falls back to default. | Settings → Lock screen; select a display, drag the clock or side cards or use arrow keys, enable an individual style if desired; Cancel, Apply and Reset positions. Preview never starts authentication. |
| Attached surfaces | Context Island and Launcher share the same integer edge throughout opening and dismissal. The attached card stays within its own layer. Shared corner/edge values drive the glass shader. | Repeatedly open and close search on a centered top island, including reversing halfway through. |
| Motion | Partial panel transitions use remaining travel; reduced motion still changes layout without transform animation. Existing selection springs remain. | Test fast reopen and close, motion amplitude zero, and Gaming Mode. |
| Materials | Individual corner geometry, seam-aware refraction, distinct stationary Sand/Satin grain, bounded texture sample and rounded matte fallback. | Settings → Appearance → Materials; compare presets on light/dark wallpapers. |
| Nocturne identity | Layered rose crowns, irregular leaves and buds, adaptive placement, focus-highlighted branches and finite Vela context-return motion. | Open radio picker, select a device with pointer and keyboard; close and test Reduced Motion. |
| Settings | Shared headers/sidebar and focus scrolling cover all 24 registered pages. Purpose-built improvements now include weather, search, screen time, integrations, capture, backup, language and keyboard/motion. | Try Russian and English at narrow and wide sizes, change the selected keyboard category and test the finite motion preview. |
| Dynamic Island 2.0 | One resident horizontal context component morphs between actual media controls, focus timer, unread-notification count and the owning attached search. Recording/privacy pre-empt ordinary content. | Play media, use previous/play/next, start and pause the focus timer, receive a non-secret test notification, open and reverse search. |
| Wallpaper Studio 3.0 | Staged local palette audition and an interactive schematic of the configured shell with poster, bar, dock, search and Control Center; no extra video decoder. Same-tone Material You roles interpolate briefly; reduced-motion/low-battery/Game Mode snap. | Select a local image/video and a display; inspect the different shell preview surfaces, switch palettes quickly and cancel without saving. |
| Control Center 2.0 | The bar invocation records output and anchor. Compact Controls, Media and Activity tabs reuse native services; the full dashboard remains accessible. Shared edge placement, sand material and keyboard navigation. | Open from each edge and monitor; switch tab with mouse/keyboard, expand, disconnect the target monitor and check lock dismissal. |
| Welcome / SDDM | Consistent responsive branded entry, wallpaper-backed native intro, finite motion and a matching post-authentication card; no authentication logic changes. | Replay intro from Settings, then separately test real SDDM login/success and a narrow or portrait monitor. |
| Performance | A shared flight frame clock replaces separate wing/flight drivers; hidden/fullscreen desktop effects stop, and low-motion lyric motion is disabled. Procfs diagnostics include interval CPU p95, memory/thread/FD changes and optional GPU coverage. | Cover the desktop with fullscreen content and Valora surfaces, toggle reduced motion, run `valora doctor performance --seconds 60 --interval 5`. |
| App backgrounds | Rio and simple WezTerm configurations add reversible native background adapters. Zen and Konsole provide explicit app-native manual guides, not whole-window opacity. | Settings → Appearance → App transparency; find a supported application, inspect its capability, adjust or remove the rule. See [supported formats](APP-BACKGROUNDS.md). |

## Physical acceptance (not covered by the fixture results)

- Compare the previous and candidate commit on the same live Hyprland session.
  Capture the actual desktop editor, lock preview, Control Center, launcher,
  wallpaper studio and settings at native resolution. Use synthetic data;
  redact private names, notifications and network details before publishing.
- Verify catalog drag from its handle, real hit regions, lock/PAM, output
  disconnect, wallpaper alignment and launcher seam at 100%, 125%, 150% and
  200%, including 60/120/144 Hz and vertical/bottom bars. Confirm that no
  input region remains after closing a panel.
- Compare CPU, GPU and frame pacing with the same renderer, wallpaper,
  monitor layout and workload; check at least one hour including idle.
  See [release checks](RELEASE-VALIDATION.md).
- Test all lock preview choices, including private mode and portrait outputs;
  confirm Cancel never changes the installed style and Apply matches the real
  lock. The preview does not exercise authentication.
- Verify the fallback on a software or unavailable shader backend. It is
  intentionally matte; the accelerated wallpaper refraction is not a capture
  of other applications.

## Still outside this iteration

- A single continuous compositor-owned surface for every overlay (current attached layers retain independent input and geometry contracts), additional per-page bespoke settings work beyond the listed areas, and further seasonal interactions.
- Lock placement moves three presentation groups, not the credential input or arbitrary individual service controls. The wallpaper studio preview is a schematic of configured shell surfaces, not a second live Quickshell session.
- Real hardware captures, quantitative performance comparison and release
  certification. Keep the candidate status until these are verified.

## Next Éther increment — studio integration

The seven development directions extend the existing RC.1 runtime rather
than replacing it or declaring Stable. Each has a separate owner and a
focused acceptance test:

| Direction | Implemented | Boundary |
| --- | --- | --- |
| [Surface Engine](ETHER-SURFACE-ENGINE.md) | Localized contour, attachment width and optical coating; compact Control Center contact geometry | Independent compositor layers; wallpaper refraction is not a capture of other applications |
| [Motion Studio](MOTION-STUDIO.md) | Real shared spring/inertia controls and preview; safe managed Hyprland easing choices | Not a measurement of physical FPS, input latency or window animation quality |
| [Audio](AUDIO-ENGINE.md) | Opt-in stereo filter graph, EQ, balance, one saved custom profile, computed response plot and optional compressor | No automatic default routing, no mic fallback, no production hardware/DSP latency claim |
| [Scene Studio](SCENE-STUDIO.md) | Time and app rules, manual override, local still wallpaper and temporary palette/theme/widgets/quiet feedback | No automatic physical volume, DSP activation or night-light ownership change |
| [Theme Studio](THEMES.md) | Staged fixed design editor with portable appearance and color data, explicit apply/import/export | Not an arbitrary GTK/Qt app recoloring or untrusted code loader |
| [Core](../core/README.md) | Optional native lease-backed CPU/RAM dashboard sampler; one local fallback | Manual opt-in; additional system providers and service packaging remain experimental |
| [Compositor diagnostics](COMPOSITOR-ADAPTERS.md) | Read-only normalized Hyprland/Sway/Niri IPC adapters | Only Hyprland is a supported product target; portable focus/action/lock adapters follow stable hardware acceptance |

The studio polish reuses the established native Settings picker, grouped surfaces,
button states and typography. Motion and theme previews are explicitly miniature
schematics of Valora chrome, not compositor captures. EQ technical guidance and
scene timeline strips are computed from the existing draft/rule data.

Use native Settings controls and the documented tests to verify each feature.
The real Hyprland, GPU pacing, PAM, audio routing, suspend/resume and physical
hotplug gates above still apply. Do not equate the preview or fixtures with
hardware validation.
