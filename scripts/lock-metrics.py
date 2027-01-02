"""One demand-driven lock dashboard sampler, optionally using Valora Core.

The shell launches exactly one instance while any lock/dashboard preview has
readers. The optional D-Bus client owns a lease on one persistent connection;
the procfs loop runs only when that connection has no live lease.
"""
import asyncio
import json
import shutil
import signal
import time
from pathlib import Path

BUS_NAME = "org.valora.Core1"
MANAGER = BUS_NAME + ".Manager"
SYSTEM = BUS_NAME + ".System"
PATH = "/org/valora/Core1"
SYSTEM_PATH = PATH + "/System"
DBUS = "org.freedesktop.DBus"
DBUS_PATH = "/org/freedesktop/DBus"
CAPABILITIES = {"system.cpu-sampling-lease", "system.cpu-times", "system.memory-snapshot"}
INTERVAL_MS = 5000
INITIAL_INTERVAL_MS = 1000
RENEW_SECONDS = 15
RETRY_SECONDS = 30
CALL_TIMEOUT = 1.5

try:
    from dbus_next import Message, MessageType
    from dbus_next.aio import MessageBus
except ImportError:
    MessageBus = None


def cpu():
    values = list(map(int, Path('/proc/stat').read_text().splitlines()[0].split()[1:9]))
    return sum(values), sum(values[3:5])


def temperature():
    for zone in Path('/sys/class/thermal').glob('thermal_zone*'):
        try:
            if zone.joinpath('type').read_text().strip() in ('x86_pkg_temp', 'cpu-thermal', 'cpu_thermal'):
                return round(int(zone.joinpath('temp').read_text()) / 1000)
        except (OSError, ValueError):
            continue
    for hw in Path('/sys/class/hwmon').glob('hwmon*'):
        try:
            if hw.joinpath('name').read_text().strip() in ('k10temp', 'coretemp', 'zenpower'):
                return round(int(hw.joinpath('temp1_input').read_text()) / 1000)
        except (OSError, ValueError):
            continue
    return None


def local_memory():
    mem = {p[0]: int(p[1]) * 1024 for line in Path('/proc/meminfo').read_text().splitlines()
           if (p := line.split())[0] in ('MemTotal:', 'MemAvailable:')}
    total = mem['MemTotal:']
    available = min(total, mem['MemAvailable:'])
    return total, available, total - available


def counters(values):
    if len(values) != 8 or any(value < 0 for value in values):
        raise ValueError("invalid CPU counters")
    return sum(values), sum(values[3:5])


def format_sample(previous, current, memory, source):
    total_delta = current[0] - previous[0]
    idle_delta = current[1] - previous[1]
    total, available, used = memory
    if total <= 0 or available < 0 or used < 0 or available + used != total:
        raise ValueError("invalid memory snapshot")
    # Counter reset, wrapping or anomalous iowait must not display 100%.
    busy = None if total_delta <= 0 or not 0 <= idle_delta <= total_delta else (
        round(100 * (total_delta - idle_delta) / total_delta))
    disk = shutil.disk_usage('/')
    return dict(cpu=busy, memory=round(used / 1073741824, 1),
                ram=round(100 * used / total),
                disk=round(100 * disk.used / disk.total), temp=temperature(),
                source=source)


def emit(data):
    print(json.dumps(data), flush=True)


class CoreUnavailable(RuntimeError):
    pass


class CoreSampler:
    """A unique-name pinned client; never starts the service via bus activation."""

    def __init__(self):
        self.bus = None
        self.owner = ""
        self.lease = ""
        self.samples = asyncio.Queue(maxsize=1)
        self.owner_lost = asyncio.Event()
        self.effective_interval = INTERVAL_MS

    async def call(self, destination, path, interface, member, signature="", body=None,
                   expected=None):
        reply = await asyncio.wait_for(self.bus.call(Message(
            destination=destination, path=path, interface=interface,
            member=member, signature=signature, body=body or [])), CALL_TIMEOUT)
        if reply.message_type != MessageType.METHOD_RETURN:
            raise CoreUnavailable(member + " failed")
        if expected is not None and reply.signature != expected:
            raise CoreUnavailable(member + " returned an incompatible signature")
        return reply.body

    async def dbus_call(self, member, signature="", body=None, expected=None):
        return await self.call(DBUS, DBUS_PATH, DBUS, member, signature, body, expected)

    async def system_call(self, member, signature="", body=None, expected=None):
        return await self.call(self.owner, SYSTEM_PATH, SYSTEM, member,
                               signature, body, expected)

    def signal_handler(self, message):
        if message.message_type != MessageType.SIGNAL:
            return
        if (message.sender == DBUS and message.path == DBUS_PATH
                and message.interface == DBUS and message.member == "NameOwnerChanged"
                and message.signature == "sss" and message.body[0] == BUS_NAME
                and message.body[1] == self.owner and message.body[2] != self.owner):
            self.owner_lost.set()
        if (message.sender == self.owner and message.path == SYSTEM_PATH
                and message.interface == SYSTEM and message.member == "CpuSampled"
                and message.signature == "utttttttt"):
            if self.samples.full():
                self.samples.get_nowait()
            self.samples.put_nowait(counters(message.body[1:]))

    async def setup(self):
        if MessageBus is None:
            raise CoreUnavailable("optional D-Bus client unavailable")
        self.bus = MessageBus()
        await asyncio.wait_for(self.bus.connect(), CALL_TIMEOUT)
        self.owner = (await self.dbus_call("GetNameOwner", "s", [BUS_NAME], "s"))[0]
        if not self.owner.startswith(":"):
            raise CoreUnavailable("invalid Core owner")
        capabilities = (await self.call(self.owner, PATH, MANAGER, "GetCapabilities",
                                        expected="as"))[0]
        if not CAPABILITIES.issubset(capabilities):
            raise CoreUnavailable("CPU lease capability unavailable")
        self.bus.add_message_handler(self.signal_handler)
        await self.dbus_call("AddMatch", "s", [
            f"type='signal',sender='{self.owner}',path='{SYSTEM_PATH}',"
            f"interface='{SYSTEM}',member='CpuSampled'"], "")
        await self.dbus_call("AddMatch", "s", [
            f"type='signal',sender='{DBUS}',interface='{DBUS}',"
            f"member='NameOwnerChanged',arg0='{BUS_NAME}'"], "")
        # Close the race between resolving the owner and installing the
        # owner-change match. Never acquire from a retired but still live peer.
        if self.owner_lost.is_set() or (await self.dbus_call(
                "GetNameOwner", "s", [BUS_NAME], "s"))[0] != self.owner:
            raise CoreUnavailable("Core owner changed during negotiation")
        self.lease, self.effective_interval = await self.system_call(
            "AcquireSamplingLease", "su", ["cpu", INITIAL_INTERVAL_MS], "su")
        if not self.lease or not 250 <= self.effective_interval <= 10_000:
            raise CoreUnavailable("invalid CPU lease grant")
        initial = await self.system_call("GetCpuTimes", expected="tttttttt")
        return counters(initial)

    async def next_sample(self):
        sample = asyncio.create_task(self.samples.get())
        lost = asyncio.create_task(self.owner_lost.wait())
        try:
            done, _ = await asyncio.wait(
                [sample, lost], timeout=max(INTERVAL_MS, self.effective_interval) / 1000 + 2,
                return_when=asyncio.FIRST_COMPLETED)
            if lost in done or sample not in done:
                raise CoreUnavailable("CPU signal unavailable")
            return sample.result()
        finally:
            for task in (sample, lost):
                if not task.done():
                    task.cancel()
            await asyncio.gather(sample, lost, return_exceptions=True)

    async def run(self):
        try:
            previous = await self.setup()
            deadline = time.monotonic() + RENEW_SECONDS
            # External clients may request a faster shared cadence. Consume the
            # latest sample but update the lock at its own requested cadence.
            next_output = time.monotonic() + INITIAL_INTERVAL_MS / 1000
            first = True
            while True:
                current = await self.next_sample()
                now = time.monotonic()
                if now >= deadline or (first and now + 0.050 >= next_output):
                    renewed, effective = await self.system_call(
                        "RenewSamplingLease", "su", [self.lease, INTERVAL_MS], "su")
                    if renewed != self.lease or not 250 <= effective <= 10_000:
                        raise CoreUnavailable("invalid CPU lease renewal")
                    self.effective_interval = effective
                    deadline = now + RENEW_SECONDS
                # Allow small scheduler jitter without skipping an entire sample.
                if now + 0.050 < next_output:
                    continue
                memory = await self.system_call("GetMemorySnapshot", expected="ttt")
                if self.owner_lost.is_set():
                    raise CoreUnavailable("Core owner changed")
                emit(format_sample(previous, current, memory, "core"))
                previous = current
                first = False
                next_output = now + INTERVAL_MS / 1000
        finally:
            if self.bus is not None:
                if self.lease:
                    try:
                        await self.system_call("ReleaseSamplingLease", "s", [self.lease], "b")
                    except Exception:
                        # Disconnect and the daemon's monotonic TTL are independent
                        # cleanup paths if the service disappeared or the bus failed.
                        pass
                self.bus.disconnect()


async def local_loop(seconds=None):
    """The existing single procfs sampler, yielding to Core retry periodically."""
    started = time.monotonic()
    previous = cpu()
    await asyncio.sleep(.25)
    while True:
        current = cpu()
        emit(format_sample(previous, current, local_memory(), "procfs"))
        previous = current
        if seconds is not None and time.monotonic() - started + INTERVAL_MS / 1000 >= seconds:
            await asyncio.sleep(max(0, seconds - (time.monotonic() - started)))
            return
        await asyncio.sleep(INTERVAL_MS / 1000)


async def run():
    # Missing optional client immediately retains the original procfs loop.
    # With a client, capability negotiation is bounded; a live lease is the
    # only active CPU source.
    if MessageBus is None:
        await local_loop()
        return
    while True:
        try:
            await CoreSampler().run()
        except Exception:
            # Optional backend errors must not affect lock authentication or
            # the other widgets, and no secret/session identifiers are logged.
            await local_loop(RETRY_SECONDS)


async def main():
    task = asyncio.create_task(run())
    loop = asyncio.get_running_loop()
    for sig in (signal.SIGTERM, signal.SIGINT):
        loop.add_signal_handler(sig, task.cancel)
    try:
        await task
    except asyncio.CancelledError:
        pass
    except BrokenPipeError:
        pass


if __name__ == '__main__':
    asyncio.run(main())
