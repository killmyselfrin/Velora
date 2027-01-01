# Éther design validation

This checklist distinguishes the implemented design changes from the remaining
work and hardware-dependent acceptance checks. A successful CI run is not
evidence of compositor visuals or frame pacing.

## Implemented in this iteration

| Area | Actual implementation | How to exercise it |
| --- | --- | --- |
| Desktop editor | Shared, aspect-preserving desktop transform; unscaled scrollable catalog; live, read-only native widget faces; catalog drag activates and places in one undo step; compact bottom tray on narrow outputs. | Right-click the desktop → Widgets; add, drag, resize, grid, undo/redo, Done. |
| Lock editor | Real shared lock stage with selected monitor wallpaper/aspect ratio and isolated layout, privacy and dimming draft. Apply is one grouped edit; Cancel writes nothing. Style is shared between displays. | Settings → Lock screen; select a display, change the layout and dimming, then Cancel or Apply. No authentication is started by preview. |
| Attached surfaces | Context Island and Launcher share the same integer edge throughout opening and dismissal. The attached card stays within its own layer. Shared corner/edge values drive the glass shader. | Repeatedly open and close search on a centered top island, including reversing halfway through. |
| Motion | Partial panel transitions use remaining travel; reduced motion still changes layout without transform animation. Existing selection springs remain. | Test fast reopen and close, motion amplitude zero, and Gaming Mode. |
| Materials | Individual corner geometry, seam-aware refraction, distinct stationary Sand/Satin grain, bounded texture sample and rounded matte fallback. | Settings → Appearance → Materials; compare presets on light/dark wallpapers. |
| Nocturne identity | Layered rose crowns, irregular leaves and buds, adaptive placement, focus-highlighted branches and finite Vela context-return motion. | Open radio picker, select a device with pointer and keyboard; close and test Reduced Motion. |
| Settings | Shared headers and sidebar for all 24 registered pages, scrollable complete labels, consistent control sizing and focus scrolling. | Try Russian and English, narrow windows and deep links from search. |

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

- Free-form lock-card positioning and separately persisted lock layouts per
  monitor (the editor currently previews per monitor and applies globally).
- A single compositor-aware surface for every overlay, full bespoke redesign
  of every specialized page (including SDDM and Welcome), and additional
  seasonal interactions beyond existing functionality.
- Real hardware captures, quantitative performance comparison and release
  certification. Keep the candidate status until these are verified.
