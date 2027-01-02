# Valora data flows

This review covers first-party shell code and helpers. It does not certify
the compositor, installed packages, external programs or user commands.

| Feature | Data and destination |
| --- | --- |
| Weather | When configured, Open-Meteo receives the city for geocoding and coordinates for forecasts. |
| Lyrics | Local LRC and TXT files work offline. Enabling online lookups under Sound and media sends track metadata, including artist and title, to LRCLIB. The default is off. |
| Profile backups | Local, unencrypted archives can contain notification history, autostart commands, user paths, host name, the avatar and active wallpapers. The file is created with mode 0600. Keep it private and restore only a trusted archive. The recovery copy stays under `$XDG_STATE_HOME/valora/restore-points`. |
| Media art | A remote MPRIS artwork URL may contact the host supplied by the player. That host sees the request and IP address. The fullscreen player only starts color extraction while visible. This helper receives the URL through a pipe. Up to 32 source URLs and their colors are kept in process memory until eviction or exit. |
| Displays | Confirmed modes and connector, make and model are saved in the local Valora profile. Monitor serial numbers are omitted. |
| Winter theme | Optional. The local calendar and a year marker in `seasonal-v1.state` prevent repeat greetings. Pointer sweeps stay in memory on the current bar. The greeting uses the configured wallpaper or its video poster. No screenshot is taken. |
| App transparency | The picker reads app names and window classes locally. Only an explicit edit writes a marked background setting to the user’s Kitty, foot, Ghostty, Alacritty, Rio or simple WezTerm config. Removing the rule or uninstalling restores the previous setting unless the block was edited or the file selection became ambiguous. Zen Browser and Konsole guides do not read or modify application profiles. Valora stores the app ID, percentage and background flag in its profile. Importing a profile does not modify terminal files. No window opacity rules or compositor reloads are used. |
| Authentication | Valora passes each answer to the local Polkit agent. It clears the input on submission, cancellation and lock. |
| Opening settings | The default transition requests one still frame of the selected display from the compositor. Open windows can appear in the frame. Valora releases it during the transition and never saves it to disk, copies it to the clipboard or sends it over the network. Locking, an active Polkit prompt, detected screen recording, game mode and reduced motion skip this request. Choose **Keyboard & Motion → Motion → Opening settings → Wallpaper only** or **No backdrop** to disable the capture independently. |
| Screen translation | Tesseract performs OCR locally. The translation provider used by translate-shell receives the recognized text. Avoid selecting secrets. |
| Region search | Valora copies the selected image to the clipboard and opens Google Lens. Uploading or pasting the image is a separate browser action. Clipboard managers can retain it. |
| Installation and updates | GitHub serves the source and version information. Package managers contact their configured repositories. |
| Screenshots | The selector draws a local overlay over live windows. After confirmation, `grim` captures the selected area or output. Valora supplies a PNG to `wl-copy`. Clipboard managers may retain it. With PNG saving disabled, the private temporary file is unlinked after copying. Optional copies stay in the XDG Pictures folder under `Screenshots`. |
| Screen recording | After confirmation, `wf-recorder` writes a private MP4 in the XDG Videos directory or `VALORA_RECORDING_DIR`. The toolbar defaults to silent recording. System audio, the sound shortcut and the gameplay action use the default output monitor, which may include calls and notification sounds. An unavailable monitor fails without falling back to the microphone. Locking Valora or opening its authentication prompt cancels selection and requests a stop. A running external recorder is never stopped by Valora. |

Ordinary notifications, including message bodies, can persist in
`$XDG_CONFIG_HOME/valora/notifications.json` (normally under `~/.config`).
Valora keeps the latest 100 ordinary notifications received since RC1.
Messages from older profiles stay available until dismissed. Temporary
popups and capture feedback never enter the saved history or the lock
dashboard. Clear notifications before sharing a profile. Backups may
still contain earlier messages.
The lock dashboard can show the profile, weather location, notifying app names
and track metadata. It omits notification bodies.

Wi-Fi credentials go to nmcli over standard input when a password is entered.
NetworkManager may save credentials according to its connection settings.
Do not share config, clipboard databases, screenshots or logs without checking
for personal information. See [security reporting](../.github/SECURITY.md).

Use the private lock layout to hide identifying details on the lock dashboard.
Clipboard search excludes some common token formats, private key headers and
short numeric codes. This is a display filter. It cannot recognize every secret
or prevent an external clipboard manager from recording it. If installed,
CAVA reads the local PulseAudio output monitor for fullscreen lyrics. It
runs only during playback while visual motion is enabled and Valora is unlocked.
