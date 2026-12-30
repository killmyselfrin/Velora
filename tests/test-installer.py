"""Exercise safe removal with an isolated home and no real services."""
import os
from pathlib import Path
import subprocess
import sys
import tempfile

root = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory() as tmp:
    home = Path(tmp)
    env = dict(HOME=tmp, PATH=tmp + ':' + os.environ['PATH'])
    cfg = home / '.config'
    runtime = cfg / 'quickshell/valora'
    profile = cfg / 'valora/native.json'
    profile.parent.mkdir(parents=True)
    profile.write_text('{}')
    hypr = cfg / 'hypr'
    hypr.mkdir()
    for name in ['modules/valora/qmldir', 'panelFamilies/ValoraFamily.qml']:
        file = runtime / name
        file.parent.mkdir(parents=True, exist_ok=True)
        file.touch()
    service = cfg / 'systemd/user/valora.service'
    service.parent.mkdir(parents=True)
    service.write_text('Description=Valora shell for Hyprland\n')
    log = home / 'calls'
    ctl = home / 'systemctl'
    ctl.write_text('#!/bin/sh\necho "$@" >> "$HOME/calls"\n')
    ctl.chmod(0o755)
    sys.path.insert(0, str(root / "scripts"))
    from hyprland_entry import install_entry, replace_if_changed
    # Setup, re-running setup and removal should touch only our own lines.
    # Preserve CRLF, unrelated shortcuts and custom-config symlinks.
    original_lines = b"keep  \r\n# private \xff\r\n"
    for ext, old, expected in [
            ("conf", "source = ~/.config/hypr/legacy.conf", b"source = ~/.config/hypr/valora.conf"),
            ("lua", "require('legacy')", b'require("valora")')]:
        path = hypr / ("hyprland." + ext)
        path.write_bytes(original_lines + (old + "\r\n").encode())
        path.chmod(0o640)
        command = [sys.executable, root / "scripts/hyprland_entry.py", path, "legacy"]
        subprocess.run(command, env=env, check=True)
        assert path.read_bytes().startswith(original_lines)
        assert path.read_bytes().count(expected) == 1 and old.encode() not in path.read_bytes()
        assert path.stat().st_mode & 0o777 == 0o640
        before = path.stat()
        subprocess.run(command, env=env, check=True)
        assert (path.stat().st_ino, path.stat().st_mtime_ns) == (before.st_ino, before.st_mtime_ns)
    linked = home / "other profile/hypr/hyprland.conf"
    linked.parent.mkdir(parents=True)
    target = home / "dotfiles.conf"
    target.write_bytes(original_lines)
    linked.symlink_to(target)
    install_entry(linked, "")
    assert linked.is_symlink() and b"source = ./valora.conf" in target.read_bytes()
    try:
        replace_if_changed(linked, original_lines, b"stale")
    except RuntimeError:
        pass
    else:
        raise AssertionError("an edit made during setup must not be overwritten")
    assert linked.is_symlink() and b"source = ./valora.conf" in target.read_bytes()
    kitty = cfg / 'kitty/kitty.conf'
    kitty.parent.mkdir()
    original = 'background_opacity 0.90\n'
    kitty.write_text(original)
    subprocess.run([sys.executable, root / 'scripts/app_backgrounds.py', 'kitty', '36'], check=True, env=env)
    remove = ['bash', root / 'install.sh', '--deinstall']
    subprocess.run(remove + ['--dry-run'], check=True, env=env)
    assert subprocess.run(remove, stdin=subprocess.DEVNULL, env=env).returncode != 0
    assert not log.exists() and service.exists() and runtime.exists()
    assert 'background_opacity 0.64' in kitty.read_text()
    link = hypr / 'valora.conf'
    link.symlink_to(profile)
    assert subprocess.run(remove + ['--yes'], env=env).returncode != 0
    assert not log.exists() and profile.read_text() == '{}'
    link.unlink()
    link.write_text('# Managed by install-valora.sh\n')
    qs = home / "qs"
    qs.write_text("""#!/bin/sh
if test "$3" = list; then echo '[{"pid":1001}]'; exit; fi
echo '{"monitors":["DP-1"],"settings":{},"ready":true,"lock":{"locked":true}}'
""")
    qs.chmod(0o755)
    locked = subprocess.run(remove + ['--yes'], capture_output=True, env=env)
    assert locked.returncode and b'Unlock' in locked.stderr
    assert runtime.exists() and service.exists() and link.exists()
    assert log.read_text().splitlines() == ['--user --quiet is-active valora.service']
    log.unlink()
    qs.write_text("#!/bin/sh\necho '[]'\n")
    subprocess.run(remove + ['--yes'], check=True, env=env)
    assert kitty.read_text() == original
    assert not runtime.exists() and not link.exists() and not service.exists()
    assert profile.read_text() == '{}'
    assert all((hypr / ('hyprland.' + ext)).read_bytes() == original_lines for ext in ('conf', 'lua'))
    subprocess.run(remove + ['--yes'], check=True, env=env)
    assert log.read_text().splitlines() == ['--user disable --now valora.service', '--user daemon-reload']
print('Valora uninstall checks passed')
