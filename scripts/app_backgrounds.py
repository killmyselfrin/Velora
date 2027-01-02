#!/usr/bin/env python3
"""Edit only a terminal's native background setting, on an explicit UI action.

Keep the previous value in place (or commented, for TOML), inside the same file.
No shell commands, compositor rules, window titles, secrets or external backups.
"""
from __future__ import annotations

import argparse
import os
from pathlib import Path
import re
import stat
import tempfile
import tomllib

START = "# Valora background v1"
END = "# End Valora background"
LIMIT = 2 * 1024 * 1024
ADAPTERS = ("kitty", "foot", "ghostty", "alacritty", "rio", "wezterm")


class Conflict(ValueError):
    """Refuse ambiguous config layouts, edited markers and unexpected files."""


def locations(app: str) -> list[Path]:
    home = Path.home()
    base = Path(os.environ.get("XDG_CONFIG_HOME") or home / ".config")
    if not base.is_absolute() or base == Path("/") or ".." in base.parts:
        raise Conflict()
    # Custom environment overrides can point at an arbitrary file. Never
    # follow them from the generic app picker.
    if app == "rio" and os.environ.get("RIO_CONFIG_HOME"):
        raise Conflict()
    if app == "wezterm" and os.environ.get("WEZTERM_CONFIG_FILE"):
        raise Conflict()
    paths = {
        "kitty": [base / "kitty/kitty.conf"],
        "foot": [base / "foot/foot.ini"],
        "ghostty": [base / "ghostty/config.ghostty", base / "ghostty/config"],
        "alacritty": [base / "alacritty/alacritty.toml", base / "alacritty.toml",
                      home / ".config/alacritty/alacritty.toml", home / ".alacritty.toml"],
        "rio": [base / "rio/config.toml"],
        "wezterm": [base / "wezterm/wezterm.lua", home / ".config/wezterm/wezterm.lua",
                    home / ".wezterm.lua"],
    }
    if app not in paths:
        raise Conflict()
    return list(dict.fromkeys(paths[app]))


def toml_setting(text: str, alpha: str) -> tuple[int, str, str]:
    """Return insertion offset, line to replace and new setting for ordinary TOML."""
    doc = tomllib.loads(text)
    window = doc.get("window", {})
    if not isinstance(window, dict):
        raise Conflict()
    section = False
    offset = 0
    insertion = None
    for line in text.splitlines(keepends=True):
        if line.lstrip().startswith("["):
            section = bool(re.fullmatch(r"\s*\[window\]\s*(?:#.*)?\s*", line))
            if section:
                insertion = offset + len(line)
        if section and re.match(r"\s*opacity\s*=", line):
            return offset, line, "opacity = " + alpha
        if not section and re.match(r"\s*window\s*\.\s*opacity\s*=", line) and "opacity" in window:
            return offset, line, "window.opacity = " + alpha
        offset += len(line)
    if "opacity" in window:
        raise Conflict()
    if insertion is not None:
        return insertion, "", "opacity = " + alpha
    return len(text), "", "[window]\nopacity = " + alpha


def lua_setting(text: str, alpha: str) -> tuple[int, str, str]:
    """Recognize simple declarative WezTerm files, never run Lua.

    Accept a direct return table or the documented local config builder
    with literal scalar assignments. Refuse functions, nested tables,
    computed values, multiline strings/comments and duplicate keys.
    """
    lines = text.splitlines(keepends=True)
    records = []
    offset = 0
    for line in lines:
        raw = line.rstrip("\r\n")
        stripped = raw.strip()
        if re.match(r"--\[=*\[", stripped):
            raise Conflict()
        if stripped and not stripped.startswith("--"):
            records.append((offset, line, stripped))
        offset += len(line)
    if not records:
        return len(text), "", "return {\n    window_background_opacity = " + alpha + ",\n}"

    comment = r"\s*(?:--(?!\[=*\[).*)?"
    scalar = r"""(?:[-+]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][-+]?\d+)?|true|false|'[^'\\]*'|"[^"\\]*")"""
    key = r"([A-Za-z_][A-Za-z0-9_]*)"
    reserved = {"and", "break", "do", "else", "elseif", "end", "false", "for", "function",
                "goto", "if", "in", "local", "nil", "not", "or", "repeat", "return",
                "then", "true", "until", "while"}
    if len(records) == 1 and re.fullmatch(r"return\s*\{\s*\}" + comment, records[0][2]):
        return records[0][0], records[0][1], "return {\n    window_background_opacity = " + alpha + ",\n}"
    direct = bool(re.fullmatch(r"return\s*\{" + comment, records[0][2]))
    if direct:
        if not re.fullmatch(r"\}" + comment, records[-1][2]):
            raise Conflict()
        body = records[1:-1]
        pattern = re.compile(key + r"\s*=\s*" + scalar + r"\s*(,)?" + comment)
        setting = "    window_background_opacity = " + alpha + ","
    else:
        start = 0
        if re.fullmatch(r"""local\s+wezterm\s*=\s*require\s+(?:'wezterm'|"wezterm")""" + comment,
                        records[0][2]):
            start = 1
        if len(records) < start + 2:
            raise Conflict()
        if not re.fullmatch(r"local\s+config\s*=\s*(?:\{\s*\}|wezterm\.config_builder\(\))" + comment,
                            records[start][2]):
            raise Conflict()
        if "wezterm.config_builder" in records[start][2] and start == 0:
            raise Conflict()
        if not re.fullmatch(r"return\s+config" + comment, records[-1][2]):
            raise Conflict()
        body = records[start + 1:-1]
        pattern = re.compile(r"config\." + key + r"\s*=\s*" + scalar + comment)
        setting = "config.window_background_opacity = " + alpha
    seen = set()
    target = None
    for index, (pos, line, stripped) in enumerate(body):
        match = pattern.fullmatch(stripped)
        if not match or match[1] in seen or match[1] in reserved:
            raise Conflict()
        seen.add(match[1])
        if match[1] == "window_background_opacity":
            target = (pos, line, setting)
        # In a Lua return table, all but the last field need a separator.
        # Inserting after a last unseparated field would produce invalid Lua.
        if direct and index < len(body) - 1 and match[2] is None:
            raise Conflict()
    if target:
        return target
    if direct:
        # Insert first, retaining even an existing last field without comma.
        return records[0][0] + len(records[0][1]), "", setting
    return records[-1][0], "", setting


def markers(app: str) -> tuple[str, str, str]:
    if app == "wezterm":
        return "--" + START[1:], "--" + END[1:], "--"
    return START, END, "#"

def render(app: str, original: str, percent: int, created: bool) -> str:
    if type(percent) is not int or not 0 <= percent <= 100:
        raise Conflict()
    alpha = f"{(100 - percent) / 100:.2f}"
    offset, previous = len(original), ""
    if app in ("alacritty", "rio"):
        if app == "rio":
            parsed = tomllib.loads(original)
            if any(key in parsed for key in ("window-opacity", "window_opacity")):
                raise Conflict()
        offset, previous, setting = toml_setting(original, alpha)
    elif app == "wezterm":
        offset, previous, setting = lua_setting(original, alpha)
    elif app == "kitty":
        setting = f"background_opacity {alpha}"
    elif app == "ghostty":
        setting = f"background-opacity = {alpha}"
    elif app == "foot":
        setting = f"[colors-dark]\nalpha={alpha}\n[colors-light]\nalpha={alpha}"
    else:
        raise Conflict()

    newline = "\r\n" if "\r\n" in original else "\n"
    separate = bool(offset and original[offset - 1] != "\n")
    start_marker, end_marker, prefix = markers(app)
    lines = [f"{start_marker} {app} {percent} {int(created)} {int(separate)}"]
    if previous:
        lines.append(prefix + " Previous " + str(int(previous.endswith("\n"))) + " " + previous.rstrip("\r\n"))
    lines.extend([*setting.splitlines(), end_marker, ""])
    block = newline * separate + newline.join(lines)
    result = original[:offset] + block + original[offset + len(previous):]
    if app in ("alacritty", "rio"):
        # Reject ambiguous dotted/inline tables, multiline strings, etc.
        # Parsing both documents prevents changing a key in the wrong table.
        expected = tomllib.loads(original)
        expected.setdefault("window", {})["opacity"] = float(alpha)
        if tomllib.loads(result) != expected:
            raise Conflict()
    return result


def unwrap(app: str, text: str) -> tuple[str, bool]:
    start_marker, end_marker, prefix = markers(app)
    if text.count(start_marker) != 1 or text.count(end_marker) != 1:
        raise Conflict()
    match = re.search(rf"^{re.escape(start_marker)} {app} (100|\d{{1,2}}) ([01]) ([01])(\r?\n)"
                      rf"(?:{re.escape(prefix)} Previous ([01]) ([^\r\n]*)\r?\n)?.*?^{re.escape(end_marker)}\r?\n", text, re.M | re.S)
    if not match:
        raise Conflict()
    percent, created, separate, newline, trailing, previous = match.groups()
    start = match.start() - len(newline) * int(separate)
    if start < 0:
        raise Conflict()
    old = (previous or "") + (newline if trailing == "1" else "")
    original = text[:start] + old + text[match.end():]
    # Do not silently overwrite an edit to the managed block. A newly
    # created config that gained user settings must survive rule removal.
    if render(app, original, int(percent), created == "1") != text:
        raise Conflict()
    return original, created == "1" and not original


def check_path(path: Path):
    if path.is_symlink() or any(parent.is_symlink() for parent in path.parents):
        raise Conflict()
    try:
        info = path.lstat()
    except FileNotFoundError:
        return None
    if not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid() or info.st_nlink != 1 or info.st_size > LIMIT:
        raise Conflict()
    return info


def change(app: str, percent: int | None, *, dry_run=False) -> Path | None:
    paths = locations(app)
    existing = [p for p in paths if p.exists() or p.is_symlink()]
    # Do not edit an ambiguous configuration or restore a lower-priority
    # file while the application is reading another.
    if app == "wezterm" and len(existing) > 1:
        raise Conflict()
    path = existing[0] if existing else paths[0]
    before = check_path(path)
    text = path.read_bytes().decode("utf-8") if before else ""
    if "\x00" in text:
        raise Conflict()
    original, created = text, before is None
    start_marker, end_marker, _ = markers(app)
    if start_marker in text or end_marker in text:
        original, created = unwrap(app, text)
    elif percent is None:
        return None
    result = original if percent is None else render(app, original, percent, created)
    if text == result:
        return None
    if dry_run:
        return path

    def unchanged():
        current = check_path(path)
        # Reading the original may change atime. Only compare file identity
        # and metadata that reflect a write or a replaced file.
        def revision(info):
            return info and (info.st_dev, info.st_ino, info.st_size, info.st_mtime_ns, info.st_ctime_ns)
        if revision(current) != revision(before):
            raise Conflict()

    if percent is None and created and not result:
        unchanged()
        path.unlink()
    else:
        path.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
        with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as handle:
            tmp = Path(handle.name)
            try:
                handle.write(result.encode("utf-8"))
                handle.flush()
                if before:
                    os.fchmod(handle.fileno(), before.st_mode & 0o777)
                unchanged()
                tmp.replace(path)
            finally:
                tmp.unlink(missing_ok=True)
    return path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("app", choices=ADAPTERS)
    parser.add_argument("value", help="0–100 percent transparency, or remove")
    args = parser.parse_args()
    try:
        change(args.app, None if args.value == "remove" else int(args.value))
    except ValueError:
        return 2
    except OSError:
        return 3
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
