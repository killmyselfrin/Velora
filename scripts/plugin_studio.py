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


# Official release mappings from VirtCode/hypr-dynamic-cursors' hyprpm.toml
# at 28228961a9919a18931b5707ab63f75652948cf0. Each referenced plugin README
# was checked for mode/shake.enabled/shake.limit and supported config syntax.
# hyprpm's stored hash does NOT identify the built pin after an update; do
# not infer a plugin binary revision from it. Check a clean exact compositor
# commit, normal pin selection, and the actual live option schema instead.
CURSOR_PINS = {
    # Release: (compositor commit, plugin documentation revision, formats).
    "0.52.0": ("f56ec180d3a03a5aa978391249ff8f40f949fb73", "8c1679b87c54e97145cae83e622956d720e88bef", ("hyprlang",)),
    "0.52.1": ("967c3c7404d4fa00234e29c70df3e263386d2597", "8c1679b87c54e97145cae83e622956d720e88bef", ("hyprlang",)),
    "0.52.2": ("386376400119dd46a767c9f8c8791fd22c7b6e61", "8c1679b87c54e97145cae83e622956d720e88bef", ("hyprlang",)),
    "0.53.0": ("ea444c35bb23b6e34505ab6753e069de7801cc25", "7e9b7bc9fbcbb2f7f8985ec1f435b43021609639", ("hyprlang",)),
    "0.53.1": ("ab1d80f3d6aebd57a0971b53a1993b1c1dfe0b09", "7e9b7bc9fbcbb2f7f8985ec1f435b43021609639", ("hyprlang",)),
    "0.53.2": ("39f3feddbee4a66be9608ed1eb7e73878d596b50", "7e9b7bc9fbcbb2f7f8985ec1f435b43021609639", ("hyprlang",)),
    "0.53.3": ("dd220efe7b1e292415bd0ea7161f63df9c95bfd3", "7e9b7bc9fbcbb2f7f8985ec1f435b43021609639", ("hyprlang",)),
    "0.54.0": ("0002f148c9a4fe421a9d33c0faa5528cdc411e62", "57e14edd0ae265b01828e466e287e96eb1e84dd3", ("hyprlang",)),
    "0.54.1": ("4b07770b9ef1cceb2e6f56d33538aaffb9186b9c", "57e14edd0ae265b01828e466e287e96eb1e84dd3", ("hyprlang",)),
    "0.54.2": ("59f9f2688ac508a0584d1462151195a6c4992f99", "57e14edd0ae265b01828e466e287e96eb1e84dd3", ("hyprlang",)),
    "0.54.3": ("521ece463c4a9d3d128670688a34756805a4328f", "57e14edd0ae265b01828e466e287e96eb1e84dd3", ("hyprlang",)),
    # 0.55.0's upstream README explicitly says Lua is NOT supported.
    "0.55.0": ("af923e30d1d24f1f4a4f5cb8308065173c1d9539", "d195ab3ce94b0c983e04569a613361bff72be3d7", ("hyprlang",)),
    "0.55.1": ("a47147bc095e5b3be3eb8bd04f0ac242b968cd4d", "da447486c84e0be81f2cdd208af1ef92469f0a88", ("hyprlang", "lua")),
    "0.55.2": ("39d7e209c79d451efab1b21151d5938289da838d", "da447486c84e0be81f2cdd208af1ef92469f0a88", ("hyprlang", "lua")),
    "0.55.3": ("fe5fe79a29ac3adaf3e75560b2f4b7a6d58b31c9", "da447486c84e0be81f2cdd208af1ef92469f0a88", ("hyprlang", "lua")),
    "0.55.4": ("a0136d8c04687bb36eb8a28eb9d1ff92aea99704", "da447486c84e0be81f2cdd208af1ef92469f0a88", ("hyprlang", "lua")),
    "0.56.0": ("36b2e0cfe0c6094dbc47bd42a437431315bb3087", "f5ba36c7622098b53bf62ddb8ddf03b914abbdf8", ("hyprlang", "lua")),
    "0.56.1": ("5c9377c15f85c50648f35ca5a213754f95b93ca0", "f5ba36c7622098b53bf62ddb8ddf03b914abbdf8", ("hyprlang", "lua")),
    "0.56.2": ("efb50993780079460b0cbed1363e2166a2de1d9f", "5a224284872208b5324759d535d65061043725de", ("hyprlang", "lua")),
    "0.57.0": ("0aa6745f705f2c4b0a5004eb019ef76e5bbdb426", "244cf683175f43c4144c8131972b810deaa7b977", ("lua",)),
    "0.57.1": ("acc1aa0bfd4bd575dcb0f76c35ccf12b660a1ab9", "244cf683175f43c4144c8131972b810deaa7b977", ("lua",)),
    "0.57.2": ("11cbc6c577b84ffb1edf4df3fc5b6128c3ae6947", "244cf683175f43c4144c8131972b810deaa7b977", ("lua",)),
}
CURSOR_MODES = ("tilt", "rotate", "stretch", "none")

# HyprGlass v1.1.1 / v1.3.0's exact pinned READMEs and PluginConfig.{hpp,cpp}
# were inspected. The reviewed manifest b4a302e3714c73e8d0ac78df61775708cfe47a17
# has no pin for Hyprland 0.57.1; do not assume an adjacent release is safe.
# Other releases remain guide-only until the specific preset API is reviewed.
GLASS_PINS = {
    "0.57.0": ("0aa6745f705f2c4b0a5004eb019ef76e5bbdb426", "03a57c4451b4abee38feda2ffb725f55ecc0f2fd", ("lua",)),
    "0.57.2": ("11cbc6c577b84ffb1edf4df3fc5b6128c3ae6947", "11c0dd6a3f8ce7ecfb22471a67931244b24ce367", ("lua",)),
}
GLASS_NUMERIC_OPTIONS = ("glass_opacity", "blur_strength", "refraction_strength",
                         "noise_strength", "self_sample")


def glass_options():
    # Upstream registers these exact colon-separated config names even with
    # the Lua preset API. Only observe their types; never use hyprctl eval.
    for field in GLASS_NUMERIC_OPTIONS + ("xray",):
        name = "plugin:hyprglass:" + field
        probe = query_json(["hyprctl", "-j", "getoption", name], timeout=0.6)
        if not isinstance(probe, dict) or probe.get("option") != name:
            return False
        if field == "xray":
            if not (type(probe.get("int")) is int and probe["int"] in (0, 1)):
                return False
        elif (type(probe.get("float")) not in (int, float)
              or not -1e9 <= probe["float"] <= 1e9):
            return False
    return True


def documented_pin(entry, repos, version, commit, pins):
    """Match the exact documented pin and normal manager configuration."""
    pin = pins.get(version)
    if (entry["state"] != "enabled" or entry["loaded"] != "yes"
            or entry.get("conflict") or not pin or commit != pin[0]):
        return None
    repo = next((r for r in repos if normalized_url(r["url"]) == normalized_url(entry["url"])), None)
    if not repo or repo.get("rev") != "":
        return None
    return pin


def glass_draft(entry, repos, version, commit):
    entry["draftFormats"] = []
    entry["draftSource"] = ""
    pin = documented_pin(entry, repos, version, commit, GLASS_PINS)
    if pin and glass_options():
        _, revision, formats = pin
        entry["draftFormats"] = list(formats)
        entry["draftSource"] = entry["url"] + "/blob/" + revision + "/README.md#configuration"


def cursor_options(config_format):
    """Observe types for all three documented options, not contents of files."""
    prefix, sep = ("plugin.dynamic_cursors", ".") if config_format == "lua" else ("plugin:dynamic-cursors", ":")
    expected = ((sep + "mode", "str"), (sep + "shake" + sep + "enabled", "bool"),
                (sep + "shake" + sep + "limit", "float"))
    for suffix, kind in expected:
        name = prefix + suffix
        probe = query_json(["hyprctl", "-j", "getoption", name], timeout=0.6)
        if not isinstance(probe, dict) or probe.get("option") != name:
            return False
        if kind == "str" and probe.get("str") not in CURSOR_MODES:
            return False
        if kind == "bool" and not (type(probe.get("bool")) is bool
                                   or type(probe.get("int")) is int and probe["int"] in (0, 1)):
            return False
        if kind == "float" and (type(probe.get("float")) not in (int, float)
                                or not -1e9 <= probe["float"] <= 1e9):
            return False
    return True


def cursor_draft(entry, repos, version, commit):
    """Offer copy-only snippets only for the documented, observed schema.

    The manager has no trustworthy loaded binary revision signal. A source
    link describes the documented pin; the live option check provides
    independent evidence for syntax eligibility, not ABI certification.
    """
    entry["draftFormats"] = []
    entry["draftSource"] = ""
    pin = documented_pin(entry, repos, version, commit, CURSOR_PINS)
    if not pin:
        return
    _, revision, formats = pin
    entry["draftFormats"] = [language for language in formats if cursor_options(language)]
    if entry["draftFormats"]:
        entry["draftSource"] = entry["url"] + "/blob/" + revision + "/README.md#configuration"


def query_json(argv, timeout=3):
    """Fixed read-only hyprctl probes, without prompts or persistent processes."""
    try:
        result = subprocess.run(argv, stdin=subprocess.DEVNULL, capture_output=True,
                                text=True, timeout=timeout, check=True)
        return json.loads(result.stdout)
    except (OSError, ValueError, UnicodeError, subprocess.SubprocessError):
        return None


def current_session():
    if not os.environ.get("WAYLAND_DISPLAY") or not os.environ.get("HYPRLAND_INSTANCE_SIGNATURE"):
        return "", "", None
    if not shutil.which("hyprctl"):
        return "", "", None
    data = query_json(["hyprctl", "-j", "version"])
    version = data.get("version", "") if isinstance(data, dict) else ""
    if not isinstance(version, str) or not re.fullmatch(r"\d+\.\d+\.\d+(?:[-+][\w.-]{1,30})?", version):
        return "", "", None
    commit = data.get("commit", "")
    if (data.get("dirty") is not False or not isinstance(commit, str)
            or not re.fullmatch(r"[a-f0-9]{40}", commit)):
        commit = ""
    # Current Hyprland uses "plugins list"; older builds use "plugin list".
    for noun in ("plugins", "plugin"):
        loaded = query_json(["hyprctl", "-j", noun, "list"])
        if isinstance(loaded, list) and all(isinstance(item, dict)
                and isinstance(item.get("name"), str) for item in loaded):
            return version, commit, {item["name"].casefold() for item in loaded}
    return version, commit, None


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
        repos.append({"name": repo["name"], "url": repo["url"], "rev": repo.get("rev"), "plugins": data})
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


def snapshot(with_draft=True):
    version, commit, loaded = current_session()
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
    if with_draft:
        cursor = next(entry for entry in entries if entry["id"] == "cursor")
        cursor_draft(cursor, repos, version, commit)
        glass = next(entry for entry in entries if entry["id"] == "glass")
        glass_draft(glass, repos, version, commit)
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
    command = command_for(action, plugin_id, snapshot(False))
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
        command = command_for(action, plugin_id, snapshot(False))
        executable = shutil.which("hyprpm")
        if not executable:
            raise ValueError("hyprpm missing")
        return subprocess.call([executable, *command[1:]])
    finally:
        os.close(lock)


def launch_terminal(action, plugin_id):
    command_for(action, plugin_id, snapshot(False))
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
