"""Send one acknowledged color request to the current Hyprland session."""

import argparse
import json
import os
import re
import subprocess
import sys
import time


def request(*args):
    result = subprocess.run(["hyprctl", "hyprsunset", *args], text=True, capture_output=True,
                            timeout=1.5, check=False)
    return result.returncode, result.stdout.strip()


def supports_identity_query():
    # Before v0.4.0, *every* command beginning with "identity" clears the
    # temperature. Never send "identity get" if the version is unknown.
    version = subprocess.run(["hyprsunset", "--version"], text=True, capture_output=True,
                             timeout=1.5, check=False)
    match = re.search(r"hyprsunset v?(\d+)\.(\d+)", version.stdout + version.stderr, re.IGNORECASE)
    if version.returncode or not match or tuple(map(int, match.groups())) < (0, 4):
        return False
    # The binary may have been upgraded while an older daemon kept running.
    # Check that the *running* server understands the read-only v0.4 protocol.
    code, profile = request("profile")
    return code == 0 and (profile.startswith("Time: ") or profile == "No profile is currently loaded")


def read_state():
    code, kelvin = request("temperature")
    if code == 3:
        return {"active": False, "running": False}
    if code or not kelvin.isdecimal() or not 1000 <= int(kelvin) <= 20000:
        raise ValueError("No valid temperature from hyprsunset")
    result = {"running": True, "temperature": int(kelvin), "active": None}
    if supports_identity_query():
        code, identity = request("identity", "get")
        if not code and identity in ("true", "false"):
            result["active"] = identity == "false"
    return result


def apply(command, value):
    args = [command]
    if command != "identity":
        low, high = (25, 100) if command == "gamma" else (1000, 10000)
        if value is None or value < low or value > high:
            raise ValueError("Display value is outside the supported range")
        args.append(str(value))
    elif value is not None:
        raise ValueError("No value expected for identity")

    code, reply = request(*args)
    if code == 3:
        if command == "identity":
            return {"active": False, "running": False}
        # Only a missing IPC endpoint may start a daemon. A failed operation
        # on an existing socket, or a read-only probe, must not start another.
        if not os.environ.get("HYPRLAND_INSTANCE_SIGNATURE") or not os.environ.get("WAYLAND_DISPLAY"):
            raise ValueError("No active Hyprland session")
        process = subprocess.Popen(["hyprsunset", "--identity"], stdin=subprocess.DEVNULL,
                                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                                   start_new_session=True)
        for delay in (0.06, 0.12, 0.2, 0.32, 0.5):
            time.sleep(delay)
            code, reply = request(*args)
            if code != 3 or process.poll() is not None:
                break
    if code or reply.lower() != "ok":
        raise ValueError("Hyprsunset did not acknowledge the request")
    if command == "gamma":
        return {"gamma": value}
    return {"running": True, "active": command != "identity", "temperature": value}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("status", "temperature", "identity", "gamma"))
    parser.add_argument("value", type=int, nargs="?")
    args = parser.parse_args()
    try:
        result = read_state() if args.command == "status" else apply(args.command, args.value)
        print(json.dumps(result))
        return 0
    except (OSError, ValueError, subprocess.TimeoutExpired) as error:
        print(f"Valora: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
