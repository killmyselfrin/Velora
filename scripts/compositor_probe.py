#!/usr/bin/env python3
"""Read-only compositor IPC adapters. Not a portable shell runtime."""

from __future__ import annotations

import argparse
import json
import math
import os
import re
import subprocess
import sys


# Prefer explicit session-specific variables over desktop labels, which can be
# inherited by a nested Wayland session. Do not guess if multiple are present.
SESSION_MARKERS = {
    "hyprland": "HYPRLAND_INSTANCE_SIGNATURE",
    "sway": "SWAYSOCK",
    "niri": "NIRI_SOCKET",
}
COMMANDS = {
    "hyprland": (("hyprctl", "-j", "monitors"),),
    "sway": (("swaymsg", "-r", "-t", "get_outputs"), ("swaymsg", "-r", "-t", "get_workspaces")),
    "niri": (("niri", "msg", "--json", "outputs"), ("niri", "msg", "--json", "workspaces")),
}
OUTPUT_NAME = re.compile(r"[A-Za-z0-9_.:-]{1,128}\Z")


class ProbeError(Exception):
    pass


def detect(env):
    if not env.get("WAYLAND_DISPLAY"):
        return "none"
    matches = [name for name, marker in SESSION_MARKERS.items() if env.get(marker)]
    return matches[0] if len(matches) == 1 else "ambiguous" if matches else "unknown"


def integer(value):
    return value if type(value) is int else None


def positive(value):
    number = integer(value)
    return number if number is not None and number > 0 else None


def number(value):
    if type(value) not in (int, float):
        return None
    try:
        return value if math.isfinite(value) else None
    except OverflowError:
        return None


def boolean(value):
    return value if type(value) is bool else None


def output_name(value):
    return value if isinstance(value, str) and OUTPUT_NAME.fullmatch(value) else None


def require_list(value):
    if not isinstance(value, list) or not all(isinstance(item, dict) for item in value):
        raise ProbeError("Unexpected IPC response structure")
    return value


def object_value(value):
    return value if isinstance(value, dict) else {}


def geometry(x, y, width, height):
    result = dict(x=integer(x), y=integer(y), width=positive(width), height=positive(height))
    return result if all(value is not None for value in result.values()) else None


def output(name, logical, scale, focused, workspace):
    name = output_name(name)
    if not name:
        raise ProbeError("Invalid output connector identifier")
    scale = number(scale)
    return {
        "name": name,
        "logical": logical,
        "scale": scale if scale is not None and scale > 0 else None,
        "focused": boolean(focused),
        "workspace_id": integer(workspace),
    }


def hyprland_outputs(monitors):
    results = []
    for item in require_list(monitors):
        if item.get("disabled") is True:
            continue
        width, height, scale = positive(item.get("width")), positive(item.get("height")), number(item.get("scale"))
        transform = integer(item.get("transform"))
        # Hyprland reports physical mode dimensions and logical position. An
        # odd transform swaps axes. Never invent size for missing fields.
        if transform in (1, 3, 5, 7):
            width, height = height, width
        if width and height and scale and scale >= 0.1 and transform in range(8):
            logical = geometry(item.get("x"), item.get("y"), round(width / scale), round(height / scale))
        else:
            logical = None
        results.append(output(item.get("name"), logical, scale, item.get("focused"),
                              object_value(item.get("activeWorkspace")).get("id")))
    return results


def workspace_on(workspaces, name, active_key):
    active = [w for w in workspaces if w.get("output") == name and w.get(active_key) is True]
    return active[0] if len(active) == 1 else {}


def sway_outputs(outputs, workspaces):
    results = []
    workspaces = require_list(workspaces)
    for item in require_list(outputs):
        if item.get("active") is not True:
            continue
        name = item.get("name")
        workspace = workspace_on(workspaces, name, "visible")
        rect = object_value(item.get("rect"))
        # Sway's 'num' is -1 for named workspaces. Do not leak their names or
        # mistake -1 for a useful identifier.
        ws_num = integer(workspace.get("num"))
        results.append(output(name, geometry(rect.get("x"), rect.get("y"), rect.get("width"), rect.get("height")),
                              item.get("scale"), workspace.get("focused"),
                              ws_num if ws_num is not None and ws_num >= 0 else None))
    return results


def niri_outputs(outputs, workspaces):
    if not isinstance(outputs, dict) or not all(isinstance(item, dict) for item in outputs.values()):
        raise ProbeError("Unexpected IPC response structure")
    results = []
    workspaces = require_list(workspaces)
    for name, item in outputs.items():
        logical = item.get("logical")
        if logical is None:
            continue  # Disabled/unmapped output.
        logical = object_value(logical)
        workspace = workspace_on(workspaces, name, "is_active")
        results.append(output(name, geometry(logical.get("x"), logical.get("y"), logical.get("width"), logical.get("height")),
                              logical.get("scale"), workspace.get("is_focused"), workspace.get("id")))
    return results


NORMALIZERS = {"hyprland": hyprland_outputs, "sway": sway_outputs, "niri": niri_outputs}


def invoke(argv):
    try:
        completed = subprocess.run(argv, capture_output=True, timeout=3, check=True)
    except FileNotFoundError as ex:
        raise ProbeError(f"CLI unavailable: {argv[0]}") from ex
    except (OSError, subprocess.SubprocessError) as ex:
        # Do not publish raw IPC errors (may contain socket or user paths).
        raise ProbeError(f"IPC query failed: {argv[0]}") from ex
    if len(completed.stdout) > 1024 * 1024:
        raise ProbeError("IPC response too large")
    try:
        return json.loads(completed.stdout)
    except (UnicodeError, ValueError, RecursionError) as ex:
        raise ProbeError("Invalid IPC JSON") from ex


def probe(env=os.environ, run=invoke):
    backend = detect(env)
    report = {
        "schema": 1,
        "backend": backend,
        "shell_target": backend == "hyprland",
        "ipc_available": False,
        "outputs": [],
    }
    if backend not in COMMANDS:
        report["error"] = "No unique supported diagnostic session marker"
        return report, 2
    try:
        outputs = NORMALIZERS[backend](*(run(argv) for argv in COMMANDS[backend]))
        if len(outputs) > 64 or len({o["name"] for o in outputs}) != len(outputs):
            raise ProbeError("Too many or duplicate outputs")
        if sum(o["focused"] is True for o in outputs) > 1:
            # Output/workspace queries are separate snapshots, not atomic.
            raise ProbeError("Focus changed during snapshot; retry")
    except ProbeError as ex:
        report["error"] = str(ex)
        return report, 1
    report["outputs"] = sorted(outputs, key=lambda item: item["name"])
    report["ipc_available"] = True
    return report, 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--json", action="store_true", help="Print normalized, redacted IPC snapshot")
    args = parser.parse_args()
    report, status = probe()
    if args.json:
        print(json.dumps(report, allow_nan=False, sort_keys=True))
    else:
        print(f"Valora compositor diagnostic: {report['backend']}")
        print("  Shell target: " + ("Hyprland (live validation still required)" if report["shell_target"] else
                                     "unsupported; read-only adapter only"))
        print("  Read-only IPC: " + ("available" if report["ipc_available"] else "unavailable"))
        if "error" in report:
            print("  " + report["error"])
        for item in report["outputs"]:
            logical = item["logical"]
            size = f"{logical['width']}×{logical['height']}" if logical else "size unavailable"
            print(f"  {item['name']}: {size}, scale={item['scale']}, focused={item['focused']}, workspace={item['workspace_id']}")
    return status


if __name__ == "__main__":
    sys.exit(main())
