#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=scripts/live-probe.sh
source "$(dirname -- "$0")/live-probe.sh"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
RUNTIME="${VALORA_RUNTIME:-$CONFIG_HOME/quickshell/$QS_CONFIG}"
NATIVE_CONFIG="$CONFIG_HOME/valora/native.json"

failures=0
partial=0
vertical_backup=""
exercise=0
vertical_cycle=0
lock_cycle=0
capture_cycle=0
translate_cycle=0
restore_vertical_needed=0
original_vertical=""
original_bar_open=""

usage() {
  cat <<'EOF'
Valora Phase 4 live validator

Usage:
  phase4-live-check.sh [--exercise] [--vertical] [--lock] [--capture] [--translate] [--full]

Default mode is non-destructive and validates the live Hyprland/Quickshell
runtime, native source tree, IPC probe, monitor state and feature backends.

Optional runtime exercises:
  --exercise   open/close Settings, OSK, Overlay, DropShelf and Translator
  --vertical   temporarily enable the vertical bar, verify its real IPC runtime, then restore config
  --lock       perform a real lock/unlock cycle; you must unlock normally
  --capture    perform a real region screenshot and verify clipboard image data
  --translate  select public text for OCR and online translation (asks before sending)
  --full       run exercise + vertical + capture + translate + lock (interactive)
EOF
}

ok() {
  printf '  [ok] %s\n' "$*"
}

warn() {
  printf '  [--] %s\n' "$*"
}

bad() {
  printf '  [!!] %s\n' "$*"
  failures=$((failures + 1))
}

have() {
  command -v "$1" >/dev/null 2>&1
}

wait_for_secure_lock() {
  local i
  for ((i = 0; i < 50; i++)); do
    if [[ "$(ipc lock secure 2>/dev/null)" == true ]]; then return 0; fi
    sleep 0.2
  done
  return 1
}

wait_for_bar_mode() {
  local expected="$1"
  local timeout_seconds="${2:-15}"
  local i mode

  for ((i = 0; i < timeout_seconds; i++)); do
    mode="$(ipc bar mode 2>/dev/null || true)"
    if [[ "$mode" == *"$expected"* ]] && wait_for_json_value bar.ready true 1 0; then
      return 0
    fi
    sleep 1
  done
  return 1
}

# Only edit a regular, private profile. Restore the exact input bytes if no
# other preferences changed, or merge just the original orientation otherwise.
set_config_vertical() {
  python3 - "$NATIVE_CONFIG" "$vertical_backup" "$1" 2>/dev/null <<'PY'
import json, os, pathlib, stat, sys, tempfile
path, backup = map(pathlib.Path, sys.argv[1:3])
before = path.lstat()
if not stat.S_ISREG(before.st_mode) or before.st_uid != os.getuid() or before.st_nlink != 1:
    raise SystemExit(1)
raw = path.read_bytes()
data = json.loads(raw)
bar = data.setdefault("bar", {})
if sys.argv[3] == "enable":
    if bar.get("vertical", False) is not False:
        raise SystemExit(1)
    backup.write_bytes(raw)
    bar["vertical"] = True
    content = (json.dumps(data, ensure_ascii=False, indent=2) + "\n").encode()
else:
    saved = backup.read_bytes()
    original = json.loads(saved)
    if "vertical" in original.get("bar", {}):
        bar["vertical"] = original["bar"]["vertical"]
    else:
        bar.pop("vertical", None)
        if not bar and "bar" not in original:
            del data["bar"]
    content = saved if data == original else (json.dumps(data, ensure_ascii=False, indent=2) + "\n").encode()
if raw == content:
    raise SystemExit(0)
fd, tmp_name = tempfile.mkstemp(prefix=path.name + ".phase4-", dir=path.parent)
try:
    with os.fdopen(fd, "wb") as handle:
        handle.write(content)
        handle.flush()
        os.fsync(handle.fileno())
    latest = path.lstat()
    if latest.st_ino != before.st_ino or latest.st_ctime_ns != before.st_ctime_ns:
        raise SystemExit(1)
    os.replace(tmp_name, path)
finally:
    pathlib.Path(tmp_name).unlink(missing_ok=True)
PY
}

restore_vertical_config() {
  if ((restore_vertical_needed)) && [[ -s "$vertical_backup" ]]; then
    set_config_vertical restore || return 1
    restore_vertical_needed=0
  fi
}

cleanup() {
  if restore_vertical_config; then
    if [[ -n "$vertical_backup" ]]; then rm -f -- "$vertical_backup"; fi
  else
    printf 'Could not restore native.json. Recovery copy retained in %s\n' "$vertical_backup" >&2
  fi
  if [[ "$original_bar_open" == "false" ]]; then ipc bar close >/dev/null 2>&1 || true; fi
}
trap cleanup EXIT

clipboard_image_hash() {
  local digest
  digest="$(timeout 2 wl-paste --type image/png 2>/dev/null | python3 -c '
import hashlib, sys
stream = sys.stdin.buffer
header = stream.read(24)
if len(header) != 24 or not header.startswith(b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR"):
    raise SystemExit(1)
digest = hashlib.sha256(header)
for chunk in iter(lambda: stream.read(65536), b""):
    digest.update(chunk)
print(digest.hexdigest())
')" || return 1
  printf '%s\n' "$digest"
}

for arg in "$@"; do
  case "$arg" in
    --exercise) exercise=1 ;;
    --vertical) vertical_cycle=1 ;;
    --lock) lock_cycle=1 ;;
    --capture) capture_cycle=1 ;;
    --translate) translate_cycle=1 ;;
    --full)
      exercise=1
      vertical_cycle=1
      capture_cycle=1
      translate_cycle=1
      lock_cycle=1
      ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown argument: $arg" >&2; usage >&2; exit 2 ;;
  esac
done

echo 'Valora Phase 4 live validation'
echo

echo 'Session context'
if [[ -n "${WAYLAND_DISPLAY:-}" ]]; then
  ok 'WAYLAND_DISPLAY is set'
else
  bad 'WAYLAND_DISPLAY is unset'
fi
if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
  ok 'HYPRLAND_INSTANCE_SIGNATURE is set'
else
  bad 'HYPRLAND_INSTANCE_SIGNATURE is unset'
fi
if [[ "${XDG_CURRENT_DESKTOP:-}" == *Hyprland* || "${XDG_CURRENT_DESKTOP:-}" == *hyprland* ]]; then
  ok 'Hyprland desktop identified'
else
  warn 'Current desktop is not identified as Hyprland'
fi

for command_name in qs hyprctl python3 timeout; do
  if have "$command_name"; then
    ok "$command_name available"
  else
    bad "$command_name missing"
  fi
done

echo
echo 'Installed source boundary'
for path in \
  "$RUNTIME/shell.qml" \
  "$RUNTIME/modules/valora" \
  "$RUNTIME/modules/valora/ValoraRuntimeProbe.qml" \
  "$RUNTIME/modules/valora/ValoraLock.qml" \
  "$RUNTIME/modules/valora/ValoraVerticalBar.qml" \
  "$RUNTIME/modules/valora/ValoraScreenFrame.qml" \
  "$RUNTIME/modules/valora/ValoraScreenCorners.qml" \
  "$RUNTIME/modules/valora/ValoraRegionSelector.qml" \
  "$RUNTIME/modules/valora/ValoraScreenTranslator.qml" \
  "$RUNTIME/modules/valora/ValoraSettingsSearch.qml"; do
  if [[ -e "$path" ]]; then
    ok "${path#$RUNTIME/}"
  else
    bad "missing ${path#$RUNTIME/}"
  fi
done

for path in \
  "$RUNTIME/modules/ii" \
  "$RUNTIME/modules/common" \
  "$RUNTIME/services" \
  "$RUNTIME/GlobalStates.qml"; do
  if [[ -e "$path" ]]; then
    bad "retired runtime path present: ${path#$RUNTIME/}"
  fi
done

if [[ ! -e "$RUNTIME/modules/ii" && ! -e "$RUNTIME/modules/common" && ! -e "$RUNTIME/services" ]]; then
  ok 'retired compatibility source trees are absent'
fi

echo
echo 'Compositor state'
if probe_monitors; then
  ok 'Hyprland display timings available'
else
  bad 'hyprctl monitors failed or returned invalid geometry'
fi

echo
echo 'Valora runtime probe'
payload="$(phase4_json || true)"
if [[ -z "$payload" ]]; then
  bad 'runtime IPC probe unavailable; Valora is probably not running'
else
  if probe_runtime <<<"$payload"; then
    ok 'runtime IPC returned the complete Phase 4 snapshot'
  else
    bad 'runtime IPC returned invalid/incomplete Phase 4 JSON'
  fi
fi

expected_bar_mode="horizontal"
if [[ "$(printf '%s' "$payload" | json_value bar.vertical 2>/dev/null || true)" == "true" ]]; then
  expected_bar_mode="vertical"
fi
if wait_for_bar_mode "$expected_bar_mode" 5; then
  ok "active bar IPC is owned by the ${expected_bar_mode} component"
else
  bad "active bar component does not report expected mode: ${expected_bar_mode}"
fi

if ipc lock status >/dev/null 2>&1; then
  ok 'Lock IPC responds'
else
  bad 'Lock IPC status failed'
fi
if ipc settings status >/dev/null 2>&1; then
  ok 'Settings IPC responds'
else
  bad 'Settings IPC status failed'
fi

echo
echo 'Phase 4 feature backends'
if ! python3 "$RUNTIME/scripts/runtime-tools.py" --core; then
  bad 'Core capture tools are missing. Run valora deps --capture.'
fi
for command_name in slurp tesseract trans ydotool; do
  if have "$command_name"; then
    ok "$command_name available"
  else
    warn "$command_name unavailable; corresponding optional feature cannot be live-tested"
  fi
done

if [[ -f "$RUNTIME/modules/valora/pam/fprintd.conf" ]]; then
  ok 'Valora fingerprint PAM profile installed'
else
  bad 'Valora fingerprint PAM profile missing'
fi
if have fprintd-list; then
  ok 'fprintd tools available'
else
  warn 'fprintd-list unavailable; password/PAM lock remains valid but fingerprint path cannot be exercised'
fi

if ((exercise || vertical_cycle || capture_cycle || translate_cycle || lock_cycle)); then
  if ((failures)); then
    echo 'Fix session errors before exercising the desktop.' >&2
    exit 1
  fi
  if ! probe_available <<<"$payload"; then
    warn 'Finish the pending desktop operation and close open panels before live validation.'
    exit 3
  fi
  if ((capture_cycle || translate_cycle || lock_cycle)) && [[ ! -t 0 ]]; then
    warn 'Interactive capture, translation and lock checks require a terminal.'
    exit 3
  fi
fi

if ((exercise)); then
  echo
  echo 'Non-destructive surface exercises'

  if ipc settings page interface:frameEnabled >/dev/null 2>&1 && wait_for_json_value settings.open true 5; then
    ok 'Settings opened and accepted exact native control routing'
  else
    bad 'Settings did not open through exact native page/control IPC'
  fi
  ipc settings close >/dev/null 2>&1 || true

  if ipc osk open >/dev/null 2>&1 && wait_for_json_value chrome.oskOpen true 5; then
    ok 'OSK opened through live IPC'
  else
    bad 'OSK did not open through live IPC'
  fi
  ipc osk close >/dev/null 2>&1 || true

  if ipc overlay open >/dev/null 2>&1 && wait_for_json_value chrome.overlayOpen true 5; then
    ok 'Overlay opened through live IPC'
  else
    bad 'Overlay did not open through live IPC'
  fi
  ipc overlay close >/dev/null 2>&1 || true


  if ipc dropShelf open >/dev/null 2>&1 && wait_for_json_value chrome.dropShelfOpen true 5; then
    ok 'DropShelf opened through live IPC'
  else
    bad 'DropShelf did not open through live IPC'
  fi
  ipc dropShelf close >/dev/null 2>&1 || true

  if ipc screenTranslator open >/dev/null 2>&1 && wait_for_json_value capture.screenTranslatorOpen true 5; then
    ok 'Screen Translator opened through live IPC'
  else
    bad 'Screen Translator did not open through live IPC'
  fi
  ipc screenTranslator close >/dev/null 2>&1 || true
fi

if ((vertical_cycle)); then
  echo
  echo 'Vertical bar product exercise'
  if [[ ! -f "$NATIVE_CONFIG" || -L "$NATIVE_CONFIG" ]]; then
    bad 'A regular native.json is required for the vertical exercise.'
  else
    payload="$(phase4_json || true)"
    original_bar_open="$(json_value bar.open <<<"$payload" || true)"
    original_vertical="$(json_value bar.vertical <<<"$payload" || true)"
    if [[ "$original_vertical" != "true" && "$original_vertical" != "false" ]]; then
      bad 'could not read current bar.vertical value'
    else
      if [[ "$original_vertical" != "true" ]]; then
        vertical_backup="$(mktemp "$(dirname -- "$NATIVE_CONFIG")/.phase4-backup-XXXXXXXX")"
        restore_vertical_needed=1
        if probe_available <<<"$payload" && set_config_vertical enable && wait_for_json_value bar.vertical true 10; then
          ok 'temporarily enabled vertical bar through native config reload'
        else
          bad 'Native config could not be switched safely into vertical mode.'
          exit 1
        fi
      fi

      if wait_for_bar_mode vertical 10; then
        ok 'vertical ValoraBar component owns live bar IPC'
      else
        bad 'vertical bar component did not become the live bar IPC owner'
      fi

      if ipc bar close >/dev/null 2>&1 && wait_for_json_value bar.open false 5 && wait_for_json_value bar.ready true 5; then
        ok 'vertical bar close IPC updates native state'
      else
        bad 'vertical bar close IPC failed'
      fi
      if ipc bar open >/dev/null 2>&1 && wait_for_json_value bar.open true 5 && wait_for_json_value bar.ready true 5; then
        ok 'vertical bar open IPC updates native state'
      else
        bad 'vertical bar open IPC failed'
      fi

      if [[ "$original_bar_open" == "false" ]]; then
        if ipc bar close >/dev/null 2>&1 && wait_for_json_value bar.open false 5 && wait_for_json_value bar.ready true 5; then
          original_bar_open=""
        else
          bad 'failed to restore the original bar visibility'
        fi
      fi
      if [[ "$original_vertical" == "false" ]]; then
        if restore_vertical_config && wait_for_json_value bar.vertical false 10 && wait_for_bar_mode horizontal 10; then
          ok 'restored horizontal bar and original native config'
        else
          bad 'failed to restore horizontal bar after vertical exercise'
        fi
      fi
    fi
  fi
fi

if ((capture_cycle)); then
  echo
  echo 'Interactive region capture exercise'
  if ! have wl-paste; then
    bad 'wl-paste is required for capture verification'
  else
    before_hash="$(clipboard_image_hash || true)"
    echo '  Drag a region in the Valora toolbar or press Enter for the whole display.'
    if ipc region screenshot >/dev/null 2>&1; then
      changed=0
      for _ in $(seq 1 60); do
        after_hash="$(clipboard_image_hash || true)"
        if [[ -n "$after_hash" && "$after_hash" != "$before_hash" ]]; then
          changed=1
          break
        fi
        sleep 1
      done
      if ((changed)); then
        ok 'region screenshot produced new image/png clipboard data'
      else
        bad 'region screenshot did not produce new clipboard image data within 60s'
      fi
    else
      bad 'region screenshot IPC call failed'
    fi
  fi
fi

if ((translate_cycle)); then
  echo
  echo 'Interactive screen translation exercise'
  echo '  OCR runs locally. translate-shell sends the selected text to the online translation provider.'
  read -r -p '  Select public sample text for translation? [y/N] ' consent || consent=""
  if [[ "${consent,,}" != y && "${consent,,}" != yes ]]; then
    warn 'Online translation skipped.'
    translate_cycle=0
    partial=1
  fi
fi
if ((translate_cycle)); then
  echo '  Select a public text region when slurp appears.'
  ipc screenTranslator close >/dev/null 2>&1 || true
  if ipc screenTranslator translate >/dev/null 2>&1; then
    if wait_for_json_value capture.screenTranslatorOpen true 90; then
      if wait_for_json_value capture.translationReady true 2; then
        ok 'screen translation produced a nonempty result'
      else
        bad 'translation returned without a usable result'
      fi
      ipc screenTranslator close >/dev/null 2>&1 || true
    else
      bad 'screen translation result surface did not open within 90s'
    fi
  else
    bad 'screen translation IPC call failed'
  fi
fi

if ((lock_cycle && failures == 0)); then
  if ! phase4_json | probe_available; then
    warn 'Close pending operations before the lock test.'
    exit 3
  fi
  echo
  echo 'Interactive Lock exercise'
  echo '  Valora will lock now. Unlock normally with your password/fingerprint.'
  if ipc lock activate >/dev/null 2>&1; then
    if wait_for_secure_lock; then
      ok 'native WlSessionLock entered locked state'
      unlocked=0
      for _ in $(seq 1 180); do
        status="$(ipc lock status 2>/dev/null || true)"
        if [[ "$status" == *unlocked* ]]; then
          unlocked=1
          break
        fi
        sleep 1
      done
      if ((unlocked)); then
        ok 'native Lock completed a real unlock cycle'
      else
        bad 'lock remained active after 180s'
      fi
    else
      bad 'The compositor did not confirm a secure lock within 10 seconds.'
    fi
  else
    bad 'lock activation IPC failed'
  fi
fi

echo
if ((failures == 0)); then
  if ((partial)); then
    echo 'Phase 4 live validation: PARTIAL'
    exit 3
  fi
  echo 'Phase 4 live validation: PASS'
else
  printf 'Phase 4 live validation: FAIL (%d issue(s))\n' "$failures" >&2
  exit 1
fi
