#!/usr/bin/env bash
set -euo pipefail

TARGET="${1:-}"

if [[ -z "$TARGET" ]]; then
  echo 'Usage: validate-runtime-payload.sh <installed-valora-runtime>' >&2
  exit 2
fi

TARGET="$(realpath -m -- "$TARGET")"
case "$TARGET" in
  /|/home|/usr|/etc|/var|/opt|/tmp)
    echo "Refusing unsafe runtime target: $TARGET" >&2
    exit 2
    ;;
esac

fail() {
  printf '[Valora] Runtime payload invalid: %s\n' "$*" >&2
  exit 1
}

required=(
  shell.qml
  qmldir
  VERSION
  assets
  assets/icons/valora-settings.svg
  assets/icons/valora.svg
  assets/cursors/Valora-Iris/cursors/left_ptr
  assets/cursors/Valora-Frost/cursors/left_ptr
  assets/cursors/Valora-Ink/cursors/left_ptr
  assets/wallpapers/nature/08-path.jpg
  assets/wallpapers/catalog.json
  assets/wallpapers/motion/Aurora.mp4
  assets/wallpapers/motion/Aurora.jpg
  assets/wallpapers/motion/Ember.mp4
  assets/wallpapers/motion/Ember.jpg
  assets/wallpapers/licenses/CC-BY-SA-4.0.txt
  assets/wallpapers/licenses/CC-BY-4.0.txt
  assets/wallpapers/licenses/CC-BY-SA-3.0.txt
  assets/wallpapers/licenses/CC0-1.0.txt
  translations
  translations/ru_RU.json
  modules/valora/config/ValoraLocale.qml
  modules/valora/config/ValoraUserFile.qml
  modules/valora/config/ValoraStorage.qml
  modules/valora/config/ThemeDesign.js
  modules/valora/config/LockComposition.js
  modules/valora/config/AudioProfile.js
  modules/valora/services/ValoraBackup.qml
  modules/valora/ValoraBackupSettings.qml
  modules/valora/ValoraShortcuts.js
  modules/valora/optional/ValoraVelaLottie.qml
  modules/valora/optional/ValoraVelaReveal.qml
  modules/valora/optional/vela.json
  defaults/native.json
  install/arch/required.txt
  install/arch/features.txt
  install/arch/{appearance,effects,development}.txt
  modules/valora
  modules/valora/qmldir
  modules/valora/ValoraDesktopLyricModes.qml
  modules/valora/ValoraDesktopLyrics.qml
  modules/valora/ValoraLyricTiming.js
  modules/valora/ValoraDesktopWidgets.qml
  modules/valora/ValoraWidgetSurface.qml
  modules/valora/ValoraStyleCard.qml
  modules/valora/ValoraPreviewFrame.qml
  modules/valora/optional/ValoraCanvas2D.qml
  modules/valora/ValoraDayPanel.qml
  modules/valora/ValoraTimeSource.qml
  modules/valora/ValoraBar{Styles,StyleCard,Winter}.qml
  modules/valora/ValoraWinterSettings.qml
  modules/valora/ValoraNewYear{Celebration,Scene}.qml
  modules/valora/ValoraSeasonalEvents.qml
  modules/valora/ValoraSeasonalCalendar.js
  modules/valora/ValoraSnow.js
  modules/valora/services/ValoraAppBackgrounds.qml
  modules/valora/ValoraDesktopEditGrid.qml
  modules/valora/ValoraDesktop{Vela,Timer,Calendar,Weather}Widget.qml
  modules/valora/ValoraWallpaperCinema.qml
  modules/valora/ValoraWallpaperShellPreview.qml
  modules/valora/ValoraIntroScene.qml
  modules/valora/ValoraBarChromaticWash.qml
  modules/valora/shaders/reveal.frag.qsb
  modules/valora/ValoraGlassBackdrop.qml
  modules/valora/ValoraControlCenterSections.qml
  modules/valora/ValoraFishTheme.qml
  modules/valora/ValoraCursorPicker.qml
  modules/valora/ValoraDesktopStyle.qml
  modules/valora/shaders/liquid.frag.qsb
  modules/valora/ValoraSettingsDepth.qml
  modules/valora/ValoraSettingsOpening.qml
  modules/valora/shaders/settings-depth.frag.qsb
  modules/valora/ValoraDesktopClockStyles.qml
  modules/valora/ValoraDesktopMediaStyles.qml
  modules/valora/ValoraDesktopSystemStyles.qml
  modules/valora/ValoraDesktopWidgetStyleStudio.qml
  modules/valora/ValoraTaskManager.qml
  modules/valora/ValoraOverlay.qml
  modules/valora/ValoraSettingsScenes.qml
  modules/valora/services/ValoraProcesses.qml
  modules/valora/services/ValoraLyrics.qml
  modules/valora/services/ValoraCoverAccent.qml
  modules/valora/services/ValoraUpdater.qml
  modules/valora/services/ValoraScenes.qml
  modules/valora/services/ValoraRecorder.qml
  modules/valora/ValoraCaptureOverlay.qml
  modules/valora/ValoraRegionSelector.qml
  panelFamilies/ValoraFamily.qml
  scripts/autostart.sh
  scripts/uninstall.py
  modules/valora/ValoraAudioStudio.qml
  modules/valora/services/ValoraAudioEffects.qml
  scripts/audio-engine.py
  scripts/app_backgrounds.py
  scripts/plugin_studio.py
  scripts/fish-theme.sh
  scripts/valora-nocturne.fish
  scripts/cursor-theme.py
  scripts/lock-metrics.py
  scripts/install-deps.sh
  scripts/runtime-tools.py
  scripts/compositor_probe.py
  scripts/display-color.py
  scripts/toolkit_theme.py
  scripts/papirus_overlay.py
  scripts/prune-runtime.sh
  scripts/validate-runtime-payload.sh
  scripts/runtime-smoke-check.sh
  scripts/live-probe.sh
  scripts/phase4-live-check.sh
  scripts/product-live-check.sh
  scripts/release-live-check.sh
  scripts/screen-share.sh
  scripts/process-snapshot.py
  scripts/lyrics-resolve.py
  scripts/cover-accent.py
  scripts/update-valora.py
  scripts/runtime_transaction.py
  scripts/theme-catalog.py
  scripts/localize-runtime.py
  scripts/hyprland-sync.py
  scripts/hyprland_entry.py
  scripts/current-weather.py
  scripts/generate-ui-sounds.py
  scripts/play-ui-sound.sh
  scripts/matugen-palette.py
  scripts/spectrum.conf
  scripts/sync-login-wallpaper.sh
  scripts/valora-backup.py
  scripts/graphics-driver-check.py
  scripts/region-ocr.sh
  scripts/region-search.sh
  scripts/screen-translate.sh
  scripts/thumbnails/thumbgen.py
  scripts/wallpaper-palette.py
  scripts/videos/record.sh
  scripts/screenshot.sh
)

for path in "${required[@]}"; do
  [[ -e "$TARGET/$path" ]] || fail "missing $path"
  if [[ "$path" == *.sh ]]; then
    bash -n "$TARGET/$path" || fail "$path has invalid shell syntax"
  fi
done

[[ "$(tr -d '\r\n' < "$TARGET/qmldir")" == 'module qs' ]] \
  || fail 'root qmldir must contain only module qs'
[[ -s "$TARGET/VERSION" ]] || fail 'VERSION is empty'
# The edit grid is optional at boot, but must be shipped and registered so
# users don't enter a non-functional editor after an incomplete upgrade.
grep -Fxq 'ValoraDesktopEditGrid 1.0 ValoraDesktopEditGrid.qml' \
  "$TARGET/modules/valora/qmldir" \
  || fail 'desktop edit grid is absent from qmldir'
grep -Fq 'Qt.resolvedUrl("ValoraDesktopEditGrid.qml")' \
  "$TARGET/modules/valora/ValoraDesktopWidgets.qml" \
  || fail 'desktop edit grid is not loaded lazily by the renderer'
grep -Fxq 'ValoraWallpaperCinema 1.0 ValoraWallpaperCinema.qml' \
  "$TARGET/modules/valora/qmldir" \
  || fail 'cinematic wallpaper view missing from QML module'
grep -Fxq 'ValoraBarChromaticWash 1.0 ValoraBarChromaticWash.qml' \
  "$TARGET/modules/valora/qmldir" \
  || fail 'Chromatic Flow material missing from QML module'
grep -Fq 'Qt.resolvedUrl("ValoraWallpaperCinema.qml")' \
  "$TARGET/modules/valora/ValoraWallpaperSelector.qml" \
  || fail 'wallpaper selector lost lazy cinematic view fallback'
for type_name in ValoraDesktopClockStyles ValoraDesktopMediaStyles ValoraDesktopSystemStyles ValoraDesktopWidgetStyleStudio ValoraWallpaperShellPreview ValoraIntroScene ValoraControlCenterSections; do
  grep -Fxq "$type_name 1.0 $type_name.qml" "$TARGET/modules/valora/qmldir" \
    || fail "required component $type_name is not registered in qmldir"
done



# Compare the staged defaults with the staged QML config schema instead
# of hard-coding a version here. This validator runs for every OTA update.
python3 - "$TARGET/defaults/native.json" "$TARGET/modules/valora/config/ValoraConfig.qml" <<'PY' || fail 'defaults/native.json schemaVersion does not match the Valora runtime config'
import json
import pathlib
import re
import sys

try:
    defaults = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))
    qml = pathlib.Path(sys.argv[2]).read_text(encoding="utf-8")
except (OSError, json.JSONDecodeError):
    raise SystemExit(1)

match = re.search(r"^\s*readonly property int schemaVersion:\s*(\d+)\s*$", qml, re.MULTILINE)
valid = (
    isinstance(defaults, dict)
    and match is not None
    and type(defaults.get("schemaVersion")) is int
    and defaults["schemaVersion"] == int(match.group(1))
)
raise SystemExit(0 if valid else 1)
PY

python3 - "$TARGET" "${required[@]}" <<'PY' || fail 'native Python runtime helper is invalid'
import pathlib
import sys
for raw in sys.argv[2:]:
    if raw.endswith(".py"):
        path = pathlib.Path(sys.argv[1]) / raw
        compile(path.read_bytes(), str(path), "exec")
PY

source_only=(
  .git
  .github
  docs
  tests
  install/patches
  install/install-valora.sh
  patches
  AGENTS.md
  ARCHITECTURE.md
  CONTRIBUTING.md
  INDEPENDENCE-PLAN.md
  README.md
  install-valora.sh
  modules/common
  modules/ii
  services
  GlobalStates.qml
  ReloadPopup.qml
  settings.qml
  welcome.qml
)
for path in "${source_only[@]}"; do
  [[ ! -e "$TARGET/$path" ]] || fail "source-only path present: $path"
done

root_qml_count="$(find "$TARGET" -mindepth 1 -maxdepth 1 -type f -name '*.qml' -printf '.' | wc -c)"
[[ "$root_qml_count" -eq 1 ]] || fail "expected one root QML file, found $root_qml_count"

family_qml_count="$(find "$TARGET/panelFamilies" -mindepth 1 -maxdepth 1 -type f -name '*.qml' -printf '.' | wc -c)"
[[ "$family_qml_count" -eq 1 ]] || fail "expected one panel family, found $family_qml_count"

module_dir_count="$(find "$TARGET/modules" -mindepth 1 -maxdepth 1 -type d -printf '.' | wc -c)"
[[ "$module_dir_count" -eq 1 && -d "$TARGET/modules/valora" ]] \
  || fail 'modules/ must contain only the native valora module'

if find "$TARGET/scripts" -mindepth 1 -maxdepth 1 -type f -name '*-audit.sh' -print -quit | grep -q .; then
  fail 'source-only audit script present'
fi

if find "$TARGET" -path "$TARGET/.git" -prune -o -type f \
  \( -iname '*.ttf' -o -iname '*.otf' -o -iname '*.woff' -o -iname '*.woff2' -o -iname '*.eot' \) \
  -print -quit | grep -q .; then
  fail 'vendored font binary present'
fi

printf '[Valora] Runtime payload valid: %s\n' "$TARGET"
