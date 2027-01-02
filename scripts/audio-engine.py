#!/usr/bin/env python3
"""Opt-in Valora Audio: own transient native PipeWire filter-chain client."""
import argparse
import json
import math
from pathlib import Path
import shutil
import subprocess
import time

UNIT = "valora-audio-engine.service"
DESCRIPTION = "Valora managed stereo audio effects"
SINK = "valora_audio_effects"
PLAYBACK = SINK + ".playback"
REMOTE = "pipewire-0"
PRESETS = {
    "flat": [0, 0, 0, 0, 0],
    "bass": [4, 2, 0, -1, 0],
    "voice": [-3, -1, 1, 3, 0],
    "headphones": [2, 0, -1, 1, 2],
}
BANDS = [80, 250, 1000, 3000, 8000]


class AudioError(Exception):
    pass


def run(args, timeout=6):
    try:
        return subprocess.run(args, capture_output=True, text=True, timeout=timeout)
    except (OSError, subprocess.TimeoutExpired) as exc:
        raise AudioError("command") from exc


def dump():
    result = run(["pw-dump", "-r", REMOTE])
    try:
        graph = json.loads(result.stdout)
        if result.returncode or not isinstance(graph, list):
            raise ValueError
        return graph
    except ValueError as exc:
        raise AudioError("pipewire") from exc


def props(obj):
    return obj.get("info", {}).get("props", {}) or {}


def nodes(graph):
    return [obj for obj in graph if obj.get("type") == "PipeWire:Interface:Node"]


def targets(graph):
    """Offer known device-backed sinks, never other processing/virtual sinks."""
    result = []
    for obj in nodes(graph):
        p = props(obj)
        serial = str(p.get("object.serial", ""))
        name = p.get("node.name", "")
        if (p.get("media.class") != "Audio/Sink" or not serial.isdecimal()
                or len(serial) > 20 or not isinstance(name, str) or not name
                or name in (SINK, PLAYBACK) or p.get("node.virtual") in (True, "true")
                or p.get("device.id") is None):
            continue
        description = str(p.get("node.description") or p.get("node.nick") or name)
        result.append({"serial": serial, "label": description[:160], "name": name, "id": obj["id"]})
    return sorted(result, key=lambda x: (x["label"], x["serial"]))


def compressor_path():
    # Deliberately never discover/load arbitrary libraries through LADSPA_PATH.
    for directory in ("/usr/lib/ladspa", "/usr/lib64/ladspa", "/usr/lib/x86_64-linux-gnu/ladspa",
                      "/usr/lib/aarch64-linux-gnu/ladspa"):
        path = Path(directory) / "sc4_1882.so"
        if path.is_file():
            return str(path)
    return ""


def graph_args(serial, gains, balance, compressor=""):
    """PipeWire JSON object from validated, bounded numeric controls only."""
    if (not isinstance(serial, str) or not serial.isdecimal() or len(serial) > 20
            or len(gains) != 5 or any(not math.isfinite(g) or not -6 <= g <= 6 for g in gains)
            or not math.isfinite(balance) or not -1 <= balance <= 1):
        raise AudioError("invalid")
    # Conservative headroom: sum positive EQ gains. Balance only attenuates.
    headroom = 10 ** (-sum(max(0, gain) for gain in gains) / 20)
    filters = {"nodes": [], "links": [], "inputs": [], "outputs": []}
    ends = []
    def add(name, label, control):
        filters["nodes"].append({"type": "builtin", "name": name, "label": label, "control": control})
    def link(source, destination):
        filters["links"].append({"output": source, "input": destination})
    for channel, scale in (("l", 1 - max(balance, 0)), ("r", 1 + min(balance, 0))):
        name = channel + "_trim"
        # Old PipeWire releases support the mixer gain used here as well.
        add(name, "mixer", {"Gain 1": round(headroom * scale, 8)})
        filters["inputs"].append(name + ":In 1")
        tail = name + ":Out"
        for index, (freq, gain) in enumerate(zip(BANDS, gains)):
            name = f"{channel}_band{index}"
            add(name, "bq_peaking", {"Freq": freq, "Q": 0.9, "Gain": gain})
            link(tail, name + ":In")
            tail = name + ":Out"
        ends.append(tail)
    if compressor:
        # SWH SC4 stereo linked compressor; use port names from its published
        # descriptor, no makeup boost.
        filters["nodes"].append({"type": "ladspa", "name": "compress", "plugin": compressor,
                                 "label": "sc4", "control": {
                                     "RMS/peak": 0.5, "Attack time (ms)": 10,
                                     "Release time (ms)": 150, "Threshold level (dB)": -18,
                                     "Ratio (1:n)": 3, "Knee radius (dB)": 3, "Makeup gain (dB)": 0}})
        for tail, port in zip(ends, ("Left input", "Right input")):
            link(tail, f"compress:{port}")
        ends = ["compress:Left output", "compress:Right output"]
    filters["outputs"] = ends
    return {
        "node.description": "Valora Audio", "media.name": "Valora Audio",
        "audio.channels": 2, "audio.position": ["FL", "FR"],
        "filter.graph": filters,
        "capture.props": {"node.name": SINK, "node.description": "Valora Audio",
                          "media.class": "Audio/Sink", "node.virtual": True,
                          "priority.session": 0, "node.link-group": SINK},
        "playback.props": {"node.name": PLAYBACK, "node.passive": True,
                           "target.object": serial, "node.dont-fallback": True,
                           "node.dont-reconnect": True, "node.dont-move": True,
                           "node.link-group": SINK},
    }


def unit_state():
    result = run(["systemctl", "--user", "show", UNIT, "--property=LoadState,ActiveState,Description,Transient"])
    fields = dict(line.split("=", 1) for line in result.stdout.splitlines() if "=" in line)
    if fields.get("LoadState") == "not-found":
        return False
    if result.returncode or not fields.get("LoadState"):
        raise AudioError("systemd")
    if fields.get("Description") != DESCRIPTION or fields.get("Transient") != "yes":
        raise AudioError("collision")
    return fields.get("ActiveState") not in ("inactive", "failed")


def stop():
    if unit_state():
        if run(["systemctl", "--user", "stop", UNIT]).returncode:
            raise AudioError("stop")


def default_name(graph):
    for obj in graph:
        if obj.get("type") != "PipeWire:Interface:Metadata" or obj.get("props", {}).get("metadata.name") != "default":
            continue
        for item in obj.get("metadata", []):
            if item.get("key") == "default.audio.sink" and item.get("subject", 0) == 0:
                value = item.get("value", {})
                if isinstance(value, str):
                    try:
                        value = json.loads(value)
                    except ValueError:
                        continue
                if isinstance(value, dict):
                    return value.get("name", "")
    return ""


def active_nodes(graph):
    return {props(obj).get("node.name"): obj["id"] for obj in nodes(graph)
            if props(obj).get("node.name") in (SINK, PLAYBACK)}


def linked(graph, expected):
    by_name = active_nodes(graph)
    if len(by_name) != 2:
        return False
    ports = {obj["id"]: props(obj) for obj in graph
             if obj.get("type") == "PipeWire:Interface:Port"}
    linked_channels = {}
    for obj in graph:
        if obj.get("type") != "PipeWire:Interface:Link":
            continue
        info = obj.get("info", {})
        if info.get("output-node-id") != by_name[PLAYBACK]:
            continue
        # Both stereo legs must terminate at the selected device. A partial
        # or unexpected link is never reported as a successful connection.
        if info.get("input-node-id") != expected:
            return False
        output = ports.get(info.get("output-port-id"), {})
        channel = output.get("audio.channel")
        input_id = info.get("input-port-id")
        if channel in ("FL", "FR") and input_id in ports:
            linked_channels[channel] = input_id
    return (set(linked_channels) == {"FL", "FR"}
            and len(set(linked_channels.values())) == 2)


def status():
    state = {"available": False, "running": False, "linked": False, "targets": [],
             "compressor": bool(compressor_path()), "error": ""}
    try:
        if any(not shutil.which(name) for name in ("pw-cli", "pw-dump", "systemctl", "systemd-run")):
            raise AudioError("tools")
        state["running"] = unit_state()
        graph = dump()
        state["targets"] = targets(graph)
        state["available"] = bool(state["targets"])
        expected_serial = next((str(props(obj).get("target.object", "")) for obj in nodes(graph)
                                if props(obj).get("node.name") == PLAYBACK), "")
        state["linked"] = state["running"] and any(
            t["serial"] == expected_serial and linked(graph, t["id"]) for t in state["targets"])
        if not state["running"] and active_nodes(graph):
            raise AudioError("collision")
    except AudioError as exc:
        state["error"] = str(exc)
        state["available"] = False
    return state


def start(serial, gains, balance, compress):
    # No restart/move/default actions. The user must bypass first.
    if unit_state():
        raise AudioError("running")
    initial = dump()
    if active_nodes(initial):
        raise AudioError("collision")
    target = next((t for t in targets(initial) if t["serial"] == serial), None)
    if not target:
        raise AudioError("target")
    compressor = compressor_path() if compress else ""
    if compress and not compressor:
        raise AudioError("compressor")
    args = graph_args(serial, gains, balance, compressor)
    cli = shutil.which("pw-cli")
    if not cli:
        raise AudioError("tools")
    launch = ["systemd-run", "--user", "--quiet", "--collect", "--unit=" + UNIT,
              "--description=" + DESCRIPTION, "--property=Type=exec",
              "--property=StandardOutput=null", "--property=StandardError=journal",
              "--property=TimeoutStopSec=3s",
              "--property=PartOf=valora.service graphical-session.target", "--", cli, "-r", REMOTE, "-m",
              "load-module", "libpipewire-module-filter-chain", json.dumps(args, separators=(",", ":"))]
    if run(launch).returncode:
        raise AudioError("start")
    # Successful process launch is not a successful filter. Check the actual
    # graph and refuse a session-manager default switch before exposing success.
    try:
        deadline = time.monotonic() + 4
        while time.monotonic() < deadline:
            current = dump()
            if default_name(current) == SINK and default_name(initial) != SINK:
                raise AudioError("default")
            same_target = next((t for t in targets(current) if t["serial"] == serial), None)
            if same_target is None:
                raise AudioError("target")
            if linked(current, same_target["id"]):
                return
            if not unit_state():
                break
            time.sleep(0.15)
        raise AudioError("link")
    except AudioError:
        stop()
        raise


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="action", required=True)
    sub.add_parser("status")
    sub.add_parser("stop")
    setup = sub.add_parser("start")
    setup.add_argument("target")
    setup.add_argument("--preset", choices=PRESETS, default="flat")
    setup.add_argument("--gains", nargs=5, type=float, metavar="DB")
    setup.add_argument("--balance", type=float, default=0)
    setup.add_argument("--compress", action="store_true")
    args = parser.parse_args()
    error = ""
    try:
        if args.action == "start":
            start(args.target, args.gains if args.gains is not None else PRESETS[args.preset],
                  args.balance, args.compress)
        elif args.action == "stop":
            stop()
    except AudioError as exc:
        error = str(exc)
    response = status()
    if error:
        response["error"] = error
    print(json.dumps(response, ensure_ascii=False))
    return int(bool(error))


if __name__ == "__main__":
    raise SystemExit(main())
