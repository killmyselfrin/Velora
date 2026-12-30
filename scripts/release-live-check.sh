#!/usr/bin/env bash
set -euo pipefail

CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
# shellcheck source=scripts/live-probe.sh
source "$(dirname -- "$0")/live-probe.sh"
RUNTIME="${VALORA_RUNTIME:-$CONFIG_HOME/quickshell/$QS_CONFIG}"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

run_phase4=0
full=0
report=""

usage() {
  cat <<'EOF'
Valora live release validator

Usage:
  release-live-check.sh [--phase4] [--full] [--report PATH]

Modes:
  default     Collect live environment/runtime evidence and run the current
              non-destructive product probe (Task Manager, Command Deck, MPRIS/Lyrics state).
  --phase4    Also run the safe Phase 4 live probe.
  --full      Run `phase4-live-check.sh --full`, the product probe and ask for
              remaining hardware/visual confirmations that CI cannot establish.

The full mode can enter the real WlSessionLock/PAM path and interactive
capture/translation flows through the existing Phase 4 validator.
Reports are private files. --report requires a new path and never replaces an existing report.
EOF
}

while (($#)); do
  case "$1" in
    --phase4)
      run_phase4=1
      ;;
    --full)
      run_phase4=1
      full=1
      ;;
    --report)
      shift
      [[ $# -gt 0 ]] || { echo 'release-live-check: --report requires a path' >&2; exit 2; }
      report="$1"
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "release-live-check: unknown argument: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
  shift
done

umask 077
if [[ -z "$report" ]]; then
  report_dir="$STATE_HOME/valora/reports"
  mkdir -p -- "$report_dir"
  report="$(mktemp "$report_dir/release-validation-$(date +%Y%m%d-%H%M%S)-XXXXXX.txt")"
  exec 3>"$report"
else
  mkdir -p -- "$(dirname -- "$report")"
  set -C
  if [[ -e "$report" || -L "$report" ]] || ! exec 3>"$report"; then
    echo 'release-live-check: choose a new, writable report path' >&2
    exit 2
  fi
  set +C
fi
printf 'Report file: %s\n' "$report"

failures=0
partial=0
phase4_status='not-run'
product_status='not-run'
monitor_count=0

section() {
  printf '\n== %s ==\n' "$1"
}

ok() {
  printf '[ok] %s\n' "$*"
}

warn() {
  printf '[--] %s\n' "$*"
  partial=$((partial + 1))
}

fail() {
  printf '[!!] %s\n' "$*"
  failures=$((failures + 1))
}

command_line() {
  local name="$1"
  if command -v "$name" >/dev/null 2>&1; then
    printf '[ok] %s\n' "$name"
  else
    printf '[!!] %-18s missing\n' "$name"
    failures=$((failures + 1))
  fi
}

ask_gate() {
  local key="$1"
  local question="$2"
  local answer=""

  if [[ ! -t 0 ]]; then
    printf '[--] %s: interactive confirmation unavailable (non-TTY)\n' "$key"
    partial=$((partial + 1))
    return 0
  fi

  while true; do
    printf '%s [y/n/s]: ' "$question"
    IFS= read -r answer || answer=s
    case "${answer,,}" in
      y|yes)
        printf '[ok] %s: confirmed\n' "$key"
        return 0
        ;;
      n|no)
        printf '[!!] %s: failed/not acceptable\n' "$key"
        failures=$((failures + 1))
        return 0
        ;;
      s|skip|'')
        printf '[--] %s: not validated in this run\n' "$key"
        partial=$((partial + 1))
        return 0
        ;;
      *)
        echo 'Please answer y, n or s.'
        ;;
    esac
  done
}

run_checks() {
  printf 'Valora live release validation\n'
  printf 'timestamp: %s\n' "$(date --iso-8601=seconds)"
  if [[ -f "$RUNTIME/VERSION" ]]; then
    version="$(<"$RUNTIME/VERSION")"
    [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-(dev|rc\.[0-9]+))?$ ]] && printf 'Valora %s\n' "$version"
  fi
  if [[ -f "$RUNTIME/REVISION" ]]; then
    revision="$(<"$RUNTIME/REVISION")"
    [[ "$revision" =~ ^[0-9a-f]{40}$ ]] && printf 'revision %s\n' "$revision"
  fi

  section 'Session boundary'
  if [[ -n "${WAYLAND_DISPLAY:-}" ]]; then
    ok 'WAYLAND_DISPLAY is set'
  else
    fail 'WAYLAND_DISPLAY is unset. Run in an active Wayland session.'
  fi
  if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
    ok 'HYPRLAND_INSTANCE_SIGNATURE is set'
  else
    fail 'HYPRLAND_INSTANCE_SIGNATURE is unset. A live Hyprland instance is required.'
  fi

  section 'Required commands'
  for name in qs hyprctl python3 systemctl journalctl timeout; do
    command_line "$name"
  done
  if command -v pacman >/dev/null 2>&1; then
    pacman -Q hyprland quickshell qt6-base qt6-declarative 2>/dev/null |
      grep -E '^(hyprland|quickshell|qt6-base|qt6-declarative) [0-9a-zA-Z.+:_~-]+$' || :
  fi

  section 'Installed runtime'
  for path in \
    "$RUNTIME/shell.qml" \
    "$RUNTIME/qmldir" \
    "$RUNTIME/modules/valora" \
    "$RUNTIME/modules/valora/ValoraTaskManager.qml" \
    "$RUNTIME/modules/valora/ValoraOverlay.qml" \
    "$RUNTIME/modules/valora/services/ValoraProcesses.qml" \
    "$RUNTIME/modules/valora/services/ValoraLyrics.qml" \
    "$RUNTIME/panelFamilies/ValoraFamily.qml" \
    "$RUNTIME/scripts/lyrics-resolve.py" \
    "$RUNTIME/scripts/live-probe.sh" \
    "$RUNTIME/scripts/product-live-check.sh" \
    "$RUNTIME/scripts/phase4-live-check.sh" \
    "$RUNTIME/scripts/release-live-check.sh" \
    "$RUNTIME/scripts/validate-runtime-payload.sh"; do
    if [[ -e "$path" ]]; then
      ok "${path#$RUNTIME/}"
    else
      fail "missing ${path#$RUNTIME/}"
    fi
  done

  if [[ -f "$RUNTIME/scripts/validate-runtime-payload.sh" ]]; then
    if bash "$SCRIPT_DIR/validate-runtime-payload.sh" "$RUNTIME" >/dev/null 2>&1; then
      ok 'strict installed-runtime payload validation passed'
    else
      fail 'strict installed-runtime payload validation failed'
    fi
  fi

  section 'Shell service'
  if systemctl --user --quiet is-active valora.service 2>/dev/null; then
    ok 'valora.service active'
  else
    warn 'valora.service is not active; a foreground qs -c valora process may still be valid'
  fi

  section 'Graphics'
  # Only the PCI vendor and device IDs, no bus address or subsystem serial.
  if gpu="$(timeout 5 lspci -n 2>/dev/null | awk '$2 ~ /^03[0-9a-f][0-9a-f]:$/ {print $3}' |
            grep -Ei '^[0-9a-f]{4}:[0-9a-f]{4}$')" && [[ -n "$gpu" ]]; then
    printf 'Display controller IDs\n%s\n' "$gpu"
  else
    warn 'No display controller information available. Install pciutils to include GPU IDs.'
  fi

  section 'Hyprland monitors'
  if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] && summary="$(probe_monitors)"; then
    printf '%s\n' "$summary"
    monitor_count="$(grep -c '  display ' <<<"$summary")"
    ok "Hyprland reported $monitor_count monitor(s)"
    if active="$(timeout 5 hyprctl -j activewindow 2>/dev/null | json_value fullscreen 2>/dev/null)" &&
        [[ "$active" =~ ^[0-3]$ ]]; then
      printf 'Active fullscreen mode %s\n' "$active"
    else
      printf 'No active fullscreen mode reported\n'
    fi
  else
    fail 'Cannot verify Hyprland monitor geometry'
  fi

  if ((failures == 0)); then
    section 'Current product live probe'
    if bash "$SCRIPT_DIR/product-live-check.sh"; then
      product_status='pass'
      ok 'Task Manager / Command Deck / current media runtime probe passed'
    elif (($? == 3)); then
      product_status='partial'
      warn 'Product probe incomplete. Check the session and play a track with synchronized lyrics.'
    else
      product_status='failed'
      fail 'Current product live probe failed'
    fi
  fi

  if ((run_phase4 && failures == 0)); then
    section 'Phase 4 live validator'
    mode=probe
    args=()
    if ((full)); then
      mode=full
      args+=(--full)
    fi
    if bash "$SCRIPT_DIR/phase4-live-check.sh" "${args[@]}"; then
      phase4_status="pass-$mode"
      ok "Phase 4 $mode live validator passed"
    elif (($? == 3)); then
      phase4_status='partial'
      warn 'Phase 4 actions require an idle desktop and an interactive terminal.'
    else
      phase4_status="failed-$mode"
      fail "Phase 4 $mode live validator failed"
    fi
  fi

  if ((full && failures == 0)); then
    section 'Release gates that require human observation'
    ask_gate fresh-install 'Did a clean Arch or CachyOS installation complete and start Valora on Hyprland?'
    ask_gate upgrade 'Did upgrade and rollback preserve themes, widgets, wallpaper, shortcuts and settings after restart?'
    ask_gate graphics-session 'Did an extended physical GPU session keep memory and frame times stable without flicker, corruption or crashes?'
    ask_gate resume 'Did the panel recover after suspend, lock, unlock, a refresh rate change and display reconnection?'
    ask_gate devices 'Did real Wi-Fi, Bluetooth, audio routing, microphone and brightness changes work and persist?'
    ask_gate capture 'Did screenshot and video recording, including playback with sound, work on the intended output?'
    ask_gate desktop 'Did settings search, keyboard navigation, widgets, wallpaper and reduced motion work at normal and fractional scale?'
    ask_gate task-manager 'Did the native Task Manager render correctly, refresh processes and keep End/Force stop confirmations clear and safe?'
    ask_gate media-lyrics 'With a known lyrics-supported track, did Media show the correct lyrics and keep synchronized lyrics aligned with playback?'

    if ((monitor_count >= 2)); then
      ask_gate multi-monitor 'With all detected monitors connected, did Valora placement, focus and input behavior work correctly?'
    else
      warn 'multi-monitor: fewer than two monitors detected; multi-monitor release gate remains unvalidated'
    fi

    ask_gate fullscreen-game 'Did a real fullscreen/game workload keep Bar/Dock behavior correct and allow the Command Deck / Media Overlay to open, interact and close cleanly?'
  fi

  section 'Result'
  printf 'product:  %s\n' "$product_status"
  printf 'phase4:   %s\n' "$phase4_status"
  printf 'failures: %d\n' "$failures"
  printf 'partial:  %d\n' "$partial"

  if ((failures > 0)); then
    echo 'RELEASE VALIDATION: FAIL'
    exit 1
  fi
  if ((partial > 0)); then
    echo 'RELEASE VALIDATION: PARTIAL — no hard failure, but one or more live gates remain unvalidated'
    exit 3
  fi

  echo 'RELEASE VALIDATION: PASS for the gates exercised in this run'
}

# Keep the opened descriptor rather than resolving the user path again.
# Pipefail also propagates a failed report write to the calling CLI.
run_checks | tee /dev/fd/3
