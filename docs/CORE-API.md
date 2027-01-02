# Valora Core D-Bus API

The API is experimental. The authoritative initial introspection description
is `core/dbus/org.valora.Core1.xml`.

## Connection

| Item | Value |
|---|---|
| Bus | User session bus |
| Bus name | `org.valora.Core1` |
| Object | `/org/valora/Core1` |
| Interface | `org.valora.Core1.Manager` |

## Methods

### `Ping() -> s`

Returns `pong` when the daemon is responsive.

### `GetVersion() -> s`

Returns the daemon package version.

### `GetCapabilities() -> as`

Returns the implemented capability identifiers. The first release advertises:

- `manager.ping`
- `manager.version`
- `manager.capabilities`
- `system.memory-snapshot`
- `system.uptime`
- `system.cpu-count`
- `system.cpu-times`
- `system.cpu-sampling-lease` (lease ownership and CPU signal contract below)

Clients must treat this list as authoritative. Planned functionality must not
be advertised before it exists.

## Compatibility

The `Core1` namespace identifies the first API generation. The API is
experimental and may change before the first stable release. Consumers should
check capabilities instead of comparing version strings.

## System interface

Object path: `/org/valora/Core1/System`

Interface: `org.valora.Core1.System`

### `GetMemorySnapshot() -> (t, t, t)`

Returns total, available and used memory in bytes. Values are read from
`/proc/meminfo` on demand. The used value is calculated as total minus
available, not total minus free.

### `GetUptimeSeconds() -> t`

Returns whole system uptime seconds from `/proc/uptime`.

### `GetCpuCount() -> u`

Returns the logical CPU count available to the daemon process, respecting its
current CPU affinity.

### `GetCpuTimes() -> (t, t, t, t, t, t, t, t)`

Returns aggregate cumulative CPU counters from the first `cpu` row in
`/proc/stat`, in this order: user, nice, system, idle, iowait, irq, softirq,
steal. These are cumulative USER_HZ ticks, not percentages. Clients calculate utilization
from the delta between two snapshots and should handle counter resets or
wraparound defensively.

These snapshot calls do not start a polling loop.

### CPU sampling lease capability

`AcquireSamplingLease(s group, u interval_ms) -> (s lease_id, u effective_interval_ms)`
accepts the `cpu` group and intervals from 250 to 10000 milliseconds.
`RenewSamplingLease(s lease_id, u interval_ms)` returns the same lease and
current effective interval. `ReleaseSamplingLease(s lease_id) -> b` releases it
(or returns false if already absent). Only its owning connection can renew or
release a lease, and its unique bus sender is taken from the message header.
Leases expire after 30 seconds; clients renew before then and disconnect or release
when their last reader closes.

`CpuSampled(u interval_ms, t user, t nice, t system, t idle, t iowait,
t irq, t softirq, t steal)` broadcasts cumulative CPU counters at the fastest
active lease interval. No CPU sampling timer runs in the absence of leases.
The client must retain its connection, not acquire a lease in a short-lived
`busctl call` process. The effective interval may change as other clients join.
The optional lock client checks both manager capabilities and the current service
unique owner; it never trusts an earlier owner's signal after the name changes.

Memory snapshots remain on demand; the shared CPU sampler does not poll memory.
This integration does not move process metrics, hardware access or session
control into Core.
