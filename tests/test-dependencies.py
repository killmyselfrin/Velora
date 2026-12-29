"""Arch transaction safety with disposable package metadata and no real installs."""
import json
import os
from pathlib import Path
import runpy
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
PROBES = runpy.run_path(str(ROOT / "scripts/runtime-tools.py"))
TOOLS = PROBES["TOOLS"]


def packages(name):
    lines = (ROOT / f"install/arch/{name}.txt").read_text().splitlines()
    return [line.split("|")[0] for line in lines if line and not line.startswith("#")]


def save(path, text):
    path.write_text(text)
    path.chmod(0o755)


with tempfile.TemporaryDirectory() as temp:
    tmp = Path(temp)
    for folder in ("scripts", "install/arch"):
        shutil.copytree(ROOT / folder, tmp / folder)
    # Change only the OS identity file in the fixture, preserving pacman logic.
    identity = tmp / "os-release"
    identity.write_text("ID=cachyos\nID_LIKE=arch\n")
    deps = tmp / "scripts/install-deps.sh"
    deps.write_text(deps.read_text().replace("/etc/os-release", str(identity)))
    commands = tmp / "bin"
    commands.mkdir()
    packages_file = tmp / "installed"
    packages_file.touch()
    env = dict(os.environ, HOME=temp, PATH=f"{commands}:{os.environ['PATH']}", VALORA_RUNTIME=temp)
    save(commands / "pacman", """#!/bin/bash
case $1 in
  -Qq) grep -Fxq -- "$2" "$HOME/installed" ;;
  -Sp) echo "${PLAN:-grim}" ;;
  -S) printf '%s\\n' "$@" >> "$HOME/transaction"
      shift 2
      if [[ $1 == --noconfirm ]]; then shift; fi
      [[ $1 == -- ]] || exit 5
      shift; printf '%s\\n' "$@" >> "$HOME/installed";;
  *) exit 9 ;;
esac
""")
    save(commands / "sudo", '#!/bin/sh\n[ "$1" = pacman ] && exec "$@"\n')
    for tool, _, _ in TOOLS:
        save(commands / tool, "#!/bin/sh\nexit 1\n")

    def invoke(*args, expected=0, **extra):
        result = subprocess.run(["bash", deps, *args], env=dict(env, **extra),
                                capture_output=True, text=True, timeout=15)
        assert result.returncode == expected, (args, result.stderr, result.stdout)
        return result.stdout.splitlines()

    core = packages("required")
    features = packages("features")
    assert set(PROBES["REQUIRED"].values()) <= set(core)
    assert set(PROBES["FEATURES"].values()) <= set(features)
    assert not PROBES["FEATURES"].keys() & PROBES["REQUIRED"].keys()
    capture = list(dict.fromkeys(pkg for _, pkg, _ in TOOLS))
    assert set(capture) <= set(core + features)
    assert set(capture) - set(core) == {"slurp"}
    assert invoke("--minimal", "--print") == core
    assert invoke("--capture", "--missing") == capture
    assert invoke("--full", "--missing") == core + features
    assert invoke("--full", "--login-theme", "--missing") == core + features + ["sddm"]
    for name in ("effects", "development", "appearance"):
        assert set(PROBES["INTEGRATIONS"][name].values()) == set(packages(name))
        assert not set(packages(name)).intersection(core + features)
        assert invoke("--" + name, "--print") == packages(name)
    assert not (tmp / "transaction").exists()
    providers = ["qt6-multimedia-gstreamer", "ttf-material-symbols-variable-git"]
    packages_file.write_text("\n".join(providers + [p for p in core + features if
                             p not in {"grim", "wf-recorder", "qt6-multimedia-ffmpeg",
                                       "ttf-material-symbols-variable"}]) + "\n")
    assert set(invoke("--full", "--missing")) == {"grim", "wf-recorder"}
    invoke("--full", "--preflight", PLAN="grim\nnvidia-open", expected=1)
    assert not (tmp / "transaction").exists()
    invoke("--full", "--yes")
    planned = (tmp / "transaction").read_text().splitlines()
    assert planned[:4] == ["-S", "--needed", "--noconfirm", "--"]
    assert set(planned[4:]) == {"grim", "wf-recorder"}
    assert not invoke("--minimal", "--missing")
    invoke("--full", "--check")
    assert (tmp / "transaction").read_text().splitlines() == planned
    (tmp / "install/arch/features.txt").unlink()
    invoke("--full", "--missing", expected=1)

    # Isolate PATH for command-level probes; do not borrow the runner's tools.
    (commands / "python3").symlink_to(shutil.which("python3"))
    for missing, package, _ in TOOLS:
        (commands / missing).unlink()
        capture_check = tmp / "scripts/runtime-tools.py"
        raw = subprocess.check_output([commands / "python3", capture_check, "--json"],
                                      env=dict(env, PATH=str(commands)))
        assert json.loads(raw) == {missing: package}
        save(commands / missing, "#!/bin/sh\nexit 1\n")
    for name in PROBES["REQUIRED"]:
        if name != "python3":
            save(commands / name, "#!/bin/sh\nexit 1\n")
    # A feature missing from the minimal deployment is informational.
    # Required commands and capture tools must agree in both reports.
    def report(*args, expected=0):
        run = subprocess.run([commands / "python3", capture_check, *args], env=dict(env, PATH=str(commands)),
                             capture_output=True, text=True, timeout=5)
        assert run.returncode == expected, (args, run.stderr, run.stdout)
        return run.stdout

    (commands / "slurp").unlink()
    assert "[--] qalc" in report("--doctor", "minimal")
    assert "[!!] slurp" in report("--doctor", "full", expected=1)
    (commands / "nmcli").unlink()
    status = json.loads(report("--runtime"))
    assert status["capture"] == {"slurp": "slurp"}
    assert status["desktop"]["qalc"] == "libqalculate"
    assert status["desktop"]["nmcli"] == "networkmanager"
    assert "[!!] nmcli" in report("--doctor", "minimal", expected=1)
    pkgbuild = subprocess.check_output(["bash", "-c",
        'source "$1"; printf "%s\\n" "${depends[@]}"', "bash", ROOT / "install/aur/PKGBUILD"], text=True)
    assert set(core) <= set(pkgbuild.splitlines())
print("Arch profiles, providers, GPU guard, command diagnostics and package repair passed.")
