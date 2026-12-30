#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=scripts/live-probe.sh
source "$(dirname -- "$0")/live-probe.sh"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
RUNTIME="${VALORA_RUNTIME:-$CONFIG_HOME/quickshell/$QS_CONFIG}"

failures=0
warnings=0

action_ok() { printf '  [ok] %s\n' "$*"; }
action_warn() { printf '  [--] %s\n' "$*"; warnings=$((warnings + 1)); }
action_bad() { printf '  [!!] %s\n' "$*"; failures=$((failures + 1)); }

wait_process_snapshot() {
  local attempts="${1:-24}"
  local payload count busy
  for ((i = 0; i < attempts; i++)); do
    payload="$(phase4_json || true)"
    count="$(printf '%s' "$payload" | json_value tasks.processCount 2>/dev/null || true)"
    busy="$(printf '%s' "$payload" | json_value tasks.busy 2>/dev/null || true)"
    if [[ "$count" =~ ^[1-9][0-9]*$ && "$busy" == "false" ]]; then
      return 0
    fi
    sleep 0.25
  done
  return 1
}

printf 'Valora product live probe\n'

if ! command -v qs >/dev/null 2>&1; then
  action_bad 'qs is unavailable'
  exit 1
fi
if ! command -v python3 >/dev/null 2>&1; then
  action_bad 'python3 is unavailable'
  exit 1
fi

for path in \
  "$RUNTIME/modules/valora/ValoraTaskManager.qml" \
  "$RUNTIME/modules/valora/ValoraOverlay.qml" \
  "$RUNTIME/modules/valora/services/ValoraProcesses.qml" \
  "$RUNTIME/modules/valora/services/ValoraLyrics.qml" \
  "$RUNTIME/scripts/lyrics-resolve.py"; do
  if [[ -f "$path" ]]; then
    action_ok "${path#$RUNTIME/} installed"
  else
    action_bad "missing ${path#$RUNTIME/}"
  fi
done

payload="$(phase4_json || true)"
if ((failures)) || ! probe_runtime <<<"$payload"; then
  action_bad 'Check the installed runtime and bar windows before validation.'
  exit 1
fi
if ! probe_available <<<"$payload" product; then
  action_warn 'Finish pending operations and close open panels before validation.'
  exit 3
fi

# Native Task Manager is a coordinated primary surface and its process service
# is intentionally dormant until the surface opens.
if ipc taskManager open >/dev/null 2>&1 && wait_for_json_value tasks.open true 20 0.25; then
  action_ok 'Task Manager opened through native IPC'
  if wait_process_snapshot 28; then
    action_ok 'Task Manager produced a live user-process snapshot'
  else
    action_bad 'Task Manager did not produce a process snapshot'
  fi
else
  action_bad 'Task Manager failed to open through native IPC'
fi
ipc taskManager close >/dev/null 2>&1 || true
if wait_for_json_value tasks.open false 12 0.25; then
  action_ok 'Task Manager closed through native IPC'
else
  action_bad 'Task Manager did not close cleanly'
fi

if ipc overlay open >/dev/null 2>&1 && wait_for_json_value chrome.overlayOpen true 20 0.25; then
  action_ok 'Fullscreen Command Deck opened through native IPC'
else
  action_bad 'Fullscreen Command Deck failed to open'
fi
ipc overlay close >/dev/null 2>&1 || true
if wait_for_json_value chrome.overlayOpen false 12 0.25; then
  action_ok 'Fullscreen Command Deck closed cleanly'
else
  action_bad 'Fullscreen Command Deck did not close cleanly'
fi

# Lyrics are track-dependent. When a player exists, detect hard resolver/network
# failures automatically; a legitimate not-found result is reported as partial
# evidence instead of failing a release for a song that simply has no lyrics.
payload="$(phase4_json || true)"
media_available="$(printf '%s' "$payload" | json_value media.available 2>/dev/null || true)"
if [[ "$media_available" == "true" ]]; then
  action_ok 'MPRIS player available'

  for ((i = 0; i < 60; i++)); do
    payload="$(phase4_json || true)"
    loading="$(printf '%s' "$payload" | json_value lyrics.loading 2>/dev/null || true)"
    [[ "$loading" != "true" ]] && break
    sleep 0.25
  done

  status="$(printf '%s' "$payload" | json_value lyrics.status 2>/dev/null || true)"
  available="$(printf '%s' "$payload" | json_value lyrics.available 2>/dev/null || true)"
  synced="$(printf '%s' "$payload" | json_value lyrics.synced 2>/dev/null || true)"
  case "$status" in
    matched)
      if [[ "$available" != true ]]; then
        action_bad 'lyrics resolver matched a track but returned no usable data'
      elif [[ "$synced" != true ]]; then
        action_warn 'lyrics loaded without synchronized lines'
      else
        action_ok 'synchronized lyrics loaded for the current player'
      fi
      ;;
    local-miss)
      action_warn 'no local lyrics found. Use an audio file with matching local lyrics.'
      ;;
    not-found|identity-mismatch)
      action_warn 'lyrics resolver completed but current track has no confident LRCLIB match'
      ;;
    network-error|resolver-failed|resolver-error|timeout|invalid-response|resolving)
      action_bad "lyrics resolver runtime failure: $status"
      ;;
    *)
      if [[ "$available" == "true" ]]; then
        action_ok 'lyrics data available'
      else
        action_warn 'lyrics unavailable. Test with a known local lyric file.'
      fi
      ;;
  esac
else
  if [[ "$media_available" == false ]]; then
    action_warn 'no MPRIS player is active. Lyrics could not be exercised.'
  else
    action_bad 'MPRIS state unavailable from the active shell'
  fi
fi

printf '  result: failures=%d warnings=%d\n' "$failures" "$warnings"
((failures == 0)) || exit 1
((warnings == 0)) || exit 3
