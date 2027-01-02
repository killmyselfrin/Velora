"""Native audio graph and explicit service-ownership regression checks."""
import importlib.util
import json
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch

script = Path(__file__).resolve().parents[1] / "scripts/audio-engine.py"
spec = importlib.util.spec_from_file_location("audio_engine", script)
engine = importlib.util.module_from_spec(spec)
spec.loader.exec_module(engine)


def node(id, **p):
    return {"id": id, "type": "PipeWire:Interface:Node", "info": {"props": p}}


hardware = node(10, **{"media.class": "Audio/Sink", "object.serial": 42, "node.name": "alsa.fixture",
                       "device.id": 1, "node.description": "Speakers"})
virtual = node(11, **{"media.class": "Audio/Sink", "object.serial": 43, "node.name": "easyeffects_sink"})
sink = node(12, **{"node.name": engine.SINK})
playback = node(13, **{"node.name": engine.PLAYBACK, "target.object": "42"})
def port(port_id, channel):
    return {"id": port_id, "type": "PipeWire:Interface:Port", "info": {"props": {"audio.channel": channel}}}

def link(out_id, in_id, target=10):
    return {"type": "PipeWire:Interface:Link", "info": {
        "output-node-id": 13, "input-node-id": target, "output-port-id": out_id, "input-port-id": in_id}}

stereo = [port(20, "FL"), port(21, "FR"), port(30, "FL"), port(31, "FR"),
          link(20, 30), link(21, 31)]
default = {"type": "PipeWire:Interface:Metadata", "props": {"metadata.name": "default"},
           "metadata": [{"key": "default.audio.sink", "value": {"name": "alsa.fixture"}}]}
auto_default = {"type": default["type"], "props": default["props"],
                "metadata": [{"key": "default.audio.sink", "value": {"name": engine.SINK}}]}
assert engine.targets([hardware, virtual, sink]) == [
    {"serial": "42", "name": "alsa.fixture", "label": "Speakers", "id": 10}]
assert engine.default_name([default]) == "alsa.fixture"
cfg = engine.graph_args("42", [4, 2, 0, -2, 1], 0.5)
assert cfg["capture.props"]["priority.session"] == 0
assert cfg["capture.props"]["node.virtual"]
assert cfg["playback.props"]["target.object"] == "42"
assert all(cfg["playback.props"][key] for key in ("node.dont-fallback", "node.dont-reconnect", "node.dont-move"))
graph = cfg["filter.graph"]
assert len(graph["nodes"]) == 12 and len(graph["links"]) == 10
assert graph["inputs"] == ["l_trim:In 1", "r_trim:In 1"]
assert graph["outputs"] == ["l_band4:Out", "r_band4:Out"]
assert graph["nodes"][0]["control"]["Gain 1"] < graph["nodes"][6]["control"]["Gain 1"] < 1
compressed = engine.graph_args("42", [0] * 5, 0, "/usr/lib/ladspa/sc4_1882.so")["filter.graph"]
assert len(compressed["nodes"]) == 13 and len(compressed["links"]) == 12
assert compressed["outputs"] == ["compress:Left output", "compress:Right output"]
for serial, gain, balance in (("x;rm", [0]*5, 0), ("42", [float("nan")]*5, 0),
                              ("42", [7]*5, 0), ("42", [0]*5, 1.1)):
    try:
        engine.graph_args(serial, gain, balance)
        raise AssertionError("unsafe numeric/target input")
    except engine.AudioError:
        pass
assert engine.linked([hardware, sink, playback] + stereo, 10)
assert not engine.linked([hardware, sink, playback] + stereo, 99)
assert not engine.linked([hardware, sink, playback] + stereo[:-1], 10)
assert not engine.linked([hardware, sink, playback] + stereo + [link(21, 31, 99)], 10)

commands = []
def fixture_run(args):
    commands.append(args)
    return SimpleNamespace(returncode=0, stdout="", stderr="")

initial = [hardware, virtual, default]
ready = initial + [sink, playback] + stereo
with patch.object(engine, "unit_state", return_value=False), patch.object(engine, "dump", side_effect=[initial, ready]), \
     patch.object(engine, "run", side_effect=fixture_run), patch.object(engine.shutil, "which", return_value="/usr/bin/pw-cli"):
    engine.start("42", [0]*5, 0, False)
assert len(commands) == 1
assert commands[0][:3] == ["systemd-run", "--user", "--quiet"]
assert "load-module" in commands[0] and json.loads(commands[0][-1])["capture.props"]["node.name"] == engine.SINK
assert not any("set-default" in arg or "kill" in arg for arg in commands[0])

# Status rechecks the approved object serial and both stereo links, not
# merely whether the process is still alive after hardware disconnect.
with patch.object(engine, "unit_state", return_value=True), patch.object(engine, "dump", return_value=ready), \
     patch.object(engine.shutil, "which", return_value="/usr/bin/pw-cli"):
    assert engine.status()["linked"]
with patch.object(engine, "unit_state", return_value=True), patch.object(engine, "dump", return_value=ready[:-1]), \
     patch.object(engine.shutil, "which", return_value="/usr/bin/pw-cli"):
    state = engine.status()
    assert state["running"] and not state["linked"]

# A new unit is removed if WirePlumber changes default or exposes wrong target.
commands.clear()
with patch.object(engine, "unit_state", side_effect=[False, True]), \
     patch.object(engine, "dump", side_effect=[initial, [hardware, sink, playback, auto_default] + stereo]), \
     patch.object(engine, "run", side_effect=fixture_run), patch.object(engine.shutil, "which", return_value="/usr/bin/pw-cli"):
    try:
        engine.start("42", [0]*5, 0, False)
        raise AssertionError("automatic default change accepted")
    except engine.AudioError as exc:
        assert str(exc) == "default"
assert commands[-1] == ["systemctl", "--user", "stop", engine.UNIT]

# An unrelated service with same name cannot be stopped.
with patch.object(engine, "run", return_value=SimpleNamespace(returncode=0,
        stdout="LoadState=loaded\nTransient=no\nDescription=other\nActiveState=active\n")) as run:
    try:
        engine.stop()
        raise AssertionError("foreign service was accepted")
    except engine.AudioError as exc:
        assert str(exc) == "collision"
    assert run.call_count == 1

with patch.object(engine, "unit_state", return_value=False), patch.object(engine, "dump", return_value=initial), \
     patch.object(engine.shutil, "which", return_value="/usr/bin/pw-cli"), patch.object(engine, "compressor_path", return_value=""):
    try:
        engine.start("43", [0]*5, 0, False)
        raise AssertionError("virtual target accepted")
    except engine.AudioError as exc:
        assert str(exc) == "target"
    try:
        engine.start("42", [0]*5, 0, True)
        raise AssertionError("missing compressor accepted")
    except engine.AudioError as exc:
        assert str(exc) == "compressor"
print("Audio-engine graph, bounded gain, optional compressor, target selection and explicit rollback passed")
