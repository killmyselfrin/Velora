#!/usr/bin/env python3
"""Exercise normalized IPC contracts and the installed CLI entry with fake CLIs."""

import importlib.util
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("compositor_probe", ROOT / "scripts/compositor_probe.py")
probe = importlib.util.module_from_spec(spec)
spec.loader.exec_module(probe)

FIXTURES = {
    "hyprland": [
        [{"name": "DP-1", "width": 2560, "height": 1440, "x": -1152, "y": 0, "scale": 1.25,
          "focused": True, "transform": 1, "activeWorkspace": {"id": 4, "name": "private workspace"},
          "description": "private EDID", "serial": "private serial"},
         {"name": "HDMI-A-1", "disabled": True}]],
    "sway": [
        [{"name": "DP-1", "active": True, "scale": 1.25, "rect": {"x": -1152, "y": 0, "width": 1152, "height": 2048},
          "serial": "private serial"}, {"name": "HDMI-A-1", "active": False}],
        [{"output": "DP-1", "num": 4, "visible": True, "focused": True, "name": "private workspace"}]],
    "niri": [
        {"DP-1": {"name": "DP-1", "logical": {"x": -1152, "y": 0, "width": 1152, "height": 2048, "scale": 1.25},
                  "serial": "private serial"}, "HDMI-A-1": {"logical": None}},
        [{"id": 4, "name": "private workspace", "output": "DP-1", "is_active": True, "is_focused": True}]],
}
EXPECTED = {"name": "DP-1", "logical": {"x": -1152, "y": 0, "width": 1152, "height": 2048}, "scale": 1.25,
            "focused": True, "workspace_id": 4}


def marker(backend):
    return {"WAYLAND_DISPLAY": "wayland-fixture", probe.SESSION_MARKERS[backend]: "fixture"}


class ProbeTests(unittest.TestCase):
    def test_equivalent_geometry_and_redaction(self):
        for backend, replies in FIXTURES.items():
            with self.subTest(backend=backend):
                sequence = iter(replies)
                called = []
                def run(command):
                    called.append(command)
                    return next(sequence)
                report, status = probe.probe(marker(backend), run)
                self.assertEqual(status, 0)
                self.assertEqual(report["outputs"], [EXPECTED])
                self.assertEqual(report["shell_target"], backend == "hyprland")
                self.assertEqual(tuple(called), probe.COMMANDS[backend])
                self.assertNotIn("private", json.dumps(report))

    def test_unknown_ambiguous_stale_environment_does_not_invoke(self):
        def fail(_):
            self.fail("Unexpected IPC invocation")
        for env, expected in [({}, "none"), ({"HYPRLAND_INSTANCE_SIGNATURE":"stale"}, "none"),
                              ({"WAYLAND_DISPLAY":"wl", "XDG_CURRENT_DESKTOP":"Hyprland"}, "unknown"),
                              ({**marker("niri"), **marker("sway")}, "ambiguous")]:
            report, status = probe.probe(env, fail)
            self.assertEqual((report["backend"], status, report["ipc_available"]), (expected, 2, False))

    def test_invalid_json_and_nonzero(self):
        with patch.object(probe.subprocess, "run", return_value=subprocess.CompletedProcess([], 0, b"bad-json", b"private")):
            with self.assertRaises(probe.ProbeError):
                probe.invoke(("hyprctl",))
        with patch.object(probe.subprocess, "run", side_effect=subprocess.TimeoutExpired([], 3)):
            with self.assertRaisesRegex(probe.ProbeError, "IPC query failed"):
                probe.invoke(("swaymsg",))
        with patch.object(probe.subprocess, "run", side_effect=FileNotFoundError()):
            with self.assertRaisesRegex(probe.ProbeError, "CLI unavailable"):
                probe.invoke(("niri",))
        for reply in [{}, ["bad"], [{"name":"DP-1\nsecret"}], [{"name":"DP-1"}, {"name":"DP-1"}]]:
            report, status = probe.probe(marker("hyprland"), lambda _: reply)
            self.assertEqual(status, 1)
            self.assertEqual(report["outputs"], [])

    def test_unknown_focus_and_named_workspace(self):
        replies = iter([[{"name":"DP-1", "active": True, "rect": {}}],
                        [{"output":"DP-1", "visible":True, "num":-1, "name":"secret"}]])
        report, status = probe.probe(marker("sway"), lambda _: next(replies))
        self.assertEqual(status, 0)
        self.assertIsNone(report["outputs"][0]["workspace_id"])
        self.assertIsNone(report["outputs"][0]["focused"])
        self.assertIsNone(report["outputs"][0]["logical"])

    def test_cli_uses_only_read_commands(self):
        with tempfile.TemporaryDirectory() as tmp:
            temp = Path(tmp)
            for backend, replies in FIXTURES.items():
                executable = temp / probe.COMMANDS[backend][0][0]
                commands = {" ".join(c[1:]): json.dumps(r) for c, r in zip(probe.COMMANDS[backend], replies)}
                executable.write_text("#!/usr/bin/env python3\nimport sys\nreplies = " + repr(commands) + "\nprint(replies[' '.join(sys.argv[1:])])\n")
                executable.chmod(0o700)
                env = {**os.environ, **marker(backend), "PATH": f"{tmp}:{os.environ['PATH']}",
                       "VALORA_RUNTIME": str(ROOT)}
                for name, value in probe.SESSION_MARKERS.items():
                    if name != backend:
                        env.pop(value, None)
                result = subprocess.run(["bash", str(ROOT / "scripts/valora"), "doctor", "compositor", "--json"],
                                        env=env, capture_output=True, check=True, text=True, timeout=10)
                actual = json.loads(result.stdout)
                self.assertEqual(actual["outputs"], [EXPECTED])
                self.assertEqual(actual["backend"], backend)
                self.assertFalse(actual["shell_target"] and backend != "hyprland")


if __name__ == "__main__":
    unittest.main()
