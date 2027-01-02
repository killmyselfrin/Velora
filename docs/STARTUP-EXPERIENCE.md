# Valora startup

ValoraStartupState waits for configuration, language and startup preferences.
The first eligible unlocked session displays a native Valora welcome over a
bounded still of the focused output's current wallpaper. Its centered identity
card, Vela butterfly, typography and upper accent follow the same design as the
SDDM successful-login handoff. The short entrance is finite; click Continue,
click outside the card or press any key to dismiss and uncover the live desktop.
There is no setup wizard, and returning sessions do not replay the welcome.
Language selection is available on request in Settings.

The state file is `$XDG_STATE_HOME/quickshell/valora/startup-v1.state` (with the usual XDG
fallback). Existing intro preferences survive upgrades. Automatic first-run
presentation is skipped with reduced transform motion, conservation or Game
Mode. Settings → About can replay the static welcome even with animation off.
Locking interrupts it and releases keyboard focus; an interrupted first intro
may resume after unlocking if the current motion policy permits it. The scene
is unloaded while hidden and video wallpaper uses only an already available
still (or the theme background); it never starts a second decoder. A displayed intro
is acknowledged only on explicit dismissal, never on a hidden/locked output.

The complementary SDDM transition is entirely visual and does not delay or
replace the normal SDDM session launch. SDDM and Quickshell are independent
processes; a gap between them depends on real display-manager/compositor timing.

Run `bash tests/welcome-boundary-audit.sh` and `python3 tests/test-intro.py`
(PySide6 test dependency). The latter exercises the native scene, keyboard and
pointer input, wallpaper still loading, cancellation, reduced-motion policy and
startup marker behavior in Qt's isolated software renderer. In a real Wayland
session also check fresh and returning profiles, actual handoff from SDDM,
immediate dismissal, language selection, a single intro on the focused output,
lock precedence and output removal. The fixture does not test the compositor,
greeter authentication or PAM.
