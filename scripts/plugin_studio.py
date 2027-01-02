#!/usr/bin/env python3
"""Optional Hyprland plugin catalogue and explicit terminal actions.

Never initializes hyprpm or changes the compositor from a background probe.
Manager state is read, not edited. All mutations are delegated to the real
hyprpm in a terminal after the local user's explicit confirmation.
"""
from __future__ import annotations

import argparse
import fcntl
import json
import os
from pathlib import Path
import pwd
import re
import shutil
import stat
import subprocess
import sys
import tomllib

# The only URLs and plugin IDs allowed to reach hyprpm. The manifest IDs
# (including case) were checked against the upstream hyprpm.toml files.
CATALOG = (
    {"id": "glass", "name": "HyprGlass", "plugin": "hyprglass", "repo": "HyprGlass",
     "url": "https://github.com/hyprnux/hyprglass", "group": "glass"},
    {"id": "liquid", "name": "Hyprliquid", "plugin": "hyprliquid", "repo": "hyprliquid",
     "url": "https://github.com/zaregototsukai/hyprliquid", "group": "glass"},
    {"id": "shade", "name": "HyprWindowShade", "plugin": "HyprWindowShade", "repo": "HyprWindowShade",
     "url": "https://github.com/ManofJELLO/HyprWindowShade"},
    {"id": "cursor", "name": "Dynamic Cursors", "plugin": "dynamic-cursors", "repo": "dynamic-cursors",
     "url": "https://github.com/VirtCode/hypr-dynamic-cursors"},
    {"id": "overview", "name": "Hyprspace", "plugin": "Hyprspace", "repo": "Hyprspace",
     "url": "https://github.com/KZDKM/Hyprspace"},
    {"id": "chroma", "name": "Hyprchroma", "plugin": "hyprchroma", "repo": "hyprchroma",
     "url": "https://github.com/alexhulbert/Hyprchroma", "guideOnly": True},
)
CATALOG_BY_ID = {entry["id"]: entry for entry in CATALOG}
GLOBAL_ACTIONS = ("update", "reload")
ITEM_ACTIONS = ("add", "enable", "disable", "remove")
MAX_STATE = 256 * 1024
MAX_REPOS = 256


def query_json(argv):
    """Fixed read-only hyprctl probes, without prompts or persistent processes."""
    try:
        result = subprocess.run(argv, stdin=subprocess.DEVNULL, capture_output=True,
                                text=True, timeout=3, check=True)
        return json.loads(result.stdout)
    except (OSError, ValueError, UnicodeError, subprocess.SubprocessError):
        return None


def current_session():
    if not os.environ.get("WAYLAND_DISPLAY") or not os.environ.get("HYPRLAND_INSTANCE_SIGNATURE"):
        return "", None
    if not shutil.which("hyprctl"):
        return "", None
    data = query_json(["hyprctl", "-j", "version"])
    version = data.get("version", "") if isinstance(data, dict) else ""
    if not isinstance(version, str) or not re.fullmatch(r"\d+\.\d+\.\d+(?:[-+][\w.-]{1,30})?", version):
        return "", None
    # Current Hyprland uses "plugins list"; older builds use "plugin list".
    for noun in ("plugins", "plugin"):
        loaded = query_json(["hyprctl", "-j", noun, "list"])
        if isinstance(loaded, list) and all(isinstance(item, dict)
                and isinstance(item.get("name"), str) for item in loaded):
            return version, {item["name"].casefold() for item in loaded}
    return version, None


def supported_cache(version):
    # v0.52+ stores root-managed per-user state under /var/cache/hyprpm.
    # Older revisions used XDG_DATA_HOME; do not guess at their ownership.
    numbers = tuple(map(int, re.match(r"\d+\.\d+\.\d+", version).group().split(".")))
    return (0, 52, 0) <= numbers < (1, 0, 0)


def manager_path():
    return Path("/var/cache/hyprpm") / pwd.getpwuid(os.getuid()).pw_name


def read_manager(path):
    """Return initialization and exact URL/ID state, or fail closed.

    The hyprpm list command can create its state store via sudo when absent.
    Read its state.toml schema instead (verified in 0.52–0.57 and current
    DataState.cpp). A changed/malformed/unreadable schema is not absence.
    """
    try:
        mode = path.lstat().st_mode
    except FileNotFoundError:
        return "setup", []
    if not stat.S_ISDIR(mode):
        raise ValueError("state")
    headers = path / "headersRoot"
    try:
        mode = headers.lstat().st_mode
    except FileNotFoundError:
        return "setup", []
    if not stat.S_ISDIR(mode):
        raise ValueError("headers")
    repos = []
    for child in path.iterdir():
        if child.name == "headersRoot":
            continue
        mode = child.lstat().st_mode
        if stat.S_ISLNK(mode):
            raise ValueError("link")
        if not stat.S_ISDIR(mode):
            continue
        state = child / "state.toml"
        try:
            metadata = state.lstat()
        except FileNotFoundError:
            continue
        if not stat.S_ISREG(metadata.st_mode) or metadata.st_size > MAX_STATE:
            raise ValueError("invalid state")
        fd = os.open(state, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
        with os.fdopen(fd, "rb") as handle:
            if not stat.S_ISREG(os.fstat(handle.fileno()).st_mode):
                raise ValueError("invalid state")
            raw = handle.read(MAX_STATE + 1)
        if len(raw) > MAX_STATE:
            raise ValueError("large state")
        data = tomllib.loads(raw.decode("utf-8"))
        repo = data.pop("repository", None)
        if (not isinstance(repo, dict) or not isinstance(repo.get("name"), str)
                or not isinstance(repo.get("url"), str) or repo["name"] != child.name):
            raise ValueError("repository schema")
        for name, plugin in data.items():
            if (not isinstance(plugin, dict) or type(plugin.get("enabled")) is not bool
                    or type(plugin.get("failed")) is not bool):
                raise ValueError("plugin schema")
        repos.append({"name": repo["name"], "url": repo["url"], "plugins": data})
        if len(repos) > MAX_REPOS:
            raise ValueError("too many plugin repositories")
    return "ready", repos


def normalized_url(value):
    # Only HTTPS GitHub exact repository URLs are accepted as managed. Do not
    # trust a fork with the same manifest name, or an arbitrary remote URL.
    return value.rstrip("/").removesuffix(".git").casefold()


def terminal_argv():
    for name, flag in (("xdg-terminal-exec", []), ("kitty", ["-e"]),
                       ("foot", []), ("alacritty", ["-e"]), ("konsole", ["-e"])):
        exe = shutil.which(name)
        if exe:
            return [exe, *flag]
    return []


def item_status(entry, ready, repos, loaded):
    expected = entry["plugin"]
    # Manager names are case-sensitive; block case-folded ambiguity as well.
    # URL is checked before offering any mutation, not inferred from display text.
    matches = [repo for repo in repos if normalized_url(repo["url"]) == normalized_url(entry["url"])]
    collisions = [repo for repo in repos if repo["name"].casefold() == entry["repo"].casefold()
                  or any(name.casefold() == expected.casefold() for name in repo["plugins"])]
    loaded_here = loaded is not None and expected.casefold() in loaded
    result = {**entry, "state": "unknown", "loaded": "unknown" if loaded is None else
              "yes" if loaded_here else "no", "actions": [], "conflict": False}
    if not ready:
        return result
    if not matches and not collisions:
        result["state"] = "external" if loaded_here else "absent"
        if not loaded_here:
            result["actions"] = ["add"]
    elif len(matches) != 1 or len(collisions) != 1 or matches[0] != collisions[0]:
        result["state"] = "unverified"
    else:
        repo = matches[0]
        if repo["name"] != entry["repo"] or expected not in repo["plugins"]:
            result["state"] = "unverified"
        else:
            plugin = repo["plugins"][expected]
            result["state"] = "failed" if plugin["failed"] else "enabled" if plugin["enabled"] else "disabled"
            if plugin["enabled"]:
                result["actions"].append("disable")
            elif not plugin["failed"] and not loaded_here:
                result["actions"].append("enable")
            # Removal affects a whole repository, not a single plugin. Do not
            # remove multi-plugin repos (e.g. WindowShade includes CustardBars).
            if len(repo["plugins"]) == 1 and not plugin["enabled"] and not loaded_here and loaded is not None:
                result["actions"].append("remove")
    if entry.get("guideOnly"):
        result["actions"] = []
    return result


def snapshot():
    version, loaded = current_session()
    manager = shutil.which("hyprpm")
    terminal = bool(terminal_argv())
    repos = []
    state = "offline" if not version else "missing" if not manager else "unsupported"
    if version and manager and supported_cache(version):
        try:
            state, repos = read_manager(manager_path())
        except (OSError, ValueError, UnicodeError, KeyError):
            state = "unreadable"
    entries = [item_status(entry, state == "ready", repos, loaded) for entry in CATALOG]
    # Do not stack two compositor glass implementations; no auto-disable,
    # even if both already came from outside Valora.
    for entry in entries:
        if entry.get("group") == "glass":
            conflict = loaded is None or any(other["id"] != entry["id"]
                and other.get("group") == "glass"
                and (other["loaded"] == "yes" or other["state"] in ("enabled", "unverified", "external", "failed"))
                for other in entries)
            if conflict:
                entry["actions"] = [action for action in entry["actions"] if action != "enable"]
                entry["conflict"] = True
        if not terminal or loaded is None:
            entry["actions"] = []
    global_actions = []
    if terminal and state in ("setup", "ready"):
        global_actions = ["update"] + (["reload"] if state == "ready" and loaded is not None else [])
    return {"state": state, "version": version, "terminal": terminal,
            "entries": entries, "actions": global_actions, "liveKnown": loaded is not None}


def command_for(action, plugin_id, status):
    if action in GLOBAL_ACTIONS and plugin_id == "" and action in status["actions"]:
        return ["hyprpm", action]
    if action not in ITEM_ACTIONS or plugin_id not in CATALOG_BY_ID:
        raise ValueError("not allowed")
    entry = next(row for row in status["entries"] if row["id"] == plugin_id)
    if action not in entry["actions"]:
        raise ValueError("unavailable")
    known = CATALOG_BY_ID[plugin_id]
    target = known["url"] if action == "add" else known["repo"] if action == "remove" else known["plugin"]
    return ["hyprpm", action, target]


def acquire_lock():
    # A stale UI or double-click must not start competing package operations.
    # Keep a process-lifetime lock only in the user's private runtime folder.
    location = os.environ.get("XDG_RUNTIME_DIR")
    if not location or not os.path.isabs(location):
        raise ValueError("runtime directory unavailable")
    directory = Path(location)
    metadata = directory.stat()
    if not stat.S_ISDIR(metadata.st_mode) or metadata.st_uid != os.getuid() or metadata.st_mode & 0o077:
        raise ValueError("unsafe runtime directory")
    fd = os.open(directory / "valora-hyprpm.lock", os.O_RDWR | os.O_CREAT | os.O_NOFOLLOW, 0o600)
    try:
        metadata = os.fstat(fd)
        if not stat.S_ISREG(metadata.st_mode) or metadata.st_uid != os.getuid() or metadata.st_mode & 0o077:
            raise ValueError("unsafe lock")
        fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
        return fd
    except BaseException:
        os.close(fd)
        raise


def run_terminal(action, plugin_id):
    if os.geteuid() == 0:
        raise ValueError("use hyprpm as your normal desktop user")
    if not sys.stdin.isatty() or not sys.stdout.isatty():
        raise ValueError("an interactive terminal is required")
    command = command_for(action, plugin_id, snapshot())
    print("\nValora Plugin Studio / Студия плагинов\n")
    print("Command / Команда: " + " ".join(command))
    print("Plugins run inside Hyprland and can crash it or access your session.")
    print("Плагины работают внутри Hyprland: возможны сбои и доступ к сеансу.")
    print("hyprpm may ask for administrator authentication; updates/load state may affect other plugins.")
    print("hyprpm может запросить пароль администратора; обновление/загрузка могут затронуть другие плагины.")
    if action == "add":
        print("Review the upstream source before building / Изучите исходники перед сборкой.")
    if input("Type yes to continue / Для продолжения введите yes: ").strip() != "yes":
        print("Cancelled / Отменено.")
        return 0
    lock = acquire_lock()
    try:
        # Recheck after the user's confirmation: changes in another terminal
        # must not turn a previously safe command into an ambiguous mutation.
        command = command_for(action, plugin_id, snapshot())
        executable = shutil.which("hyprpm")
        if not executable:
            raise ValueError("hyprpm missing")
        return subprocess.call([executable, *command[1:]])
    finally:
        os.close(lock)


def launch_terminal(action, plugin_id):
    command_for(action, plugin_id, snapshot())
    terminal = terminal_argv()
    if not terminal:
        raise ValueError("terminal unavailable")
    # The operation is verified again inside the user's terminal. A static
    # argument array carries no shell interpolation and no password.
    subprocess.Popen([*terminal, sys.executable, str(Path(__file__).resolve()),
                      "run", action, plugin_id], stdin=subprocess.DEVNULL,
                     stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                     start_new_session=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("status", "launch", "run"))
    parser.add_argument("action", nargs="?", choices=(*GLOBAL_ACTIONS, *ITEM_ACTIONS))
    parser.add_argument("id", nargs="?", default="")
    args = parser.parse_args()
    if args.mode == "status":
        if args.action or args.id:
            parser.error("status takes no action")
        print(json.dumps(snapshot(), ensure_ascii=False))
        return 0
    if not args.action:
        parser.error("action required")
    try:
        if args.mode == "launch":
            launch_terminal(args.action, args.id)
            return 0
        result = run_terminal(args.action, args.id)
        print("\nExit / Код:", result, " · Refresh Plugin Studio / Обновите студию плагинов.")
        input("Press Enter / Нажмите Enter")
        return result
    except (OSError, ValueError, EOFError) as error:
        if args.mode == "run":
            print("Unavailable / Недоступно:", error)
            if sys.stdin.isatty():
                input("Press Enter / Нажмите Enter")
        return 2
    except KeyboardInterrupt:
        return 130


if __name__ == "__main__":
    sys.exit(main())
