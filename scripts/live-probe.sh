#!/usr/bin/env bash
# Common read-only helpers for the CLI's live checks. Keep raw IPC and
# compositor responses out of the report and out of process arguments.
QS_CONFIG="${VALORA_QS_CONFIG:-valora}"

ipc() {
  timeout 5 qs -c "$QS_CONFIG" ipc call "$@"
}

phase4_json() {
  ipc runtime phase4 2>/dev/null
}

json_value() {
  python3 -c '
import json, sys
try:
    value = json.load(sys.stdin)
    if isinstance(value, str):
        value = json.loads(value)
except ValueError:
    raise SystemExit(2)
for part in sys.argv[1].split("."):
    if not isinstance(value, dict):
        raise SystemExit(2)
    value = value.get(part)
if isinstance(value, str):
    print(value)
elif value is not None:
    print(json.dumps(value, separators=(",", ":")))
' "$1"
}

wait_for_json_value() {
  local expression="$1" expected="$2" attempts="${3:-15}" interval="${4:-1}"
  local i value
  for ((i = 0; i < attempts; i++)); do
    if value="$(phase4_json | json_value "$expression" 2>/dev/null)" && [[ "$value" == "$expected" ]]; then
      return 0
    fi
    sleep "$interval"
  done
  return 1
}

# One snapshot must describe the active shell, including actual bar windows.
# A cached preference alone cannot prove that the bar loaded successfully.
probe_runtime() {
  python3 -c '
import json, sys
try:
    data = json.load(sys.stdin)
    if isinstance(data, str):
        data = json.loads(data)
    if not isinstance(data, dict) or data.get("ready") is not True:
        raise ValueError
    if not all(isinstance(data.get(key), dict) for key in ("bar", "lock", "settings", "chrome", "capture")):
        raise ValueError
    monitors = data["monitors"]
    if not isinstance(monitors, list) or not monitors:
        raise ValueError
    bar = data["bar"]
    if bar.get("ready") is not True:
        sys.exit("Valora bar windows are not ready on the selected outputs")
    if any(type(field) is not bool for field in (bar["vertical"], bar["open"], data["lock"]["locked"],
                                                  data["settings"]["open"], data["primaryOpen"])):
        raise ValueError
    direction = "vertical" if bar["vertical"] else "horizontal"
    locked = "locked" if data["lock"]["locked"] else "unlocked"
    print(f"  mode: {direction} bar · {locked} · {len(monitors)} monitor(s)")
except (ValueError, KeyError, TypeError):
    raise SystemExit(1)
'
}

# Do not dismiss a live panel, interrupt capture or attempt to exercise a
# locked desktop. Probes that only read state can still run at any time.
probe_available() {
  python3 -c '
import json, sys
try:
    state = json.load(sys.stdin)
    if isinstance(state, str):
        state = json.loads(state)
    if sys.argv[1] == "product" and not all(isinstance(state.get(key), dict) for key in ("tasks", "media", "lyrics")):
        raise ValueError
    if (state["lock"]["locked"] or state.get("restartBlocker") or state["primaryOpen"] or state["settings"]["open"]
            or state["chrome"].get("oskOpen") or state["chrome"].get("dropShelfOpen")
            or state["capture"].get("screenTranslatorOpen")):
        raise ValueError
except (ValueError, KeyError, TypeError, AttributeError):
    raise SystemExit(1)
' "${1:-}"
}

# Print only display timings and logical layout, never EDID serial numbers,
# window titles, application IDs or the names of private workspaces.
probe_monitors() {
  timeout 5 hyprctl -j monitors 2>/dev/null | python3 -c '
import json, math, sys
try:
    monitors = json.load(sys.stdin)
    if not isinstance(monitors, list) or not monitors:
        raise ValueError
    for i, monitor in enumerate(monitors, 1):
        if not isinstance(monitor, dict) or not monitor.get("name"):
            raise ValueError
        fields = {}
        for key in ("width", "height", "refreshRate", "scale", "x", "y", "transform"):
            value = monitor.get(key)
            if type(value) in (int, float) and math.isfinite(value):
                fields[key] = value
        if not all(fields.get(key, 0) > 0 for key in ("width", "height", "scale", "refreshRate")):
            raise ValueError
        print(f"  display {i}  " + json.dumps(fields, separators=(",", ":")))
except (ValueError, TypeError, OverflowError):
    raise SystemExit(1)
'
}
