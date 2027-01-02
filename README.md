<div align="center">

<img src="assets/showcase/valora/readme-ether.svg" width="100%" alt="Valora Éther, desktop shell for Hyprland">

# Valora

[Éther tour · 12s](docs/media/Valora-Ether.mp4) &nbsp;·&nbsp; [After Rain film](docs/media/Valora-After-Rain.mp4)

A [Quickshell](https://quickshell.org/) desktop shell for **Hyprland**. Arrange your panel and widgets, then match the palette to your wallpaper.

`Éther 2.0.0-rc.1` &nbsp;·&nbsp; `Wayland` &nbsp;·&nbsp; `Qt 6 / QML` &nbsp;·&nbsp; [GPL-3.0](LICENSE)

[English](README.md) &nbsp;·&nbsp; [Русский](docs/README.ru.md) &nbsp;·&nbsp; [Install](#installation) &nbsp;·&nbsp; [Gallery](#gallery) &nbsp;·&nbsp; [Features](#features) &nbsp;·&nbsp; [Documentation](#documentation)

</div>

> [!IMPORTANT]
> **Éther 2.0.0-rc.1 is a release candidate.** The installer follows `main`. Hardware checks for Hyprland, GPU performance, PAM and long sessions are still pending.

## Installation

### Arch Linux and derivatives

With Git, curl and Python 3 installed, run this as your regular user. This downloads and runs the [bootstrap script](install/bootstrap.sh) from `main`.

```bash
curl -fsSL https://raw.githubusercontent.com/killmyselfrin/Velora/main/install/bootstrap.sh | bash
```

Use the arrow keys, Enter and Q to review packages, choose the SDDM theme and set whether to start Valora immediately. Run the command again to update while keeping your settings.

<details>
<summary>Installation options, package profiles, Arch builds, uninstall and NixOS</summary>

In an existing **Hyprland** session, run the installer from the extracted Valora directory.

```bash
bash install.sh
```

The installer checks dependencies, explains required changes and requests permission before system-level actions. Review the package plan before proceeding.

For an unattended installation:

```bash
bash install.sh --yes
```

The unattended mode accepts the installer's default choices. GPU drivers are not automatically replaced.

The full profile installs the [core](install/arch/required.txt) and [desktop features](install/arch/features.txt). Choose `bash install.sh --minimal` for the shell and capture shortcuts without SDDM. You can add [application styles](install/arch/appearance.txt), [optional renderers](install/arch/effects.txt) or [shader development tools](install/arch/development.txt) separately. See the [package guide](docs/DEPENDENCIES.md) for individual commands and fallbacks.

### Choose your package profile

| Profile | Purpose |
| :--- | :--- |
| **Core** | Quickshell, Qt 6, Matugen, system services and screen capture. |
| **Full** | Bluetooth, extra tools, fonts, OCR/translation and other desktop features. |
| **Appearance & effects** | `qt6ct`, `adw-gtk-theme`, optional Kvantum, Papirus, Qt Lottie, Canvas Painter and Quick Timeline. |
| **Development** | Qt Shader Tools and Quick Effect Maker; not required for normal use. |

Check missing capture tools without installing anything:

```bash
valora doctor capture
valora deps --capture --missing
```

[Complete package list and optional groups](docs/DEPENDENCIES.md)

<details><summary>Test the Arch package locally</summary>

The [PKGBUILD](install/aur/PKGBUILD) is a draft for local builds. Review it in a clean Arch environment, run `makepkg -si` from its directory, then run `valora-setup` as your regular user. The package installs the setup files. Each profile is managed separately by the installer.

</details>

### Uninstall

Preview the changes, then confirm removal.

```bash
valora deinstall --dry-run
valora deinstall
```

You can also use `valora uninstall` or run `bash install.sh --uninstall` from the checkout. Removal covers the user service, installed shell and Hyprland includes. Your profile, personal wallpapers, packages and system-wide SDDM theme remain in place. Sign out and back in afterwards.

### NixOS / Home Manager

The flake exports a package, a NixOS module and a Home Manager module. See the [Nix installation guide](docs/NIX.md) and the [module definitions](nix/).

</details>

## Gallery

<div align="center">

**Explore the desktop**

</div>

| Control Center | Wallpaper Studio |
| :---: | :---: |
| [![Control Center with the desktop widgets](assets/showcase/valora/cc.jpg)](assets/showcase/valora/cc.jpg) | [![Cinematic wallpaper selection](assets/showcase/valora/classic.jpg)](assets/showcase/valora/classic.jpg) |
| **Widget editor** | **Interface fonts** |
| [![Desktop widget editor](assets/showcase/valora/edit.jpg)](assets/showcase/valora/edit.jpg) | [![Font browser in Settings](assets/showcase/valora/fonts.jpg)](assets/showcase/valora/fonts.jpg) |

*Captured in Quickshell on a virtual Sway desktop. Control Center shows the build from PR #201. The other captures show earlier versions.*

<details>
<summary>Desktop films and artwork credits</summary>

[Éther desktop tour · 12 seconds](https://raw.githubusercontent.com/killmyselfrin/Velora/main/docs/media/Valora-Ether.mp4) uses a Sway test session with sample weather and lyrics. Its wallpaper is Ian Hex’s [Evening Glow](assets/wallpapers/catalog.json), LGPLv3.

After Rain features excerpts from **Staind — Raining Again**; the recording is excluded from the software license. [Previous visual preview (GIF)](assets/showcase/valora/preview.gif) · [Wallpaper credits](assets/wallpapers/catalog.json). [Separate November 2026 PNG captures and their environment](assets/screenshots/README.md).

</details>

## Features

| Area | Capabilities |
| --- | --- |
| **Bar & Dock** | Mosaic by default on new installations, horizontal and vertical layouts, configurable module order, workspace indicators, auto-hide, clock styles, Context Island and multiple visual presets. |
| **Wallpaper Studio** | Classic, Grid and Gallery pickers, favorites, saved folder collections, per-monitor overrides, video previews, slideshow scheduling and adaptive colors. |
| **Themes & appearance** | Shared Valora theme system, built-in presets, user theme import/export, configurable visual density and motion preferences. |
| **Dynamic color** | Built-in wallpaper palette extraction, Matugen provider, accent-only coloring and full Material You role mapping. |
| **Wallpaper transitions** | Random or fixed effects for still images, with duration and strength controls. Choose Fade, Wipe, Circle, Dissolve, Zoom, Silk wave, Lens or Glass blinds. |
| **Mosaic and search** | Open Wi-Fi or Bluetooth from the bar or the compact Control Center. The controls slide aside when space allows. Open the launcher to browse pinned apps first, then type to filter. |
| **Day panel** | Press Super+S or click the clock for a calendar, daylight arc and five-day forecast. Choose a city in Weather settings to enable the forecast. |
| **Widget Studio** | Right-click the desktop to edit widgets. Choose a category, add a widget, then drag or resize it. The Vela butterfly flies across the desktop when motion is enabled and returns to its placement during editing. The butterfly, seven-day calendar, city weather and 25-minute focus timer are opt-in. The timer resets when the shell restarts. |
| **Launcher & Overview** | Keyboard-oriented app/action search, workspace navigation and paged access to every window, with direct activation and drag between workspaces. [Guide](docs/OVERVIEW.md). |
| **Control Center** | **System** puts connectivity above the sliders and shows playback controls when a player is available. Open **Player** for seeking and quick actions or **Alerts** for notifications. Switch tabs with the arrow keys. Power actions stay at the bottom. |
| **Media** | MPRIS playback controls, album art, lyrics, media capsule and fullscreen overlay. |
| **Utilities** | Screenshots, screen recording, OCR/translation, clipboard history, on-screen keyboard, Task Manager and session controls. |
| **Scenes** | Balanced, Gaming, Focus and Work behavior profiles. |

Feature availability depends on installed optional packages and the current desktop session. See the relevant documentation before relying on hardware-specific behavior.

See [data flows and local history](docs/PRIVACY.md) before sharing diagnostics.

### Try Éther

- **Motion Studio** (Keyboard & Motion) adjusts shared spring response, inertia, and independent Hyprland easing. [Guide](docs/MOTION-STUDIO.md).
- **Scene Studio** combines app/time rules with temporary themes, local still wallpapers, widget visibility and quiet feedback. [Guide](docs/SCENE-STUDIO.md).
- **Theme Studio** (Appearance → Themes) edits and exports portable fixed appearance designs with a staged preview. [Format](docs/THEMES.md).
- **Valora Audio** is an opt-in preview of a native stereo EQ/balance engine, with a saved custom profile and optional SC4 compressor. [Audio guide](docs/AUDIO-ENGINE.md).
- Optional [Valora Core](core/README.md) shares dashboard CPU/RAM samples; `valora doctor compositor` probes read-only compositor capability, not alternate runtime support. [Adapters](docs/COMPOSITOR-ADAPTERS.md).

- Open **Bar & Dock** to compare Éther, Silk, Nova and Minimal. Nova expands on track changes. Existing layouts stay untouched until you select a preset.
- Preview **Dashboard**, **Cinematic** or **Minimal** under Lock screen. Use the magnifier to inspect the layout on this display. Private mode omits the profile, weather, app names and media. Keep-awake rules are on the same page.
- Start a 25-minute focus session from the notification header. The timer temporarily pauses popups and preserves your manual Do Not Disturb preference.
- Open lyrics and select fullscreen. Click the view to exit. Local enhanced LRC files can highlight individual words. Optional CAVA uses the PulseAudio monitor during fullscreen playback.
- **About** offers the main and experimental update channels. Experimental updates require manual approval. Switching channels turns off automatic installation.

## Quick start

The launcher is `valora`, the user service is `valora.service`, and the default profile lives in `~/.config/valora/`.

| Shortcut | Action |
| --- | --- |
| **Super + R** | Search apps and actions |
| **Super + C** | Open Control Center |
| **Super + S** | View the calendar, daylight arc and forecast |
| **Super + Shift + S** | Copy a screenshot to the clipboard |
| **Super + Shift + R** | Select what to record or stop the current recording |
| **Super + W** | Browse wallpapers and transitions |
| **Super + Esc** | Open settings |

**Super + R** opens search. Use **Ctrl + 1** through **Ctrl + 5** to switch between apps, actions, commands, calculator and clipboard history without retyping your query. You can also start with `/`, `>`, `=` or `:` for the last four modes. With focus on a tab, use **←** and **→** to change modes.

In the calendar, **←** and **→** change the month. Tab to the forecast to move between days instead. **Home** returns to today. Set a city under **Settings → Weather** to see a forecast. The lock dashboard shows the current week when weather is unavailable.

### Screenshots and recordings

Drag across one display or press **Enter** to capture the whole display under the pointer. **Esc** and right-click cancel. The capture button in Control Center opens the same toolbar.

Screenshots go to the clipboard. Enable **Settings → Screenshots → Save a PNG copy** to keep files in `Pictures/Screenshots`. Videos go to your system Videos folder as MP4. Recording starts muted. Select **System audio** for speaker output. Click the recording timer in the bar or press **Super + Shift + R** again to finish.

## Music player

| ![Three lyric modes in Valora](assets/showcase/valora/lyrics.gif) | **Flow** follows the song. Click a line to jump to it when the player supports seeking.<br><br>**Focus** displays one large phrase at a time.<br><br>**Karaoke** highlights words from their timestamps or estimates their timing from the line duration. |
| :---: | :--- |

Open **Edit widgets → Media and live context**, select Classic and start an MPRIS player. Switch modes on the card or under **Settings → Media & OSD**. Compact cards show the current line.

<details>
<summary>Use local lyrics or correct a timing offset</summary>

Save a UTF-8 file in `~/.config/valora/lyrics/` and click the refresh button on the card. Use `Artist - Title.lrc` or `Artist - Title.txt`, replacing any `/` with `_`. Valora reads local files up to 512 KiB, preferring LRC over TXT. Online lyrics are off by default. Enable **Look up lyrics online** in **Sound and media** to send the title, artist, album and duration to LRCLIB when no local lyrics match.

Add `[offset:200]` to an LRC file to show lyrics 200 ms earlier. For precise synchronization, use word timestamps such as `[00:02.00]<00:02.00>Light <00:02.70>returns` for karaoke. You can scroll untimed text manually.

The recording uses a test MPRIS player and original sample lyrics. The cover is [Evening Glow](assets/wallpapers/catalog.json) by Ian Hex, LGPLv3.

</details>

## Settings and wallpapers

Tune materials, layouts, display profiles and wallpaper transitions through the native Settings app.

<details>
<summary>Detailed Settings and wallpaper guide</summary>

Replay the butterfly intro from **Settings → About → Introduction → Show again**. The first-run animation settles into a still image and waits for a key or click.

Drag the title to the left of the search box to move Settings. Double-click the title to recenter it. Press **Ctrl + F** to find a control. Home and Profile stay at the top and bottom of the sidebar. Find interface sounds under **Notifications** and hot corners under **Hyprland**.

The desktop zooms out and blurs as Vela opens Settings. **Keyboard & Motion → Motion → Opening settings** controls the background. **Desktop view** uses one temporary frame of the selected display when available. Choose **Wallpaper only** to keep the effect without capturing windows or **No backdrop** for an instant opening. [Privacy details](docs/PRIVACY.md)

Open **Settings → Displays** and select a monitor. Choose **Resolution** and **Refresh rate** separately. If a resolution lacks your chosen rate, Valora shows the nearest option. Switching back before applying restores your selection.

Choose **Test changes** and **Keep** within 15 seconds. **Esc**, closing Settings or leaving Displays restores the previous mode. **Save profile** remembers the current mode without switching. **Forget profile** stops restoring it at login, reconnect and Hyprland reload. The profile stores the connector, make, model and settings locally in `~/.config/valora/monitors.json`.

Open **Settings → Appearance → App transparency** and search by app name or window class. Automatic background-only control (0–100%) supports Kitty, foot, Ghostty, Alacritty, Rio and simple WezTerm configurations. Choose **Hide background** to set the default background alpha to zero. Valora updates only the selected app’s native background setting on selection or slider release; text and images are not faded by Valora. Reopen the app if needed. The trash button restores the previous setting, unless a conflicting edit requires manual resolution. Zen Browser and Konsole have in-app instructions for their native controls, not Valora percentage sliders. Complex/custom configs and unsupported apps stay unchanged; old whole-window rules remain paused. [Supported apps and limitations](docs/APP-BACKGROUNDS.md).

At the bottom of **Appearance → Shell style → Window material**, choose Solid, Blur, Liquid glass, Satin, Sand or Prism. Adjust blur and tint, then tune refraction and highlights for glass. The effect samples the current monitor’s wallpaper only. Game Mode turns it off. Software rendering and power saving use a softened background without refraction.

Open **Bar & Dock → Styles** and browse three collections with the arrow buttons. Nocturne places the clock between two floating groups. **Keep my layout** preserves the module order, clock and position. Editing modules enables it automatically. To restore the original layout, turn it off and choose **Mosaic**. Under **Modules**, drag a row or focus it with **Tab** and use the arrow keys to reorder it or move it across groups.

Under **Bar & Dock → New Year**, try the snow and greeting before enabling the winter theme. Brush the snow off with the pointer. Lights, snow and the greeting have individual switches. The greeting appears once on 1 January at local midnight or at the next available moment before 06:00. Previewing it does not use up the annual greeting. Click or press any key to dismiss.

In **Wallpapers → Library**, choose a folder, a picker layout and up to eight grid columns. Smaller windows fit as many columns as space allows. **Super + W** opens the gallery. Select **Videos** beside search to browse local clips. Two bundled loops appear when the folder contains no videos. The sliders button opens favorites and collections.

With multiple displays, choose a monitor beside **Apply**. Previews and the dice button follow that choice. **All monitors** replaces individual wallpapers with a shared one. If a display disconnects, choose another or reconnect it to continue. **Esc** cancels the preview.

**Transitions** offers 22 previews, random selection, duration and strength controls. With Qt software rendering, advanced shaders fall back to a gentle zoom.

**Settings → Plugin Studio** provides an optional hyprpm catalogue, explicit terminal build/enable/disable and source guides. For verified versions, the Dynamic Cursors and HyprGlass editors copy a configuration draft; they do not automatically alter your Hyprland config. Valora does not require or automatically load plugins. [Plugin Studio](docs/PLUGIN-STUDIO.md)

**Appearance → Qt and GTK apps** previews Kvantum for a single application launch and exports removable Valora-Papirus folder themes (Violet, Blue or Grey) without changing the existing icon theme. Select an exported theme yourself in the relevant app theme settings. An optional short Timeline/Particles reveal enhances Vela’s welcome animation; reduced-motion and software fallbacks remain available. [Design extras](docs/DESIGN-EXTRAS.md).
</details>

## Widget editor

Choose, place and resize desktop widgets directly on your workspace.

<details>
<summary>Widget controls and editing instructions</summary>

In **Settings → Widgets**, use **Library** to choose widgets, resize them and change the background opacity. Text and album covers stay clear. **Placement** controls the layout and order. **Styles** previews Classic, Minimal and Aurora for the clock, player and system status. Search for **Vela** to enable the butterfly.

Right-click the desktop and choose **Edit widgets**. Pick a widget in the side catalogue (bottom tray on narrow displays). A dot marks widgets already on the desktop. Select one to resize it or change its style where available. The grid button enables 32-pixel snapping. Choose **Done** or press **Esc** to finish.

</details>

## Fonts and colors

Choose your interface typeface and compare multilingual previews.

<details>
<summary>Font selection and Arch packages</summary>

Open **Settings → Appearance → Interface font**. Search by family name and compare Cyrillic, Latin and digits. Select a sample to apply it immediately. The folder button loads a local font file. Keep the file in place between sessions. Reset restores Sans Serif.

For an existing Arch installation, add the same font families as the full installer and restart Valora.

```bash
sudo pacman -S --needed inter-font ttf-dejavu ttf-fira-sans ttf-ibm-plex ttf-jetbrains-mono ttf-lato ttf-roboto ttf-ubuntu-font-family \
  ttf-fira-code ttf-0xproto-nerd ttf-agave-nerd ttf-inconsolata-go-nerd ttf-daddytime-mono-nerd otf-comicshanns-nerd otf-opendyslexic-nerd
```

</details>

## Mouse cursors

Choose Iris, Frost, Ink or your system cursor.

<details>
<summary>Cursor setup</summary>

Open **Settings → Appearance → Mouse cursor** or search for **cursor**. Pick Iris, Frost or Ink and choose 24, 32, 40 or 48 px. Valora requests the change through Hyprland and remembers successful selections. **System cursor** uses the session environment, falling back to Adwaita at 24 px. The bundled themes provide arrow, link, text and crosshair shapes and inherit the remaining shapes from Adwaita. Applications that draw their own pointers can differ.

</details>

## Optional Fish theme

Bring the active Valora palette to your interactive Fish terminal without replacing your login shell.

<details>
<summary>Fish setup and commands</summary>

New interactive sessions use the current Valora palette, including Matugen colors when enabled. The greeting shows Vela, your local system information and a color strip. Use a Nerd Font such as JetBrainsMono Nerd Font in your terminal for the icons. Compact terminals get a shorter greeting. No Fastfetch or Starship dependency is required.

Valora Nocturne highlights commands, shortens paths and shows Git status, failed exit codes and slow command durations. Install Fish separately. Search Settings for **Fish** or open **Appearance → Fish terminal theme** below Interface font. Try the theme with `valora fish preview`, enable it with `valora fish enable` or remove it with `valora fish disable`. Open a new Fish session after changing it. The CLI manages a single link in Fish’s `conf.d` directory. It leaves `config.fish` and your login shell unchanged. A prompt defined later in your own config takes precedence.

</details>

## Update

**Settings → About → Updates** checks the selected branch. The default is `main`. Automatic installation is opt-in and limited to `main`. The experimental channel requires manual approval. Valora checks the version and revision again before installing. An older version on the selected branch will be blocked.

To update from an extracted RC archive or an up-to-date checkout, run these as the same user in Hyprland.

```bash
bash install.sh --no-login-theme
valora version
valora doctor deps
```

The installer keeps the selected package profile, personal settings and the previous runtime with its matching CLI. Use `--full` to expand a minimal profile or `--login-theme` to update SDDM explicitly. Fetching Git changes alone leaves the running copy unchanged.

If a newly installed runtime fails to start, the transaction restores the last working pair. Run `valora rollback` to switch back later. It pauses automatic updates and leaves personal settings in place. Keep a separate profile backup before testing a candidate. Rollback does not restore system packages or the shared SDDM theme.

Sample CPU and memory for a minute with `valora doctor performance --seconds 60 --interval 5`. Add `--json` for a comparable machine-readable summary; this measures the selected Quickshell process, not compositor FPS. Exit a manual `valora run` before updating. Repeated launches leave the existing shell running.

Pre-RC versions may discard unfamiliar settings on save. Valora keeps missing bar, display, style, settings and feature fields with the recovery slot. Reinstalling this candidate restores just the missing preferences and respects any changes made on the older build. Older versions can still make online lyrics requests. Check their privacy behavior before starting playback.

Before stopping a running service, setup, updates and rollback check the live desktop. Finish a capture, confirm any display changes and unlock the session first. If Valora does not respond, inspect `valora doctor runtime` before retrying.

## Commands

| Command | Purpose |
| --- | --- |
| `valora launcher` | Open the application launcher |
| `valora control` | Open Control Center |
| `valora settings` | Open Settings |
| `valora media` | Open the media overlay |
| `valora desktop` | Open desktop controls |
| `valora wallpaper` | Open the wallpaper selector |
| `valora session` | Open session and power controls |
| `valora translate` | Start screen translation |
| `valora doctor all` | Inspect installation and runtime dependencies |
| `valora doctor performance` | Inspect process CPU, RSS, threads and service restarts |
| `valora validate smoke` | Check current-session IPC and significant QML errors |

### Panel and wallpaper controls

In **Settings → Bar & Dock → Bar Studio**, select **Mosaic** for a modular top bar and a stacked clock. Applying Mosaic resets the horizontal module arrangement. Reorder it under **Bar modules**. Existing saved layouts are kept until you apply the preset.

The left sidebar and its managed Super+A binding have been retired. The shell leaves that shortcut free after Hyprland preferences are synced. Super+C opens Control Center.

Use **Settings → Wallpapers** to select a persistent picker layout. Under **Transitions**, hover a card to preview it or select one to switch from random to fixed mode. Duration zero disables desktop transitions. Strength controls distortion in Silk wave, Lens and Glass blinds, and the scale of Zoom. Videos use a fade. Qt Quick's software renderer substitutes a zoom fade for the three shader effects. The compiled shader is shipped with its source in `modules/valora/shaders`.

## Appearance and configuration

Manage your own themes and wallpaper-derived Material You colors.

<details>
<summary>Configuration files, theme commands and Matugen</summary>

The native settings file is:

```text
~/.config/valora/native.json
```

User themes are stored separately in:

```text
~/.config/valora/themes.json
```

The Settings interface is the recommended way to change everyday preferences. The theme CLI can list, import, export and remove user presets:

```bash
valora theme list
valora theme import ~/Downloads/my-theme.json
valora theme export my-theme ~/Downloads/my-theme.json
valora theme remove my-theme
```

See [Theme format](docs/THEMES.md) for the JSON schema and validation rules.

### Wallpaper colors and Matugen

The Arch installer includes **Matugen**. Use **Settings → Material You → Wallpaper adaptive theme** or search for `Matugen` to apply wallpaper colors to the shell.

- The built-in provider remains the fallback when Matugen is not installed or returns unusable output.
- Matugen is invoked in a bounded, non-interactive dry-run using a temporary isolated configuration; the user's Matugen templates and hooks are not loaded.
- The extracted palette can drive Adaptive Accent / Bar Chromatic Flow. The full Material You option maps validated Material roles into the shared Valora theme.
- Video wallpapers use a bounded still-frame sample; there is no continuous video color analysis daemon.

For existing Arch installations without Matugen, run `sudo pacman -S --needed matugen` and retry palette extraction in Appearance. Implementation notes and limitations are documented in [Wallpaper Studio redesign](docs/WALLPAPER-STUDIO-MATERIAL-REDESIGN.md).

</details>

## Project status and validation

**Current source version:** `2.0.0-rc.1` ([VERSION](VERSION)).

Valora is actively developed. Automated audits validate source boundaries, configuration contracts, localization and selected integration invariants. They do **not** prove that every feature works correctly on every Hyprland/GPU combination.

Before treating a build as release-ready, validate it on real hardware: installation and upgrade, horizontal/vertical Bar, focus and shortcuts, multi-monitor layouts, fullscreen/game behavior, audio/network devices, wallpaper/video playback, PAM/Polkit, suspend/resume and long-session resource usage.

Useful checks:

```bash
bash tests/valora-audit.sh
bash tests/runtime-payload-audit.sh
valora doctor all
valora validate smoke
```

The full live release procedure is in [Release validation](docs/RELEASE-VALIDATION.md). Known open stabilization work is tracked in the [roadmap](docs/ROADMAP.md).

## Documentation

- [Documentation index](docs/README.md) · [Theme presets](docs/THEMES.md) · [NixOS](docs/NIX.md)
- [Architecture](docs/ARCHITECTURE.md) · [Contributing](.github/CONTRIBUTING.md) · [Localization](translations/l10n/README.md)
- [Changelog](docs/CHANGELOG.md) · [Roadmap](docs/ROADMAP.md) · [Release validation](docs/RELEASE-VALIDATION.md)

## Credits and license

Valora is developed and maintained by [@killmyselfrin](https://github.com/killmyselfrin).

Released under the [GNU General Public License v3.0](LICENSE). Retained or adapted code, translations and assets preserve their applicable licenses and attribution; see [NOTICE-UPSTREAM.md](docs/licenses/NOTICE-UPSTREAM.md), [wallpaper credits](assets/wallpapers/README.md) and [screenshot notes](assets/screenshots/README.md).
