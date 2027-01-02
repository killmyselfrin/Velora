"""Exercise the actual CLI with a disposable Qt6ct plugin and GTK 3 theme."""
import configparser
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


ROOT = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory() as home:
    fixture = Path(home)
    tools = fixture / "bin"
    tools.mkdir()
    for command in ("python3", "dirname", "bash"):
        (tools / command).symlink_to(shutil.which(command))
    data = fixture / "share"
    config = fixture / "config"
    env = dict(os.environ, HOME=home, VALORA_RUNTIME=str(ROOT), XDG_CONFIG_HOME=str(config),
               PATH=str(tools), XDG_DATA_HOME=str(data), XDG_DATA_DIRS=str(data),
               QT_PLUGIN_PATH="", GTK_THEME="original", QT_QPA_PLATFORMTHEME="original")
    settings = config / "qt6ct/qt6ct.conf"
    settings.parent.mkdir(parents=True)
    settings.write_text("[Appearance]\nstyle=UserChoice\n")
    palette = config / "qt6ct/colors/Valora.conf"
    colors = ["#313131", "#202020", "#484848", "#ffffee", "#b0b0b0", "#00ff88", "#001100", "#7777ee", "#99bbff"]

    def invoke(*args, expected=0):
        result = subprocess.run(["bash", ROOT / "scripts/valora", "themed", *args], env=env,
                                capture_output=True, text=True, timeout=5)
        assert result.returncode == expected, (args, result.stderr)
        assert settings.read_text() == "[Appearance]\nstyle=UserChoice\n"
        return result.stdout.strip()

    command = [sys.executable, "-c", "import os,json,sys; print(json.dumps([os.getenv('GTK_THEME'), "
               "os.getenv('QT_QPA_PLATFORMTHEME'), sys.argv[1]]))", "one $arg; two"]
    assert json.loads(invoke(*command)) == ["original", "original", command[-1]]
    (tools / "qt6ct").write_text("#!/bin/sh\nexit 0\n")
    (tools / "qt6ct").chmod(0o755)
    plugin = fixture / "lib/qt6/plugins/platformthemes/libqt6ct.so"
    plugin.parent.mkdir(parents=True)
    plugin.touch()
    for mode, theme in (("--light", "adw-gtk3"), ("--dark", "adw-gtk3-dark")):
        css = data / "themes" / theme / "gtk-3.0/gtk.css"
        css.parent.mkdir(parents=True)
        css.touch()
        assert json.loads(invoke(mode, "--", *command)) == [theme, "qt6ct", command[-1]]
    assert not palette.exists() and env["GTK_THEME"] == env["QT_QPA_PLATFORMTHEME"] == "original"

    assert invoke("--palette", "status") == "absent"
    invoke("--palette", "write", *colors[:-1], "\n#bad", expected=1)
    assert not palette.exists()
    assert invoke("--palette", "write", *colors) == "managed"
    parser = configparser.ConfigParser()
    parser.read(palette)
    groups = parser["ColorScheme"]
    assert all(len(groups[role + "_colors"].split(", ")) == 21 for role in ("active", "disabled", "inactive"))
    assert groups["active_colors"].split(", ")[12] == "#ff00ff88"
    colors[5] = "#aaaa77"
    invoke("--palette", "write", *colors)
    assert "#ffaaaa77" in palette.read_text()
    assert invoke("--palette", "remove") == "absent" and not palette.exists()
    invoke("--palette", "write", *colors)
    palette.write_bytes(palette.read_bytes() + b"# user changes\n")
    assert invoke("--palette", "status") == "modified"
    invoke("--palette", "remove", expected=1)
    invoke("--palette", "write", *colors, expected=1)
    assert palette.read_text().endswith("# user changes\n")
    palette.unlink()
    palette.symlink_to(settings)
    invoke("--palette", "write", *colors, expected=1)
    invoke("--palette", "remove", expected=1)
    assert palette.is_symlink()

    # Kvantum applies only a per-process style. A missing provider reports
    # failure without starting the requested program.
    style_command = [sys.executable, "-c", "import os,json; print(json.dumps([os.getenv('QT_STYLE_OVERRIDE'), os.getenv('QT_QPA_PLATFORMTHEME'), os.getenv('GTK_THEME')]))"]
    env["QT_STYLE_OVERRIDE"] = "UserStyle"
    invoke("--kvantum", *style_command, expected=1)
    preview = tools / "kvantumpreview"
    preview.write_text("#!/bin/sh\nexit 0\n")
    preview.chmod(0o755)
    style = fixture / "lib/qt6/plugins/styles/libkvantum.so"
    style.parent.mkdir(parents=True)
    style.touch()
    assert json.loads(invoke("--kvantum", "--", *style_command)) == ["kvantum", "original", "original"]
    assert env["QT_STYLE_OVERRIDE"] == "UserStyle"
    assert invoke("--icons") == "[]"
    papirus = data / "icons/Papirus"
    (papirus / "48x48/places").mkdir(parents=True)
    (papirus / "index.theme").write_text("[Icon Theme]\nName=Papirus\n")
    originals = {}
    for name in ("folder", "folder-violet", "folder-blue", "folder-grey"):
        icon = papirus / "48x48/places" / (name + ".svg")
        icon.write_text('<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48"/>')
        originals[icon] = icon.read_bytes()
    assert json.loads(invoke("--icons")) == [item.as_uri() for item in originals]
    assert all(item.read_bytes() == contents for item, contents in originals.items())
    assert not (config / "Kvantum").exists()
