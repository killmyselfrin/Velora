"""Integration test using Quickshell's real server on a disposable D-Bus.

Run with python3 tests/check-notifications.py on an Arch test system.
"""
from contextlib import contextmanager
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
INTERFACE = "org.freedesktop.Notifications"
SHELL = """
import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.valora.services

ShellRoot {
    IpcHandler {
        target: "test"
        function snapshot(): string {
            const n = ValoraNotifications
            return JSON.stringify({ready: n.historyLoaded, unread: n.unread,
                popups: n.popupList.length, live: n.list.length, apps: n.appNameList,
                history: n.history.map(item => [item.summary, item.urgency, item.actions.length])})
        }
        function quiet(): void { ValoraNotifications.silent = true }
        function feedback(): void { ValoraNotifications.transientMessage("Private preview", "Secret") }
        function read(): void { ValoraNotifications.markAllRead() }
        function clear(): void { ValoraNotifications.discardAllNotifications() }
        function invoke(): void {
            ValoraNotifications.attemptInvokeAction(ValoraNotifications.list[0].notificationId, "open")
        }
    }
    Component.onCompleted: console.log("Notifications", ValoraNotifications.historyLoaded)
}
"""


def wait_for(predicate):
    timeout = time.monotonic() + 5
    while time.monotonic() < timeout:
        if predicate():
            return
        time.sleep(0.04)
    raise AssertionError(f"Timed out: {predicate}")


def bus(method, *args):
    return subprocess.check_output(["gdbus", "call", "--session", "--dest", INTERFACE,
                                    "--object-path", "/org/freedesktop/Notifications",
                                    "--method", INTERFACE + "." + method, *args], text=True, timeout=4)


def notify(title, old=0, transient=False, resident=False, duration=0, app="Files"):
    flags = "{'urgency': <byte 2>, 'transient': <%s>, 'resident': <%s>}" % (
        str(transient).lower(), str(resident).lower())
    value = bus("Notify", app, str(old), "", title, "Details", "['open','Open']", flags, str(duration))
    return int(re.search(r"uint32 (\d+)", value)[1])


def exercise(folder):
    source = ROOT / "modules/valora"
    services = folder / "modules/valora/services"
    services.mkdir(parents=True)
    shutil.copytree(source / "config", services.parent / "config")
    shutil.copy2(source / "services/ValoraNotifications.qml", services)
    (services / "qmldir").write_text("singleton ValoraNotifications 1.0 ValoraNotifications.qml\n")
    shell = folder / "shell.qml"
    shell.write_text(SHELL)
    log = folder / "log"
    saved = folder / "config/valora/notifications.json"
    os.environ.update(QT_QPA_PLATFORM="offscreen", XDG_RUNTIME_DIR=str(folder / "run"),
                      XDG_CONFIG_HOME=str(folder / "config"), XDG_CACHE_HOME=str(folder / "cache"),
                      XDG_STATE_HOME=str(folder / "state"))
    (folder / "run").mkdir(mode=0o700)
    qs = ["quickshell", "-p", str(shell)]

    def ipc(action="snapshot"):
        result = subprocess.check_output([*qs, "ipc", "call", "test", action], text=True, timeout=4)
        return json.loads(result) if action == "snapshot" else None

    @contextmanager
    def server():
        with log.open("w") as out:
            proc = subprocess.Popen(qs, stdout=out, stderr=out)
            try:
                wait_for(lambda: "Configuration Loaded" in log.read_text())
                wait_for(lambda: ipc()["ready"])
                yield
            except BaseException:
                print(log.read_text()[-2000:], file=sys.stderr)
                raise
            finally:
                proc.terminate()
                proc.wait(timeout=5)
        for error in ("TypeError:", "ReferenceError:", "Binding loop", "dropped operation"):
            assert error not in log.read_text(), log.read_text()

    with server():
        ticket = notify("First")
        assert ipc()["history"] == [["First", "critical", 1]]
        assert notify("Replaced", old=ticket) == ticket
        wait_for(lambda: ipc()["history"] == [["Replaced", "critical", 1]])
        assert ipc()["unread"] == 1
        bus("CloseNotification", str(ticket))
        assert ipc()["unread"] == ipc()["live"] == 0
        notify("Action")
        ipc("invoke")
        assert not ipc()["history"]
        ticket = notify("Resident", resident=True)
        ipc("invoke")
        assert ipc()["live"] == 1
        ipc("read")
        assert ipc()["unread"] == 0
        notify("Only a popup", transient=True, duration=230)
        assert ipc()["live"] == 2
        wait_for(lambda: ipc()["live"] == 1)
        ipc("feedback")
        wait_for(lambda: saved.exists() and len(json.loads(saved.read_text())) == 1)
        assert "Private preview" not in saved.read_text() and "Secret" not in saved.read_text()
        ipc("quiet")
        notify("Inhibited", transient=True)
        assert ipc()["popups"] == 0 and ipc()["live"] == 1
        notify("Silent", app="constructor")
        assert ipc()["unread"] == 1 and "constructor" in ipc()["apps"]
        wait_for(lambda: len(json.loads(saved.read_text())) == 2)

    with server():
        assert ipc()["history"] == [["Resident", "critical", 0], ["Silent", "critical", 0]]
        assert ipc()["unread"] == ipc()["popups"] == 0
        notify("Live")
        assert ipc()["unread"] == 1
        ipc("clear")
        wait_for(lambda: json.loads(saved.read_text()) == [])
        for i in range(105):
            notify(f"Entry {i}")
        ipc("feedback")
        report = ipc()
        assert report["live"] == 101 and report["unread"] == len(report["history"]) == 100
        assert report["history"][0][0] == "Entry 5" and report["history"][-1][0] == "Entry 104"
        wait_for(lambda: len(json.loads(saved.read_text())) == 100)
        assert "Private preview" not in saved.read_text()

    # Upgrading a profile must not prune messages that predate bounded history.
    saved.write_text(json.dumps([{"notificationId": i + 1, "summary": f"Legacy {i}"} for i in range(120)]))
    with server():
        assert ipc()["unread"] == 0 and len(ipc()["history"]) == 120
        ticket = notify("Current")
        wait_for(lambda: len(json.loads(saved.read_text())) == 121)
        bus("CloseNotification", str(ticket))
        wait_for(lambda: len(json.loads(saved.read_text())) == 120)
    with server():
        assert len(ipc()["history"]) == 120
        ipc("clear")
        wait_for(lambda: json.loads(saved.read_text()) == [])

    saved.write_text("{invalid")
    with server():
        notify("Do not overwrite a damaged history")
        time.sleep(0.3)
        assert saved.read_text() == "{invalid"
        ipc("clear")
        wait_for(lambda: json.loads(saved.read_text()) == [])


if __name__ == "__main__":
    if sys.argv[1:] != ["--private-session"]:
        raise SystemExit(subprocess.call(["dbus-run-session", "--", sys.executable, __file__, "--private-session"]))
    with tempfile.TemporaryDirectory() as tmp:
        exercise(Path(tmp))
    print("Notification replacement, actions, quiet mode, restart, retention and invalid history passed")
