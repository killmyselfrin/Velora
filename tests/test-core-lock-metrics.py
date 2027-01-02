"""Integration of the actual dashboard helper with the Rust Core daemon.

Run in an isolated DBus session, not a desktop bus:
  dbus-run-session -- python3 tests/test-core-lock-metrics.py core/target/debug/valora-core

--anonymous-bus is for a disposable loopback D-Bus fixture on runners where
creation of Unix sockets is denied. It changes only the test's bus factory.
"""
import argparse
import asyncio
import importlib.util
import os
from pathlib import Path
import subprocess

from dbus_next import Message, MessageType
from dbus_next.aio import MessageBus
from dbus_next.auth import AuthAnnonymous
from dbus_next.service import ServiceInterface, method

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("lock_metrics", ROOT / "scripts/lock-metrics.py")
metrics = importlib.util.module_from_spec(spec)
spec.loader.exec_module(metrics)


def check(condition, message):
    if not condition:
        raise AssertionError(message)


async def name_owner(bus):
    reply = await bus.call(Message(destination=metrics.DBUS, path=metrics.DBUS_PATH,
                                  interface=metrics.DBUS, member="GetNameOwner",
                                  signature="s", body=[metrics.BUS_NAME]))
    return reply.body[0] if reply.message_type == MessageType.METHOD_RETURN else None


async def wait_owner(bus, exists):
    for _ in range(100):
        owner = await name_owner(bus)
        if bool(owner) == exists:
            return owner
        await asyncio.sleep(.05)
    raise AssertionError("Core name ownership did not change")


class OldManager(ServiceInterface):
    def __init__(self):
        super().__init__(metrics.MANAGER)

    @method()
    def GetCapabilities(self) -> 'as':
        return ["system.cpu-times", "system.memory-snapshot"]


async def sample(queue, backend, timeout=9):
    async with asyncio.timeout(timeout):
        while True:
            data = await queue.get()
            check(data["source"] in ("core", "procfs"), "missing backend")
            check(0 <= data["ram"] <= 100 and data["memory"] >= 0, "memory bounds")
            if data["cpu"] is not None:
                check(0 <= data["cpu"] <= 100, "CPU bounds")
            if data["source"] == backend:
                return data


async def stop_task(task):
    task.cancel()
    await asyncio.wait_for(asyncio.gather(task, return_exceptions=True), 5)


async def tests(binary):
    observer = await metrics.MessageBus().connect()
    check(not await name_owner(observer), "refusing to alter an existing Core session")

    # First prove an incompatible/older service isn't used or asked for a lease.
    old = await metrics.MessageBus().connect()
    old.export(metrics.PATH, OldManager())
    await old.request_name(metrics.BUS_NAME)
    queue = asyncio.Queue()
    metrics.emit = queue.put_nowait
    fallback = asyncio.create_task(metrics.run())
    await sample(queue, "procfs")
    await stop_task(fallback)
    old.disconnect()
    await wait_owner(observer, False)

    daemon = None
    original_cpu = metrics.cpu
    original_memory = metrics.local_memory
    original_sampler = metrics.CoreSampler
    calls = []

    class InstrumentedSampler(original_sampler):
        async def system_call(self, member, signature="", body=None, expected=None):
            calls.append((member, self.bus.unique_name, tuple(body or ())))
            return await super().system_call(member, signature, body, expected)

    metrics.CoreSampler = InstrumentedSampler

    def no_local_read():
        raise AssertionError("local CPU/RAM sampler active during Core lease")

    def launch():
        return subprocess.Popen([str(binary)], stdout=subprocess.DEVNULL,
                                stderr=subprocess.DEVNULL)

    try:
        daemon = launch()
        await wait_owner(observer, True)
        metrics.cpu = metrics.local_memory = no_local_read
        client = asyncio.create_task(metrics.run())
        # Exercise the production first/steady cadence and its 15 s renew timer.
        for _ in range(4):
            await sample(queue, "core")
        await stop_task(client)
        operations = [call[0] for call in calls]
        check(operations[0] == "AcquireSamplingLease", "lease not acquired first")
        check(operations.count("RenewSamplingLease") >= 2, "lease not renewed")
        check(operations[-1] == "ReleaseSamplingLease", "lease not explicitly released")
        check(len({call[1] for call in calls}) == 1, "lease operations changed unique sender")
        while not queue.empty():
            check(queue.get_nowait()["source"] == "core", "fallback ran concurrently")

        # A stopped client leaves no CPU sampling once its last lease goes away.
        signals = asyncio.Queue()
        observer.add_message_handler(lambda message:
            signals.put_nowait(message.body) if message.message_type == MessageType.SIGNAL
            and message.interface == metrics.SYSTEM and message.member == "CpuSampled" else None)
        response = await observer.call(Message(
            destination=metrics.DBUS, path=metrics.DBUS_PATH, interface=metrics.DBUS,
            member="AddMatch", signature="s",
            body=[f"type='signal',interface='{metrics.SYSTEM}',member='CpuSampled'"]))
        check(response.message_type == MessageType.METHOD_RETURN, "signal monitor setup")
        try:
            await asyncio.wait_for(signals.get(), metrics.INTERVAL_MS / 1000 + .5)
            raise AssertionError("CPU sampler remained active after final lease release")
        except asyncio.TimeoutError:
            pass

        # The real coordinator recovers from disappearance and reconnects to a
        # new unique name. Keep the 5 s CPU cadence; shorten only fixture retry.
        metrics.cpu = original_cpu
        metrics.local_memory = original_memory
        metrics.RETRY_SECONDS = 1
        client = asyncio.create_task(metrics.run())
        await sample(queue, "core")
        old_owner = await name_owner(observer)
        daemon.terminate()
        await asyncio.to_thread(daemon.wait, 5)
        daemon = None
        await sample(queue, "procfs")
        daemon = launch()
        new_owner = await wait_owner(observer, True)
        check(new_owner != old_owner, "owner-change fixture was not a replacement")
        await sample(queue, "core")
        await stop_task(client)
    finally:
        if daemon is not None:
            daemon.terminate()
            await asyncio.to_thread(daemon.wait, 5)
        observer.disconnect()

    # Unit check for invalid counter deltas (no fabricated busy percentage).
    local = original_memory()
    check(metrics.format_sample((100, 50), (90, 40), local, "procfs")["cpu"] is None,
          "counter reset reported fake utilization")
    print("Core dashboard capability, single connection, renewal, release, owner-loss and local fallback passed")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("binary", type=Path)
    parser.add_argument("--anonymous-bus", action="store_true")
    args = parser.parse_args()
    if args.anonymous_bus:
        check(os.environ.get("DBUS_SESSION_BUS_ADDRESS", "").startswith("tcp:host=127.0.0.1,"),
              "anonymous mode requires a disposable loopback test bus")
        metrics.MessageBus = lambda: MessageBus(auth=AuthAnnonymous())
    asyncio.run(tests(args.binary.resolve()))
