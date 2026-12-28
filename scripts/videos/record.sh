#!/usr/bin/env bash
# One invocation owns one encoder. SIGINT / SIGTERM stop that child only.
set -euo pipefail
umask 077

# Close the file even if the shell crashes instead of sending its normal
# shutdown signal. setpriv is part of util-linux on the supported Arch base.
if [[ ${1:-} == --owned ]]; then
  shift
  if command -v setpriv >/dev/null; then
    exec setpriv --pdeathsig TERM -- bash "$0" "$@"
  fi
fi

fail() { printf '[Valora] %s\n' "$2" >&2; exit "$1"; }
sound=0
fullscreen=0
monitor=""
region=""
while (($#)); do
  case "$1" in
    --sound) sound=1 ;;
    --fullscreen) fullscreen=1 ;;
    --output) shift; [[ -n ${1:-} ]] || fail 2 'Missing output.'; monitor="$1" ;;
    --region) shift; [[ -n ${1:-} ]] || fail 2 'Missing geometry.'; region="$1" ;;
    -h|--help)
      cat <<'EOF'
Usage: record.sh [--output NAME] [--fullscreen | --region 'x,y WxH'] [--sound]
Without a target, select a region using slurp. --sound captures the default
speaker monitor, never the default microphone. Press Ctrl+C to finish.
VALORA_RECORDING_DIR overrides the Videos folder (relative to HOME if needed).
EOF
      exit 0 ;;
    *) fail 2 'Unknown recorder option.' ;;
  esac
  shift
done
[[ -z $region || $fullscreen == 0 ]] || fail 2 'Choose a region or fullscreen.'
command -v wf-recorder >/dev/null || fail 20 'wf-recorder is required.'

if ((fullscreen)) && [[ -z $monitor ]]; then
  monitor="$(hyprctl monitors -j | python3 -c '
import json, sys
print(next((m.get("name", "") for m in json.load(sys.stdin) if m.get("focused")), ""))
')" || fail 21 'Could not resolve the focused output.'
  [[ -n $monitor ]] || fail 21 'No focused output.'
elif [[ -z $region && -z $monitor ]]; then
  command -v slurp >/dev/null || fail 21 'slurp is required for command-line selection.'
  region="$(slurp)" || exit 0
  [[ -n $region ]] || exit 0
fi

args=(--pixel-format yuv420p --framerate 30 --no-damage --codec-param preset=veryfast)
if [[ -n $monitor ]]; then args+=(--output "$monitor"); fi
if [[ -n $region ]]; then
  [[ $region =~ ^-?[0-9]+,-?[0-9]+\ ([1-9][0-9]*)x([1-9][0-9]*)$ ]] || fail 2 'Invalid geometry.'
  ((BASH_REMATCH[1] >= 2 && BASH_REMATCH[2] >= 2)) || fail 2 'Region is too small.'
  args+=(--geometry "$region")
fi

if ((sound)); then
  command -v pactl >/dev/null || fail 26 'Install libpulse (pactl) for system audio.'
  # Passing bare --audio when speaker discovery fails opens the default
  # input device on some systems. Require an actual output monitor.
  sink="$(pactl get-default-sink 2>/dev/null)" || fail 22 'No default audio output.'
  [[ -n $sink ]] && pactl list short sources 2>/dev/null | cut -f2 | grep -Fx -- "$sink.monitor" >/dev/null \
    || fail 22 'No system audio monitor.'
  args+=("--audio=$sink.monitor")
fi

dir="${VALORA_RECORDING_DIR:-}"
if [[ -z $dir ]]; then
  dir="$(xdg-user-dir VIDEOS 2>/dev/null || true)"
  # An unset XDG folder resolves to HOME on a minimal Wayland session.
  if [[ $dir != /* || ${dir%/} == ${HOME%/} ]]; then dir="$HOME/Videos"; fi
fi
if [[ $dir != /* ]]; then dir="$HOME/$dir"; fi
mkdir -p -- "$dir" || fail 23 'Cannot create the recording folder.'
output="$(mktemp --suffix=.mp4 -- "$dir/Valora-$(date +%Y%m%d-%H%M%S)-XXXXXX")" \
  || fail 23 'Cannot create the recording file.'
trap 'if [[ ! -s $output ]]; then rm -f -- "$output"; fi' EXIT

encoder=""
stopping=0
stop_encoder() {
  stopping=1
  if [[ -n $encoder ]]; then kill -INT "$encoder" 2>/dev/null || true; fi
}
trap stop_encoder INT TERM HUP
(
  trap - INT TERM HUP
  exec wf-recorder "${args[@]}" --overwrite --file "$output" >&2
) &
encoder=$!
if ((stopping)); then stop_encoder; fi
printf 'recording\n'

# A signal interrupts bash's wait before the encoder writes the MP4 trailer.
# Reap it before reporting completion, including on session shutdown.
status=0
wait "$encoder" || status=$?
if ((stopping && status > 128)); then
  status=0
  wait "$encoder" || status=$?
fi
encoder=""
trap - INT TERM HUP
((status == 0)) && [[ -s $output ]] || fail 24 'Recording failed.'
if command -v ffprobe >/dev/null; then
  tracks="$(ffprobe -v error -show_entries stream=codec_type -of csv=p=0 "$output")" \
    || fail 24 'Invalid recording.'
  [[ $tracks == *video* ]] || fail 24 'Missing video stream.'
  if ((sound)) && [[ $tracks != *audio* ]]; then fail 25 'Saved video without audio.'; fi
fi
printf 'saved\n'
