"""Optional actual PipeWire SPA DSP test, with no server or audio device."""
import argparse
import json
import os
from pathlib import Path
import re
import runpy
import shlex
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
ENGINE = runpy.run_path(str(ROOT / "scripts/audio-engine.py"))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--compressor", type=Path, help="Optional trusted SC4 LADSPA fixture library")
    args = parser.parse_args()
    # This is deliberately separate from required runtime/CI dependencies.
    flags = shlex.split(subprocess.check_output(
        ["pkg-config", "--cflags", "--libs", "libpipewire-0.3"], text=True))
    with tempfile.TemporaryDirectory(prefix="valora-dsp-") as directory:
        folder = Path(directory)
        probe = folder / "probe"
        subprocess.run(["cc", "-O2", "-Wall", "-o", str(probe),
                        str(ROOT / "tests/audio-dsp-probe.c"), *flags, "-lm"], check=True)
        (folder / "valora-offline.conf").write_text(
            "context.properties = { core.daemon = false support.dbus = false }\n"
            "context.spa-libs = { support.* = support/libspa-support }\n"
            "context.modules = []\n")
        runtime = folder / "runtime"
        runtime.mkdir(mode=0o700)
        env = dict(os.environ, XDG_RUNTIME_DIR=str(runtime), XDG_CONFIG_HOME=str(folder),
                   PIPEWIRE_CONFIG_DIR=str(folder))
        env.pop("PIPEWIRE_CONFIG_NAME", None)
        env.pop("PIPEWIRE_REMOTE", None)

        def process(gains, balance=0, compress="", left=0.1, right=0.1):
            graph = ENGINE["graph_args"]("42", gains, balance, compress)["filter.graph"]
            p = subprocess.run([str(probe), json.dumps(graph, separators=(",", ":")), str(left), str(right)],
                               env=env, text=True, capture_output=True, timeout=15, check=True)
            match = re.search(r"RMS ratio left ([0-9.]+) right ([0-9.]+)", p.stdout)
            assert match, (p.stdout, p.stderr)
            return tuple(map(float, match.groups()))

        def close(actual, expected):
            assert all(abs(a - e) < 0.003 for a, e in zip(actual, expected)), (actual, expected)

        flat = process([0] * 5)
        close(flat, (1, 1))
        boost = process([0, 0, 6, 0, 0], 0.5)
        close(boost, (0.5, 1))
        cut = process([0, 0, -6, 0, 0])
        close(cut, (10 ** (-6 / 20),) * 2)
        print(f"Native SPA DSP (1 kHz): flat {flat}, +6 dB with trim and balance {boost}, -6 dB {cut}")

        plugin = str(args.compressor.resolve()) if args.compressor else ENGINE["compressor_path"]()
        if plugin:
            low = process([0] * 5, compress=plugin, left=0.05, right=0.05)
            close(low, (1, 1))
            high = process([0] * 5, compress=plugin, left=0.8, right=0.2)
            assert 0 < high[0] < 0.6
            assert abs(high[0] - high[1]) < 0.003, high
            print(f"Native SC4 DSP: below threshold {low}, linked stereo compression {high}")
        else:
            print("Optional SC4 unavailable; only native EQ/balance DSP exercised")


if __name__ == "__main__":
    main()
