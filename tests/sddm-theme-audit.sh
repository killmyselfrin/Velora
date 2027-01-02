#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

fail() {
  printf 'sddm-theme-audit: %s\n' "$*" >&2
  exit 1
}

theme='display-manager/sddm/valora'
for path in \
  "$theme/Main.qml" \
  "$theme/metadata.desktop" \
  "$theme/theme.conf" \
  "$theme/background.png" \
  "$theme/avatar.svg" \
  "$theme/valora.svg" \
  scripts/install-sddm-theme.sh \
  scripts/play-ui-sound.sh; do
  [[ -e "$path" ]] || fail "missing greeter/audio path: $path"
done

cmp assets/icons/valora.svg "$theme/valora.svg" || fail 'greeter brand mark differs from the shell mark'

rg -q '^MainScript=Main\.qml$' "$theme/metadata.desktop" \
  || fail 'theme metadata does not select Main.qml'
rg -q '^Theme-Id=valora$' "$theme/metadata.desktop" \
  || fail 'theme metadata lost the valora id'
rg -q '^QtVersion=6$' "$theme/metadata.desktop" \
  || fail 'theme metadata does not request the Qt 6 greeter'

for marker in \
  'userModel.lastUser' \
  'sessionModel' \
  'sessionModel.lastIndex' \
  'sddm.login' \
  'function onLoginFailed' \
  'sddm.canPowerOff' \
  'sddm.powerOff()' \
  'sddm.canReboot' \
  'sddm.reboot()' \
  'sddm.canSuspend' \
  'sddm.suspend()'; do
  rg -q -F "$marker" "$theme/Main.qml" \
    || fail "theme lost SDDM integration marker: $marker"
done

rg -q 'THEME_TARGET="/usr/share/sddm/themes/valora"' scripts/install-login-theme.sh \
  || fail 'theme installer target changed unexpectedly'
rg -q 'CONFIG_TARGET="/etc/sddm\.conf\.d/99-valora-theme\.conf"' scripts/install-login-theme.sh \
  || fail 'theme installer config target changed unexpectedly'
rg -q -- '--enable' scripts/install-login-theme.sh \
  || fail 'theme installer lost explicit display-manager enable boundary'
rg -q -- '--preview' scripts/install-login-theme.sh \
  || fail 'theme installer lost preview mode'
rg -q 'pw-play' scripts/play-ui-sound.sh \
  || fail 'UI feedback helper no longer prefers PipeWire playback'

[[ ! -e login/sddm/valora/Main.qml ]] || fail 'duplicate legacy greeter returned'
rg -q -F '$ROOT/display-manager/sddm/valora' scripts/install-login-theme.sh || fail 'installer uses wrong theme'
rg -q -F 'exec bash "$ROOT/scripts/install-login-theme.sh" "$@"' scripts/install-sddm-theme.sh || fail 'legacy entry point diverged'
bash -n scripts/install-login-theme.sh
bash -n scripts/install-sddm-theme.sh
bash -n scripts/sync-login-wallpaper.sh
bash -n scripts/play-ui-sound.sh

(
  work=$(mktemp -d)
  trap 'rm -rf -- "$work"' EXIT
  export VALORA_LOGIN_CACHE_DIR="$work/login"
  mkdir "$VALORA_LOGIN_CACHE_DIR"
  source_image="$work/Лето %20 #1.png"
  target="$VALORA_LOGIN_CACHE_DIR/wallpaper"
  marker="$target.source-state"
  printf '%s\n' "$source_image" > "$marker"
  chmod 0644 "$marker"
  bash scripts/sync-login-wallpaper.sh "$source_image"
  [[ "$(stat -c '%a' "$marker")" == 600 ]] || fail 'old login metadata remained public'
  cp "$theme/background.png" "$source_image"
  bash scripts/sync-login-wallpaper.sh "$source_image"
  cmp "$source_image" "$target"
  [[ "$(stat -c '%a' "$target")" == 644 ]] || fail 'SDDM cannot read the wallpaper'
  [[ "$(stat -c '%a' "$marker")" == 600 ]] || fail 'new login metadata is public'
  ! grep -Fq "$source_image" "$marker" || fail 'login metadata exposes the source path'
  inode=$(stat -c '%i' "$target")
  bash scripts/sync-login-wallpaper.sh "$source_image"
  [[ "$(stat -c '%i' "$target")" == "$inode" ]] || fail 'unchanged wallpaper was recopied'
  if command -v ffmpeg >/dev/null; then
    ffmpeg -nostdin -loglevel error -i "$source_image" -vf scale=64:48 -frames:v 1 -c:v mpeg4 "$work/clip.mp4"
    bash scripts/sync-login-wallpaper.sh "$work/clip.mp4"
    [[ -s "$target" ]] || fail 'a short clip left the greeter without a frame'
    ffmpeg -nostdin -loglevel error -i "$target" -f null -
  fi
)

if command -v qmlformat >/dev/null 2>&1; then
  qmlformat "$theme/Main.qml" >/dev/null
elif [[ -x /usr/lib/qt6/bin/qmlformat ]]; then
  /usr/lib/qt6/bin/qmlformat "$theme/Main.qml" >/dev/null
fi

printf 'sddm-theme-audit: Qt6 metadata, login/session/power integration, installer safety boundary and PipeWire UI feedback path are valid\n'
