#!/usr/bin/env python3
"""Low-overhead /proc process snapshot for the native Valora Task Manager.

The helper intentionally avoids procps/ps so opening Task Manager does not create
short-lived `ps` processes that can report misleadingly high CPU usage. CPU is
sampled from /proc twice over a short interval so the UI reports current usage,
not a process's lifetime average.
"""

from __future__ import annotations

import os
import pwd
import sys
import time
from pathlib import Path

PROC = Path("/proc")
SELF_PID = os.getpid()
UID = os.getuid()
USERNAME = pwd.getpwuid(UID).pw_name
CLK_TCK = float(os.sysconf(os.sysconf_names["SC_CLK_TCK"]))
SAMPLE_INTERVAL = 0.22


def read_memory() -> tuple[float, float]:
    total_kib = 0.0
    available_kib = 0.0
    try:
        with (PROC / "meminfo").open("r", encoding="utf-8") as handle:
            for line in handle:
                if line.startswith("MemTotal:"):
                    total_kib = float(line.split()[1])
                elif line.startswith("MemAvailable:"):
                    available_kib = float(line.split()[1])
                if total_kib and available_kib:
                    break
    except (OSError, ValueError, IndexError):
        pass

    total_mib = total_kib / 1024.0
    used_mib = max(0.0, (total_kib - available_kib) / 1024.0)
    return used_mib, total_mib


def read_uptime() -> float:
    try:
        return float((PROC / "uptime").read_text(encoding="utf-8").split()[0])
    except (OSError, ValueError, IndexError):
        return 0.0


def read_status(pid_path: Path, *, owner_only=False) -> tuple[int, float, int] | None:
    threads = 0
    uid = -1
    rss_kib = 0.0
    try:
        with (pid_path / "status").open("r", encoding="utf-8") as handle:
            for line in handle:
                if line.startswith("Uid:"):
                    uid = int(line.split()[1])
                    if uid != UID:
                        return None
                    if owner_only:
                        break
                elif line.startswith("Threads:"):
                    threads = int(line.split()[1])
                elif line.startswith("VmRSS:"):
                    rss_kib = float(line.split()[1])
    except (OSError, ValueError, IndexError):
        return None

    if uid != UID:
        return None
    return uid, rss_kib, threads


def read_stat(pid_path: Path):
    try:
        stat_line = (pid_path / "stat").read_text(encoding="utf-8", errors="replace")
    except OSError:
        return None

    # /proc/<pid>/stat keeps comm in parentheses and comm may contain spaces.
    left = stat_line.find("(")
    right = stat_line.rfind(")")
    if left < 0 or right <= left:
        return None

    command = stat_line[left + 1 : right].replace("\t", " ").replace("\n", " ").strip()
    fields = stat_line[right + 2 :].split()
    if len(fields) < 20:
        return None

    try:
        ppid = int(fields[1])
        utime_ticks = float(fields[11])
        stime_ticks = float(fields[12])
        start_ticks = float(fields[19])
    except (ValueError, IndexError):
        return None

    return command, ppid, utime_ticks + stime_ticks, start_ticks


def read_cmdline(pid_path: Path, fallback: str) -> str:
    try:
        raw = (pid_path / "cmdline").read_bytes()
    except OSError:
        return fallback
    if not raw:
        return fallback
    parts = [
        part.decode("utf-8", errors="replace").strip()
        for part in raw.split(b"\0")
        if part
    ]
    value = " ".join(part for part in parts if part)
    return value.replace("\t", " ").replace("\n", " ").strip() or fallback


def read_cpu_baseline() -> dict[int, tuple[float, float, float]]:
    baseline: dict[int, tuple[float, float, float]] = {}
    try:
        entries = PROC.iterdir()
    except OSError:
        return baseline

    for pid_path in entries:
        if not pid_path.name.isdigit():
            continue
        try:
            pid = int(pid_path.name)
        except ValueError:
            continue
        if pid <= 1 or pid == SELF_PID:
            continue
        if not read_status(pid_path, owner_only=True):
            continue

        stat = read_stat(pid_path)
        if stat is None:
            continue
        _command, _ppid, cpu_ticks, start_ticks = stat

        # Keep a per-process timestamp so scan time does not skew CPU values.
        baseline[pid] = (start_ticks, cpu_ticks, time.monotonic())

    return baseline


def interval_cpu(start_ticks, cpu_ticks, sample_time, previous):
    cpu_percent = 0.0
    if previous is not None:
        previous_start, previous_ticks, previous_time = previous
        # starttime also protects against PID reuse between the two samples.
        if previous_start == start_ticks:
            wall_seconds = sample_time - previous_time
            delta_ticks = max(0.0, cpu_ticks - previous_ticks)
            if wall_seconds > 0.01:
                cpu_percent = (delta_ticks / CLK_TCK) / wall_seconds * 100.0
    return cpu_percent


def read_process(
    pid_path: Path,
    uptime: float,
    total_mib: float,
    baseline: dict[int, tuple[float, float, float]],
):
    try:
        pid = int(pid_path.name)
    except ValueError:
        return None
    if pid <= 1 or pid == SELF_PID:
        return None

    status = read_status(pid_path)
    if status is None:
        return None
    _, rss_kib, _ = status

    stat = read_stat(pid_path)
    if stat is None:
        return None
    command, ppid, cpu_ticks, start_ticks = stat

    sample_time = time.monotonic()
    previous = baseline.get(pid)
    cpu_percent = interval_cpu(start_ticks, cpu_ticks, sample_time, previous)

    elapsed = max(0.0, uptime - (start_ticks / CLK_TCK)) if uptime > 0 else 0.0
    rss_mib = max(0.0, rss_kib / 1024.0)
    memory_percent = (rss_mib / total_mib * 100.0) if total_mib > 0 else 0.0
    command_line = read_cmdline(pid_path, command or "process")

    return (
        pid,
        max(0, ppid),
        USERNAME,
        max(0.0, cpu_percent),
        max(0.0, memory_percent),
        max(0.0, rss_kib),
        max(0, int(elapsed)),
        command or "process",
        command_line,
    )


def drm_counters(pid_path: Path) -> dict:
    """Engine nanoseconds for this process only. Count shared DRM clients once."""
    clients = {}
    try:
        for fd in (pid_path / "fdinfo").iterdir():
            try:
                fields = {}
                with fd.open(encoding="ascii", errors="replace") as stream:
                    for line in stream:
                        if line.startswith("drm-"):
                            key, _, value = line.partition(":")
                            fields[key] = value.strip()
            except OSError:
                continue
            if not fields.get("drm-client-id"):
                continue
            device = fields.get("drm-pdev", fields.get("drm-driver", ""))
            for key, value in fields.items():
                if key.startswith("drm-engine-") and value.endswith(" ns") and value[:-3].isdigit():
                    clients[device, fields["drm-client-id"], key] = int(value[:-3])
    except OSError:
        return {}
    return clients


def memory_rollup(pid_path):
    try:
        with (pid_path / "smaps_rollup").open() as rollup:
            return {k: int(v.split()[0]) / 1024 for line in rollup
                    for k, _, v in [line.partition(":")] if k in ("Pss", "Private_Dirty")}
    except (OSError, ValueError, IndexError):
        return {}


def runtime_sample(pid_path: Path, expected_start=None):
    stat, status = read_stat(pid_path), read_status(pid_path)
    if not stat or not status or (expected_start is not None and stat[3] != expected_start):
        raise RuntimeError("The sampled shell stopped or changed. Start a new measurement.")
    _, rss, threads = status
    at = time.monotonic()
    try:
        fds = len(list((pid_path / "fd").iterdir()))
    except OSError:
        fds = None
    ram = memory_rollup(pid_path)
    return (stat[3], stat[2], at), (rss / 1024, ram.get("Pss"), ram.get("Private_Dirty"),
                                    threads, fds), drm_counters(pid_path)


def engine_ms(previous: dict, current: dict):
    if not current or previous.keys() != current.keys() or any(current[k] < previous[k] for k in current):
        return None
    return sum(current[k] - previous[k] for k in current) / 1e6


def weighted_percentile(samples, fraction):
    """Quantile of interval-average CPU, weighted by measured wall time."""
    valid = sorted((value, seconds) for value, seconds in samples if seconds > 0)
    if not valid:
        return None
    threshold = sum(seconds for _, seconds in valid) * fraction
    elapsed = 0.0
    for value, seconds in valid:
        elapsed += seconds
        if elapsed >= threshold:
            return value
    return valid[-1][0]


def metric_delta(before, after):
    return None if before is None or after is None else after - before


def optional_count(name):
    value = os.getenv(name, "")
    return int(value) if 1 <= len(value) <= 12 and value.isascii() and value.isdecimal() else None


def performance_metadata(args):
    revision = os.getenv("VALORA_PERFORMANCE_INSTALLED_REVISION", "")
    valid_revision = len(revision) == 40 and all(char in "0123456789abcdef" for char in revision)
    return {
        "schema": "valora.performance.v1",
        "scope": "selected-quickshell-process",
        # Installed bytes may differ from a foreground process; never label
        # this as a verified running revision or include paths/arguments.
        "installed_revision": revision if valid_revision else None,
        "requested_seconds": args.seconds,
        "requested_interval_seconds": args.interval,
        "all_qs_processes": optional_count("VALORA_PERFORMANCE_PROCESSES"),
        "service_restarts_at_start": optional_count("VALORA_PERFORMANCE_RESTARTS"),
    }


def metric_map(sample):
    return dict(zip(("rss_mib", "pss_mib", "private_dirty_mib", "threads", "fds"), sample))


def print_json_report(data):
    import json
    print(json.dumps(data, allow_nan=False, sort_keys=True))


def measure(arguments):
    import argparse
    parser = argparse.ArgumentParser(prog="valora doctor performance",
                                     description="Sample Quickshell only. CPU 100% is one logical core.",
                                     allow_abbrev=False)
    parser.add_argument("--seconds", type=int, default=1, help="sample for 1 to 86400 seconds")
    parser.add_argument("--interval", type=int, default=5, help="seconds per row, 1 to 3600")
    parser.add_argument("--json", action="store_true", help="emit a single summary object after sampling")
    args = parser.parse_args(arguments[1:])
    if not 1 <= args.seconds <= 86400 or not 1 <= args.interval <= 3600:
        parser.error("seconds or interval outside the supported range")
    pid = int(arguments[0])
    metadata = performance_metadata(args) if args.json else None
    if pid == 0 and args.json:
        print_json_report({**metadata, "status": "no-runtime", "samples": 0})
        return 3
    pid_path = PROC / str(pid)
    start, initial, gpu = runtime_sample(pid_path)
    previous = start
    peak = initial[0]
    cpu_intervals = []
    gpu_total = 0.0
    gpu_covered_seconds = 0.0
    if not args.json:
        print("Elapsed seconds   CPU %    RSS MiB    PSS MiB   Private dirty MiB   Threads   FDs   GPU engine ms")
        print("GPU time sums per-process DRM engines. A dash means the counter is unavailable.", flush=True)
    while True:
        remaining = args.seconds - (previous[2] - start[2])
        time.sleep(min(args.interval, remaining))
        current, stats, engines = runtime_sample(pid_path, start[0])
        elapsed = current[2] - start[2]
        cpu = interval_cpu(*current, previous)
        peak = max(peak, stats[0])
        span = current[2] - previous[2]
        cpu_intervals.append((cpu, span))
        gpu_ms = engine_ms(gpu, engines)
        if gpu_ms is not None:
            gpu_total += gpu_ms
            gpu_covered_seconds += span
        if not args.json:
            row = (elapsed, cpu, *stats, gpu_ms)
            print("".join(f"{value:>{width}.2f}" if isinstance(value, float) else
                          str(value if value is not None else "-").rjust(width)
                          for value, width in zip(row, (15, 8, 11, 11, 20, 10, 6, 16))), flush=True)
        if elapsed >= args.seconds:
            break
        previous, gpu = current, engines
    mean_cpu = interval_cpu(*current, start)
    p95 = weighted_percentile(cpu_intervals, 0.95)
    if args.json:
        print_json_report({
            **metadata,
            "status": "ok",
            "sampled_seconds": elapsed,
            "samples": len(cpu_intervals),
            "cpu_mean_percent": mean_cpu,
            "cpu_p95_interval_percent": p95,
            "rss_sampled_peak_mib": peak,
            "initial": metric_map(initial),
            "final": metric_map(stats),
            "delta": metric_map(metric_delta(before, after) for before, after in zip(initial, stats)),
            "gpu_covered_seconds": gpu_covered_seconds,
            "gpu_mean_engine_ms_per_second": gpu_total / gpu_covered_seconds if gpu_covered_seconds else None,
        })
        return 0
    print(f"Mean CPU {mean_cpu:.2f}%   Sampled peak RSS {peak:.2f} MiB   "
          f"RSS change {stats[0] - initial[0]:+.2f} MiB")
    print(f"Interval CPU p95 {p95:.2f}% ({len(cpu_intervals)} samples)" if p95 is not None
          else "Interval CPU p95 unavailable")
    for label, before, after in zip(("PSS MiB", "Private dirty MiB", "Threads", "FDs"),
                                    initial[1:], stats[1:]):
        delta = metric_delta(before, after)
        print(f"{label} change {delta:+.2f}" if delta is not None else f"{label} change unavailable")
    if gpu_covered_seconds > 0:
        print(f"GPU mean {gpu_total / gpu_covered_seconds:.2f} engine ms/s over "
              f"{gpu_covered_seconds:.2f}/{elapsed:.2f} sampled seconds")
    else:
        print("GPU mean unavailable (no comparable DRM engine counters)")
    return 0


def main() -> int:
    baseline = read_cpu_baseline()
    time.sleep(SAMPLE_INTERVAL)

    used_mib, total_mib = read_memory()
    try:
        load_one = float(os.getloadavg()[0])
    except (OSError, ValueError):
        load_one = 0.0
    cpu_count = max(1, int(os.cpu_count() or 1))
    uptime = read_uptime()

    print(f"@STAT\t{used_mib:.1f}\t{total_mib:.1f}\t{load_one:.2f}\t{cpu_count}")

    rows = []
    try:
        entries = PROC.iterdir()
    except OSError:
        return 1

    for pid_path in entries:
        if not pid_path.name.isdigit():
            continue
        row = read_process(pid_path, uptime, total_mib, baseline)
        if row is not None:
            rows.append(row)

    # Task Manager groups and re-sorts records in QML. This ordering only keeps
    # the most useful records near the top if a future safety cap is introduced.
    rows.sort(key=lambda row: (-row[3], -row[5], row[7].lower(), row[0]))

    for row in rows:
        pid, ppid, user, cpu, mem, rss_kib, elapsed, command, command_line = row
        print(
            f"{pid}\t{ppid}\t{user}\t{cpu:.1f}\t{mem:.2f}\t"
            f"{rss_kib:.0f}\t{elapsed}\t{command}\t{command_line}"
        )

    return 0


if __name__ == "__main__":
    if sys.argv[1:2] == ["--performance"] and len(sys.argv) > 2:
        try:
            raise SystemExit(measure(sys.argv[2:]))
        except (RuntimeError, ValueError) as error:
            raise SystemExit(str(error)) from error
    raise SystemExit(main())
