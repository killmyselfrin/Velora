#!/usr/bin/env bash
set -euo pipefail

SOURCE="${1:-}"
CACHE_DIR="${VALORA_LOGIN_CACHE_DIR:-/var/cache/valora-login}"
TARGET="$CACHE_DIR/wallpaper"
STATE="$CACHE_DIR/wallpaper.source-state"

[[ -d "$CACHE_DIR" && -w "$CACHE_DIR" ]] || exit 0
# Older versions stored the full home path here. Protect it even when
# the old wallpaper is missing and a replacement cannot be prepared.
if [[ -f "$STATE" && ! -L "$STATE" && -O "$STATE" ]]; then
  chmod 0600 -- "$STATE"
fi

[[ -n "$SOURCE" ]] || exit 0
SOURCE="${SOURCE#file://}"
[[ -r "$SOURCE" && -f "$SOURCE" ]] || exit 0

# This helper is invoked as a lightweight repair pass when the shell starts and
# whenever the configured wallpaper changes. Avoid copying the same image—or,
# more importantly, decoding the same video frame with ffmpeg—on every shell
# restart. Device, inode, size and nanosecond timestamps invalidate the
# cache without writing a personal filename into the greeter directory.
source_signature="$(stat -Lc '%d:%i:%s:%y:%z' -- "$SOURCE" 2>/dev/null || true)"
[[ -n "$source_signature" ]] || exit 0

if [[ -s "$TARGET" && ! -L "$TARGET" && -f "$STATE" && ! -L "$STATE" && -r "$STATE" ]]; then
  previous_signature="$(<"$STATE")"
  if [[ "$previous_signature" == "$source_signature" ]]; then
    exit 0
  fi
fi

lower="${SOURCE,,}"
umask 077
tmp="$(mktemp -- "$CACHE_DIR/.wallpaper.XXXXXXXX")"
state_tmp=""
trap 'rm -f -- "$tmp" "$state_tmp"' EXIT
state_tmp="$(mktemp -- "$CACHE_DIR/.wallpaper-source-state.XXXXXXXX")"

case "$lower" in
  *.jpg|*.jpeg|*.png|*.webp|*.avif|*.bmp|*.svg)
    cp -- "$SOURCE" "$tmp"
    ;;
  *.mp4|*.webm|*.mkv|*.mov|*.avi)
    if ! command -v ffmpeg >/dev/null 2>&1; then
      exit 0
    fi
    ffmpeg -nostdin -hide_banner -loglevel error -y -i "$SOURCE" -map_metadata -1 -frames:v 1 -f image2 -vcodec png "$tmp"
    ;;
  *)
    exit 0
    ;;
esac

[[ -s "$tmp" ]] || exit 1
chmod 0644 "$tmp"
mv -fT -- "$tmp" "$TARGET"

printf '%s\n' "$source_signature" > "$state_tmp"
mv -fT -- "$state_tmp" "$STATE"
trap - EXIT
