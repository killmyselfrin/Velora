"""Check hyprsunset interop with no display writes. Use the real hyprctl if installed."""
import json
import os
from pathlib import Path
import shutil
import socket
import subprocess
import sys
import tempfile
import threading

ROOT = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory() as home:
    fixture = Path(home)
    ctl = shutil.which("hyprctl")
    env = dict(os.environ, HOME=home, XDG_RUNTIME_DIR=home, PATH=f"{home}:{os.environ['PATH']}",
               WAYLAND_DISPLAY="fixture", HYPRLAND_INSTANCE_SIGNATURE="valora_qa_123")
    for key in ("HYPRLAND_CONFIG", "HYPRLAND_CMD"):
        env.pop(key, None)

    def executable(name, body):
        path = fixture / name
        path.write_text("#!" + sys.executable + "\n" + body)
        path.chmod(0o755)
        return path

    marker = fixture / "launched"
    log = fixture / "requests"
    executable("hyprsunset", """\
import os, sys, time
from pathlib import Path
if sys.argv[1:] == ["--version"]:
    print("hyprsunset v" + os.environ.get("TEST_VERSION", "0.4.0"))
    raise SystemExit(0)
assert sys.argv[1:] == ["--identity"]
time.sleep(0.13)
Path(os.environ["HOME"], "launched").touch()
time.sleep(0.28)
""")
    mock = executable("hyprctl", """\
from pathlib import Path
import os, sys
assert sys.argv[1] == "hyprsunset"
op = " ".join(sys.argv[2:])
home = Path(os.environ["HOME"])
with (home / "requests").open("a") as out:
    print(op, file=out)
if os.environ.get("TEST_COLD") and not (home / "launched").exists():
    raise SystemExit(3)
print({"temperature": "4100", "identity get": "true", "profile": os.environ.get("TEST_PROFILE", "No profile is currently loaded")}.get(op, os.environ.get("TEST_REPLY", "ok")))
""")

    def invoke(*args, expected=0, **extra):
        result = subprocess.run([sys.executable, ROOT / "scripts/display-color.py", *args],
                                env=dict(env, **extra), capture_output=True, text=True, timeout=6)
        assert result.returncode == expected, (args, result.stderr, result.stdout)
        return json.loads(result.stdout) if not expected else {}

    assert not invoke("status", TEST_COLD="1")["running"] and not marker.exists()
    assert not invoke("identity", TEST_COLD="1")["active"] and not marker.exists()
    assert invoke("status", TEST_VERSION="0.3.2")["active"] is None
    assert invoke("status", TEST_VERSION="unknown")["active"] is None
    assert invoke("status", TEST_PROFILE="invalid command")["active"] is None
    assert "identity get" not in log.read_text()
    assert invoke("status")["active"] is False
    assert "identity get" in log.read_text()
    invoke("temperature", "5000", TEST_REPLY="invalid command", expected=1)
    assert not marker.exists()
    before = log.read_text()
    invoke("gamma", "0", expected=1)
    invoke("temperature", "12000", expected=1)
    assert log.read_text() == before
    assert invoke("temperature", "4300", TEST_COLD="1")["active"]
    assert log.read_text().count("temperature 4300") >= 2
    assert invoke("gamma", "70")["gamma"] == 70
    assert not invoke("identity")["active"]
    print("PASS cold start, acknowledgment, missing socket, old daemon and invalid values")

    if ctl:
        # Only the client is real. Bind an isolated endpoint under our private
        # XDG_RUNTIME_DIR instead of interacting with the user's compositor.
        mock.unlink()
        endpoint = fixture / "hypr" / env["HYPRLAND_INSTANCE_SIGNATURE"] / ".hyprsunset.sock"
        endpoint.parent.mkdir(parents=True)
        replies = {"temperature": "4100", "profile": "No profile is currently loaded",
                   "identity get": "false", "temperature 3500": "ok"}
        received = []
        server = socket.socket(socket.AF_UNIX)
        server.bind(str(endpoint))
        server.listen()
        server.settimeout(3)

        def serve():
            for _ in replies:
                try:
                    client, _ = server.accept()
                except TimeoutError:
                    break
                with client:
                    request = client.recv(1024).decode().strip().rstrip("\0")
                    received.append(request)
                    client.sendall(replies.get(request, "invalid command").encode())

        listener = threading.Thread(target=serve, daemon=True)
        listener.start()
        assert invoke("status")["active"] is True, received
        assert invoke("temperature", "3500")["active"]
        listener.join(4)
        server.close()
        assert received == list(replies), received
        print("PASS real hyprctl against isolated socket fixture")
