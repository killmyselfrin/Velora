# Valora Core

Valora Core is the system-service layer planned for the Valora desktop shell.
This increment establishes the daemon boundary and a small, versioned
D-Bus manager interface. The lock dashboard and its Settings preview can
now use it; the other QML services remain unchanged.

## Current status

Implemented in this foundation:

- A standalone Rust executable.
- A session D-Bus name: `org.valora.Core1`.
- An object path: `/org/valora/Core1`.
- A manager interface: `org.valora.Core1.Manager`.
- A read-only system interface for memory, uptime and available CPU count.
- Health, version and capability methods.
- On-demand memory, uptime, CPU-count and cumulative CPU-time snapshots from Linux procfs/runtime APIs.
- D-Bus sampling lease methods with caller ownership derived from the incoming message header.
- One demand-driven CPU sampler that follows the fastest active lease and emits aggregate counter snapshots through `CpuSampled`.
- Automatic lease cleanup on unique-name disconnect and periodic monotonic TTL expiry.
- A two-client D-Bus integration test covering shared sampler cadence, signal delivery, disconnect cleanup, final lease release and deterministic TTL expiry.
- Clean shutdown on SIGINT and SIGTERM.
- A user systemd unit template.
- One optional shell client shared by actual lock dashboards and Settings previews,
  with capability negotiation, lease renewal, and automatic local fallback.
- An introspection XML contract.

Not implemented yet:

- Process enumeration or process control.
- Clipboard, network, Bluetooth, audio or display backends.
- Automatic daemon installation/activation (intentionally still opt-in).
- Migration of unrelated QML services or process enumeration.
- A stable public API guarantee.

## Build

Requirements: Rust 1.80 or newer, `dbus-run-session`/`dbus-daemon` for the isolated integration test, a working session D-Bus for manual runs, and the system
development libraries required by zbus on the target distribution.

From the repository root:

```sh
dbus-run-session -- cargo test --manifest-path core/Cargo.toml
cargo build --release --manifest-path core/Cargo.toml
```

The executable is produced at:

```text
core/target/release/valora-core
```

## Run manually

Run the daemon from a graphical user session:

```sh
RUST_LOG=info cargo run --manifest-path core/Cargo.toml
```

In another terminal, inspect the service:

```sh
busctl --user introspect org.valora.Core1 /org/valora/Core1
busctl --user call org.valora.Core1 /org/valora/Core1 org.valora.Core1.Manager Ping
busctl --user call org.valora.Core1 /org/valora/Core1 org.valora.Core1.Manager GetVersion
busctl --user call org.valora.Core1 /org/valora/Core1 org.valora.Core1.Manager GetCapabilities
busctl --user call org.valora.Core1 /org/valora/Core1/System org.valora.Core1.System GetMemorySnapshot
busctl --user call org.valora.Core1 /org/valora/Core1/System org.valora.Core1.System GetUptimeSeconds
busctl --user call org.valora.Core1 /org/valora/Core1/System org.valora.Core1.System GetCpuCount
busctl --user call org.valora.Core1 /org/valora/Core1/System org.valora.Core1.System GetCpuTimes
busctl --user call org.valora.Core1 /org/valora/Core1/System org.valora.Core1.System AcquireSamplingLease su cpu 1000
```

## Opt in to the dashboard integration

The regular shell and installer remain usable without Core. No new dependency
is installed by the ordinary Valora update. On Arch/CachyOS, the optional client
library is [python-dbus-next](https://archlinux.org/packages/extra/any/python-dbus-next/).
Install it separately if you want to test Core:

```sh
sudo pacman -S --needed python-dbus-next
```

Build and run the daemon as your normal logged-in user using the commands
above, with the current source revision. For Arch/CachyOS users who prefer
an explicitly started systemd user unit instead of the foreground process,
the repository includes the unit. Do not overwrite any existing manually
managed Core binary or unit unless you intend to upgrade it:

```sh
cargo build --release --manifest-path core/Cargo.toml
install -Dm755 core/target/release/valora-core "$HOME/.local/lib/valora/valora-core"
install -Dm644 core/systemd/valora-core.service "$HOME/.config/systemd/user/valora-core.service"
systemctl --user daemon-reload
systemctl --user start valora-core.service
```

These commands do not enable the service for subsequent logins. Do not run
a second foreground daemon while the unit is started. Open Settings → Lock screen and
select the Dashboard preview, or use the real non-private Dashboard lock.
The same native shell reader count starts one helper across visible dashboards.
It uses one persistent session-bus connection to negotiate capabilities with the
running daemon. A daemon with an older capability set, an absent daemon, missing
Python library, a timeout or a lost Core owner falls back to the original local
sampler. It never activates the daemon or installs a service implicitly.

While the dashboard is open, `busctl --user monitor org.valora.Core1` shows
the lease grant, periodic renewal and sampled counters; close all lock previews
and the actual lock to see release/disconnect. For an explicit CLI diagnosis (run outside an open Dashboard to avoid creating
a second client lease), `python3 scripts/lock-metrics.py` from the extracted
source checkout prints one line per sample; Ctrl+C stops it. The helper also emits a
`source` field (`core` or `procfs`) alongside its usual local stats.
The initial leased interval is 1 s, then switches to 5 s; when another client
requests faster samples, the dashboard caps its own update cadence. On failure it
retries Core at most once per 30-second fallback window. Disk and temperature
still use local aggregate readings once per visible sample. CPU and memory are
never polled locally by the dashboard during a live Core lease.

Terminate the foreground daemon with Ctrl+C, or run
`systemctl --user stop valora-core.service` for the user unit, to return to
the local sampler. The regular installer and Nix package do not yet manage
this binary/unit; do not assume an ordinary shell rollback upgrades or reverts
an independently installed Core daemon. A matching capability must be present
for the shell client to use it.
No passwords, process arguments, network data or credentials cross this API.

## Design constraints

- The daemon runs as the logged-in user; it must not require root.
- D-Bus is the process boundary. QML remains a client, not a second owner of
  the same system state.
- Capabilities are negotiated explicitly rather than inferred from versions.
- Expensive sampling must be demand-driven and shared between clients.
- A failed optional backend must not take down the shell or unrelated services.
- Every API added after this bootstrap needs documented ownership, units,
  error behavior, cancellation and compatibility expectations.
