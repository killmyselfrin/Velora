"""Deterministic procfs fixtures for the Task Manager and the on-demand doctor."""
import contextlib
import importlib.util
import io
import json
import os
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("metrics", root / "scripts/process-snapshot.py")
metrics = importlib.util.module_from_spec(spec)
spec.loader.exec_module(metrics)

assert metrics.interval_cpu(40, 100 + metrics.CLK_TCK, 11., (40, 100, 10.)) == 100
assert metrics.interval_cpu(40, 100 + 2 * metrics.CLK_TCK, 11., (40, 100, 10.)) == 200
assert metrics.interval_cpu(41, 90, 11., (40, 100, 10.)) == 0
assert metrics.interval_cpu(40, 102, 10., (40, 100, 10.)) == 0

# The last sample may be shorter than --interval; weight quantiles by time.
assert metrics.weighted_percentile([(10, 5), (100, .1)], .95) == 10
assert metrics.weighted_percentile([(5, 2), (25, 2), (80, 5)], .95) == 80
assert metrics.weighted_percentile([], .95) is None
assert metrics.metric_delta(None, 12) is None
assert metrics.metric_delta(3, 5) == 2

# The JSON result represents a whole completed measurement, not just its
# final interval. Unavailable metrics remain null; partial GPU coverage is
# explicit. Use a short final interval to exercise the weighted p95.
key = ("test-device", "client", "drm-engine-render")
sequence = iter([
    ((55, 100, 0.), (20., 10., 4., 3, 8), {key: 100}),
    ((55, 100 + metrics.CLK_TCK, 2.), (28., 12., 5., 4, 9), {key: 2_000_100}),
    ((55, 100 + 3 * metrics.CLK_TCK, 3.), (22., None, 6., 3, 8), {}),
])
original_sample, original_sleep = metrics.runtime_sample, metrics.time.sleep
try:
    metrics.runtime_sample = lambda *_: next(sequence)
    metrics.time.sleep = lambda *_: None
    capture = io.StringIO()
    with contextlib.redirect_stdout(capture):
        assert metrics.measure(["123", "--seconds", "3", "--interval", "2", "--json"]) == 0
    report = json.loads(capture.getvalue())
    assert report["schema"] == "valora.performance.v1" and report["status"] == "ok"
    assert report["samples"] == 2 and report["sampled_seconds"] == 3
    assert report["cpu_mean_percent"] == 100 and report["cpu_p95_interval_percent"] == 200
    assert report["rss_sampled_peak_mib"] == 28 and report["delta"]["rss_mib"] == 2
    assert report["final"]["pss_mib"] is None and report["delta"]["pss_mib"] is None
    assert report["gpu_covered_seconds"] == 2 and report["gpu_mean_engine_ms_per_second"] == 1
    assert report["delta"]["threads"] == 0 and report["delta"]["fds"] == 0
finally:
    metrics.runtime_sample, metrics.time.sleep = original_sample, original_sleep

with tempfile.TemporaryDirectory() as temp:
    proc = Path(temp)
    (proc / "status").write_text(f"Uid:\t{os.getuid()}\nVmRSS:\t10240 kB\nThreads:\t12\n")
    (proc / "stat").write_text("12 (qs worker) S 3 " + "0 " * 9 + "5 2 " + "0 " * 6 + "107\n")
    (proc / "smaps_rollup").write_text("Pss: 8192 kB\nPss_File: 512 kB\nPrivate_Dirty: 2048 kB\n")
    (proc / "fd").mkdir()
    (proc / "fd/11").touch()
    counters, sample, gpu = metrics.runtime_sample(proc)
    assert counters[:2] == (107, 7) and sample == (10, 8, 2, 12, 1)
    assert metrics.engine_ms(gpu, gpu) is None
    try:
        metrics.runtime_sample(proc, 108)
    except RuntimeError:
        pass
    else:
        raise AssertionError("Reused PID must invalidate the entire measurement")
    (proc / "smaps_rollup").unlink()
    assert metrics.runtime_sample(proc)[1][1:3] == (None, None)
    (proc / "fdinfo").mkdir()

    def drm(fd, client, render, device="0000:03:00.0"):
        (proc / "fdinfo" / str(fd)).write_text(
            f"drm-pdev:\t{device}\ndrm-client-id:\t{client}\n"
            f"drm-engine-render:\t{render} ns\ndrm-engine-capacity-render:\t2\n"
            "drm-engine-video:\t100 ns\n"
        )

    drm(8, 35, 100)
    drm(9, 35, 100)
    drm(10, 35, 200, "0000:04:00.0")
    previous = metrics.drm_counters(proc)
    assert len(previous) == 4
    drm(8, 35, 1_000_100)
    drm(9, 35, 1_000_100)
    drm(10, 35, 3_000_200, "0000:04:00.0")
    now = metrics.drm_counters(proc)
    assert metrics.engine_ms(previous, now) == 4
    assert metrics.engine_ms(now, previous) is None
    drm(11, 99, 400)
    assert metrics.engine_ms(now, metrics.drm_counters(proc)) is None
    (proc / "status").write_text(f"Uid:\t{os.getuid()+1}\n")
    assert metrics.read_status(proc) is None

    # Use this disposable process as the sample target. Exercise the CLI,
    # including no-session and duplicate-session handling, without Qt or D-Bus.
    for name, script in {
        "qs": 'test "$*" = "-c valora list --json" || exit 1\necho "$INSTANCES"',
        "systemctl": 'case "$*" in *"-p NRestarts --value") echo 2;; *) exit 1;; esac',
    }.items():
        file = proc / name
        file.write_text("#!/bin/sh\n" + script + "\n")
        file.chmod(0o700)

    def doctor(instances, *options):
        return subprocess.run(["bash", root / "scripts/valora", "doctor", "performance", *options],
                              text=True, capture_output=True, timeout=8,
                              env=dict(HOME=str(proc), PATH=f"{proc}:{os.environ['PATH']}", INSTANCES=instances))

    installed = proc / ".config/quickshell/valora"
    installed.mkdir(parents=True)
    (installed / "REVISION").write_text("b" * 40 + "\n")
    session = '[{"pid":%d}]' % os.getpid()
    before = doctor("No running instances for valora")
    assert before.returncode == 0 and "No samples collected" in before.stdout
    assert doctor('[{"pid":27},{"pid":28}]').returncode == 1
    assert doctor(session, "--seconds", "0").returncode == 2
    result = doctor(session, "--seconds", "1")
    assert result.returncode == 0 and "Mean CPU" in result.stdout and "PSS MiB" in result.stdout, result
    assert "Interval CPU p95" in result.stdout and "FDs change" in result.stdout and "GPU mean" in result.stdout, result

    missing = doctor("No running instances for valora", "--json")
    absent = json.loads(missing.stdout)
    assert missing.returncode == 3 and absent["status"] == "no-runtime" and absent["samples"] == 0
    assert "cpu_mean_percent" not in absent and absent["installed_revision"] == "b" * 40
    assert doctor("No running instances for valora", "--json", "--seconds", "0").returncode == 2
    assert doctor('[{"pid":27},{"pid":28}]', "--json").stdout == ""
    result = doctor(session, "--seconds", "1", "--json")
    assert result.returncode == 0, result
    actual = json.loads(result.stdout)
    assert actual["status"] == "ok" and actual["samples"] == 1 and actual["sampled_seconds"] >= 1
    assert actual["installed_revision"] == "b" * 40 and actual["service_restarts_at_start"] == 2
    assert actual["scope"] == "selected-quickshell-process"
    assert actual["rss_sampled_peak_mib"] >= actual["final"]["rss_mib"]
    assert actual["delta"]["rss_mib"] == actual["final"]["rss_mib"] - actual["initial"]["rss_mib"]
    assert not {"pid", "name", "command", "path"}.intersection(actual)
    assert "--json" in doctor(session, "--help").stdout

print("Interval CPU, PID reuse, memory rollup, optional GPU counters, shared GPU descriptors and JSON CLI summaries passed.")
