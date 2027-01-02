"""Round-trip native background settings without compositor changes or data loss."""
import os
from pathlib import Path
import runpy
import subprocess
import sys
import tempfile
import tomllib
from unittest.mock import patch

SCRIPT = Path(__file__).resolve().parents[1] / "scripts/app_backgrounds.py"
api = runpy.run_path(str(SCRIPT))
change, locations, conflict = (api[k] for k in ("change", "locations", "Conflict"))


def refuse(action, *args):
    try:
        action(*args)
    except (ValueError, OSError):
        return
    raise AssertionError(f"unsafe change accepted: {args}")


with tempfile.TemporaryDirectory() as temp, patch.dict(os.environ, {"HOME": temp, "XDG_CONFIG_HOME": temp + "/.config"}):
    base = Path(temp) / ".config"
    for adapter, key, samples in [
        ("kitty", "background_opacity 0.57", ["", "# my profile", "background_opacity 0.54\n# 彩色\n"]),
        ("ghostty", "background-opacity = 0.57", ["font-size = 13\n", "background-opacity = 0.5\r\n"]),
        ("foot", "alpha=0.57", ["[colors-dark]\nalpha=1.0\n", "[main]\ninitial-color-theme=light"]),
        ("rio", "opacity = 0.57", [
            "[window]\nopacity = 0.72 # previous\n[fonts]\nsize=13\n",
            'theme="my-theme"\n', "[window]\r\nopacity=0.61\r\n"
        ]),
        ("wezterm", "window_background_opacity = 0.57", [
            "-- local config\n", "return {} -- empty\n",
            'return {\n  font_size = 12,\n  color_scheme = "Custom"\n}\n',
            "return {\n  window_background_opacity = 0.8, -- mine\n  font_size = 12\n}",
            "local wezterm = require 'wezterm'\nlocal config = wezterm.config_builder()\nconfig.font_size = 12\nreturn config\n",
            "local config = {}\r\nconfig.window_background_opacity = 0.6\r\nreturn config"
        ]),
        ("alacritty", "opacity = 0.57", [
            "[window]\nopacity = 0.73 # mine\n[font]\nsize=13\n", "[window]\nopacity=0.4",
            "[window]\r\n    opacity = 0.5\r\n[font]\r\nsize = 13\r\n", "# config\n",
            "window.opacity = 0.42\n[colors]\n", "[window]", "[window] # test\npadding={x=12,y=12}\n",
            '[[keyboard.bindings]]\nkey="T"\n', "[window.padding]\nx=10\ny=12\n"
        ]),
    ]:
        path = locations(adapter)[0]
        assert change(adapter, 16, dry_run=True) == path and not path.exists()
        assert change(adapter, 16) == path and path.stat().st_mode & 0o777 == 0o600
        change(adapter, 0)
        assert "1.00" in path.read_text()
        assert change(adapter, None, dry_run=True) == path and path.exists()
        assert change(adapter, None) == path and not path.exists()
        assert change(adapter, None) is None
        for original in samples:
            path.write_bytes(original.encode())
            path.chmod(0o640)
            assert change(adapter, 70) == path and "0.30" in path.read_text()
            assert change(adapter, 100) == path and "0.00" in path.read_text()
            assert change(adapter, None) == path and path.read_bytes() == original.encode()
            assert change(adapter, 43) == path
            text = path.read_text()
            assert path.stat().st_mode & 0o777 == 0o640 and key in text
            start, end, _ = api["markers"](adapter)
            assert text.count(start) == text.count(end) == 1
            if adapter in ("alacritty", "rio"):
                assert tomllib.loads(text)["window"]["opacity"] == 0.57
            if adapter == "foot":
                assert text.count(key) == 2
            before = path.stat()
            assert change(adapter, 43) is None and path.stat() == before
            assert change(adapter, None) == path and path.read_bytes() == original.encode()
        change(adapter, 43)
        edited = path.read_text().replace(key, key.replace("0.57", "0.41"))
        path.write_text(edited)
        refuse(change, adapter, None)
        refuse(change, adapter, 22)
        assert path.read_text() == edited
        path.unlink()
        (base / "own").write_text("unchanged")
        path.symlink_to(base / "own")
        refuse(change, adapter, 22)
        assert (base / "own").read_text() == "unchanged"
        path.unlink()

    for app in ("alacritty", "ghostty"):
        alt = locations(app)[1]
        alt.write_text("# existing\n")
        assert change(app, 13) == alt and not locations(app)[0].exists()
        change(app, None)
        assert alt.read_text() == "# existing\n"
        alt.unlink()
    config = locations("alacritty")[0]
    for unsupported in ('window={ opacity=0.12 }\n', '[window]\nopacity = {', 'oops="""\n[window]\n"""\n'):
        config.write_text(unsupported)
        refuse(change, "alacritty", 55)
        assert config.read_text() == unsupported
    config.unlink()

    config = locations("wezterm")[0]
    for unsupported in (
        "local config = {}\nconfig.font = wezterm.font 'JetBrains Mono'\nreturn config\n",
        "return {\n  keys = { { key = 'x' } }\n}\n",
        "--[=[ comment ]=]\nreturn {}\n",
        "return {\n  window_background_opacity = 0.5,\n  window_background_opacity = 0.6\n}\n",
        "return {\n  font_size = 12 --,\n  color_scheme = 'Dark'\n}\n",
        "local config = {}\nif true then config.window_background_opacity = 0.4 end\nreturn config\n",
        "os.execute('touch should-never-execute')\nreturn {}\n",
    ):
        config.write_text(unsupported)
        refuse(change, "wezterm", 45)
        assert config.read_text() == unsupported
    config.unlink()
    assert not Path("should-never-execute").exists()
    alt = locations("wezterm")[-1]
    alt.write_text("return {\n    font_size = 11\n}\n")
    assert change("wezterm", 20) == alt
    config.write_text("return {\n}\n")
    refuse(change, "wezterm", None)
    refuse(change, "wezterm", 20)
    config.unlink()
    assert change("wezterm", None) == alt
    assert alt.read_text() == "return {\n    font_size = 11\n}\n"
    alt.unlink()
    for app, env in (("rio", "RIO_CONFIG_HOME"), ("wezterm", "WEZTERM_CONFIG_FILE")):
        with patch.dict(os.environ, {env: str(base / "external")}):
            refuse(change, app, 20)
    rio = locations("rio")[0]
    rio.write_text("window-opacity=0.6\n")
    refuse(change, "rio", 20)
    assert rio.read_text() == "window-opacity=0.6\n"
    rio.unlink()

    for value in (True, 101, -1, "2", 12.5):
        refuse(change, "kitty", value)
    for app in ("../hypr/hyprland.conf", "unknown", "kitty\nexec"):
        refuse(change, app, 18)
    args = [sys.executable, str(SCRIPT), "kitty"]
    subprocess.run(args + ["20"], check=True)
    file = locations("kitty")[0]
    assert "background_opacity 0.80" in file.read_text()
    file.write_text("# kept\n" + file.read_text())
    subprocess.run(args + ["remove"], check=True)
    assert file.read_text() == "# kept\n"
    assert not (base / "hypr").exists()
print("Reversible background-only edits, ordinary TOML, conflicts, modes, paths and CLI passed")
