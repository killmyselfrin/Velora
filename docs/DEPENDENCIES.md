# Valora packages on Arch Linux and CachyOS

Use these commands as your normal user. `valora deps --profile` reports the installed profile. `valora doctor deps` pairs the package manifest with command checks. `valora doctor capture` checks screen tools without taking a screenshot. The installer uses the existing package databases with `pacman -S --needed`. It checks the proposed transaction for graphics drivers and never runs a system upgrade.

В Arch Linux и CachyOS команда `valora deps --profile` показывает сохранённый профиль. Для проверки используйте `valora doctor deps`, для захвата экрана — `valora doctor capture`. Команда с `--missing` печатает недостающие пакеты. Для установки уберите `--missing`. Обновление сохраняет текущий профиль. Для постоянного перехода на полный набор запустите `bash install.sh --full` из каталога исходников.

| Task | Check | Install missing packages |
| --- | --- | --- |
| Current profile | `valora deps --missing` | `valora deps` |
| Desktop features and fonts | `valora deps --full --missing` | `valora deps --full` |
| Capture including CLI selection | `valora deps --capture --missing` | `valora deps --capture` |
| Per-application themes | `valora deps --appearance --missing` | `valora deps --appearance` |
| Extra renderers | `valora deps --effects --missing` | `valora deps --effects` |
| Shader authoring | `valora deps --development --missing` | `valora deps --development` |

## Core profile

[required.txt](../install/arch/required.txt) defines the minimal installation. For a requirement with two providers the installer keeps either installed provider and otherwise chooses the first.

| Packages | Runtime purpose |
| --- | --- |
| `hyprland`, `quickshell` | Wayland compositor and QML shell host |
| `qt6-base`, `qt6-declarative`, `qt6-wayland` | Qt core and GUI, Qt Quick controls and the Wayland platform plugin |
| `qt6-5compat`, `qt6-svg` | Qt graphical effects and SVG icons |
| `qt6-multimedia`, `qt6-multimedia-ffmpeg` or `qt6-multimedia-gstreamer` | Video wallpapers and playback backend |
| `networkmanager` | Network status, connections and `nmcli` |
| `pipewire`, `pipewire-audio`, `wireplumber`, `pipewire-pulse` | Media graph, audio nodes, session policy and PulseAudio compatibility |
| `polkit`, `systemd`, `dbus`, `upower` | Privileged actions, user services, desktop IPC and battery status |
| `xdg-desktop-portal`, `xdg-desktop-portal-hyprland`, `xdg-desktop-portal-gtk` | Desktop requests, compositor integration and native file dialogs |
| `python`, `git`, `util-linux` | Helpers, revision resolution and process management including `setpriv` |
| `ripgrep`, `jq`, `procps-ng`, `libnotify` | Diagnostics, JSON processing, process status and desktop messages |
| `grim`, `wl-clipboard` | Screen images and `wl-copy` / `wl-paste` |
| `wf-recorder`, `libpulse`, `ffmpeg` | Recording, `pactl` monitor selection, frame extraction and `ffprobe` track checks |
| `xdg-utils`, `xdg-user-dirs` | Open links and folders, locate Pictures and Videos |
| `matugen`, `fontconfig` | Wallpaper-based color roles and installed font discovery |
| `hicolor-icon-theme`, `adwaita-icon-theme` | Icon lookup and fallback arrow shapes |
| `ttf-material-symbols-variable` or `ttf-material-symbols-variable-git` | Shell action glyphs |
| `noto-fonts`, `noto-fonts-cjk`, `ttf-jetbrains-mono-nerd` | UI and multilingual text, CJK fallback, terminal symbols |

Arch base utilities including Bash must be available. The [curl bootstrap](../install/bootstrap.sh) also needs `curl`, Git and a terminal. Privileged package changes require sudo or a working Polkit agent. Package presence alone does not provide audio routing, permission to read an external monitor or a Bluetooth radio.

## Full profile

[features.txt](../install/arch/features.txt) adds the following to the core. The first full setup offers the `sddm` login theme. Reinstalling keeps the existing greeter unless you request `--login-theme`. Install `fish` separately to use the optional shell prompt.

| Packages | Feature |
| --- | --- |
| `bluez`, `bluez-utils`, `blueman` | Bluetooth daemon, `bluetoothctl` and the advanced manager |
| `nm-connection-editor` | Network connection profiles |
| `brightnessctl`, `ddcutil`, `hyprsunset` | Laptop backlight, external displays with DDC/CI, night light |
| `slurp` | CLI region selection, OCR and translation. The shell's own selection overlay works without it. |
| `cliphist`, `libqalculate` | Clipboard history and `qalc` calculations in search |
| `python-pillow` | Built-in wallpaper palette, cover colors and manual still-image thumbnails |
| `ydotool`, `fprintd` | On-screen keyboard injection and fingerprint PAM support on compatible hardware |
| `easyeffects`, `cava` | Audio processing and the fullscreen player spectrum |
| `pciutils`, `pacman-contrib` | GPU information via `lspci` and package checks via `checkupdates` |
| `tesseract`, `tesseract-data-eng`, `tesseract-data-rus`, `translate-shell` | Text recognition, English and Russian OCR data, online translation |
| `inter-font`, `ttf-dejavu`, `ttf-fira-sans`, `ttf-ibm-plex`, `ttf-lato`, `ttf-roboto`, `ttf-ubuntu-font-family` | Additional interface families |
| `ttf-jetbrains-mono`, `ttf-fira-code`, `ttf-0xproto-nerd`, `ttf-agave-nerd`, `ttf-inconsolata-go-nerd`, `ttf-daddytime-mono-nerd`, `otf-comicshanns-nerd`, `otf-opendyslexic-nerd` | Monospace, symbol and accessibility choices |

## Opt-in integrations and development tools

These packages are outside both default profiles. Keep Quickshell and Qt on compatible builds. After a Qt upgrade check for a Quickshell rebuild before investigating rendering crashes.

| Package | Use | Without it |
| --- | --- | --- |
| `qt6ct` | Export the current colors under Appearance and choose the Valora palette in qt6ct. Launch one app with `valora themed --dark PROGRAM`. | The app keeps its normal Qt integration. |
| `adw-gtk-theme` | Use adw-gtk3 or adw-gtk3-dark for that program with `--light` or `--dark`. | The app keeps its GTK theme. |
| `kvantum` | Preview the selected Qt widget style in Appearance, or use `valora themed --kvantum PROGRAM`. | The app keeps its normal style. |
| `papirus-icon-theme` | Inspect installed folder colors or export a separate Valora-Papirus user icon theme. Choose it in your application icon settings; [guide](DESIGN-EXTRAS.md). | No preview; existing icons stay as they are. |
| `qt6-quicktimeline` | Finite keyframed Vela welcome reveal with a single Qt Quick Particles burst (Particles already ships with `qt6-declarative`). | The normal welcome animation remains, as it does under software rendering or reduced motion. |
| `qt6-lottie` | Play the original Vela animation once on the About page. | The same mark appears as SVG. |
| `qt6-canvaspainter` | Opt into accelerated drawing of winter effects on compatible Qt 6.12+ builds. | Qt Quick Canvas draws the same scene. |
| `qt6-shadertools` | Developers compile and inspect QSB files using `qsb`. Check the committed assets with `bash tests/bake-shaders.sh --check`. | The runtime uses the packaged QSB files. |
| `qt6-quickeffectmaker` | Developers can preview shader work in `qqem`. | No runtime requirement. |

Launch an application normally to stop applying the wrapper. Remove an unchanged Valora palette in Appearance or with `valora themed --palette remove`. Valora leaves modified palettes alone. The helper does not edit the desktop environment, select a system-wide Qt style or write GTK settings.

## Changes since the development preview

The core now explicitly lists the Qt base, declarative runtime and multimedia provider, D-Bus, systemd, util-linux and fontconfig. `grim`, `wf-recorder`, `libpulse` and `ffmpeg` moved into core for the capture shortcuts. `wl-clipboard` and `xdg-user-dirs` remain in core. `cava` is a full-profile feature. `nm-connection-editor` replaces the applet dependency for editing connections. `rsync` is unnecessary with staged Python deployment. The video picker and both color samplers reuse one FFmpeg still, so the former ImageMagick fallback is no longer installed. Existing packages are left in place. SDDM follows the login-theme choice. The integration and development packages above have separate manifests.

For NixOS and Home Manager use the [Nix guide](NIX.md). The Arch package names, pacman checks and profile repair commands apply to Arch-family deployments.
