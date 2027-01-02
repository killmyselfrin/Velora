# Compositor adapters — read-only foundation

Valora Éther remains a Hyprland shell. Non-Hyprland sessions **must not** be
installed into the production runtime or advertised as supported yet. This
increment introduces a separate diagnostic contract to help compare the real
compositor capabilities before migrating the 35 QML integration sites.

```sh
valora doctor compositor
valora doctor compositor --json
```

The diagnostic chooses a backend only when `WAYLAND_DISPLAY` and exactly one
native session marker (`HYPRLAND_INSTANCE_SIGNATURE`, `SWAYSOCK`, `NIRI_SOCKET`)
are set. Stale or conflicting session variables do not trigger probes against a
second compositor. It invokes only fixed, read-only IPC commands with a
three-second timeout each; it never sends an action, modifies files, creates a
socket subscription, or starts a service. Missing tools, failed IPC, ambiguous
session and malformed data are reported explicitly. No window titles,
application data, workspace names, EDID serials or raw stderr are returned.

The JSON result has schema version 1, `backend`, `shell_target`,
`ipc_available`, and a list of connected output names, logical geometry,
scale, focus and a numeric workspace identifier when available. Unknown values
are `null`. Sway's named workspaces have no numeric identifier in this
contract. Niri and Sway use separate output/workspace queries; hotplug can occur
between them. An IPC success does not establish support for layer focus,
blur, locking, output writes or shortcuts. Exit status 0 is a successful
read-only query, 1 is an IPC/format failure, 2 an unavailable or ambiguous
session. No fallback to a different compositor is attempted.

| Backend | Read adapters | Product support |
| --- | --- | --- |
| Hyprland | `hyprctl -j monitors` | Existing native runtime; physical RC gates remain open |
| Sway | `swaymsg -r -t get_outputs`, `get_workspaces` | Diagnostic only |
| Niri | `niri msg --json outputs`, `workspaces` | Diagnostic only |

Protocol references: [Hyprland](https://wiki.hypr.land/configuring/core/advanced-configuration/using-hyprctl/),
[Sway IPC](https://github.com/swaywm/sway/blob/master/sway/sway-ipc.7.scd),
[Niri IPC](https://niri-wm.github.io/niri/IPC.html) and its
[protocol types](https://niri-wm.github.io/niri/niri_ipc/).

The next migration must first pass the Hyprland Stable criteria. Then isolate
window/workspace identity, action dispatch, layer focus, monitor selection and
config generation behind separate runtime adapters; implement unsupported
capabilities explicitly, not with no-op substitutes. Test compositor-specific
shortcuts, fullscreen, focus dismissal, hotplug and secure lock separately.
No alternate compositor installer or supported-compositor claim is added by
this patch.

Verification: `python3 tests/test-compositor-probe.py` tests the real CLI entry
point using synthetic IPC output for all three protocols, mixed session
markers, response errors and privacy redaction. Real alternate compositor
sessions have not been verified.
