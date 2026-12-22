"""Check the real QML clock at a simulated minute boundary and after hiding."""

import os
from pathlib import Path
import shutil
import subprocess
import tempfile

CHECK = """
import QtQuick

Item {
    ValoraTimeSource { id: clock }
    // The calendar may read the clock while its precision is still being bound.
    property string label: display.formatted(true)
    ValoraTimeSource { id: display; running: true; seconds: true }

    function check(ok, label) {
        if (!ok) {
            console.error(label)
            Qt.exit(1)
            throw Error(label)
        }
    }

    Component.onCompleted: {
        display.running = false
        display.now = new Date(2026, 11, 22, 16, 5, 9)
        check(label === "16:05:09", "calendar lost 24-hour seconds")
        check(display.formatted(false) === "4:05:09 PM", "calendar lost 12-hour seconds")
        display.seconds = false
        check(label === "16:05", "calendar precision did not react")
        check(display.formatted(false) === "4:05 PM", "calendar lost 12-hour time")
        clock.running = true
        clock.now = new Date(59950)
        check(clock.interval === 50, "missed next minute boundary")
    }

    Timer {
        interval: 200
        running: true
        onTriggered: {
            check(clock.now.getTime() > 60000, "minute tick did not refresh")
            clock.seconds = true
            clock.now = new Date(1510)
            check(clock.interval === 490, "missed next second boundary")
            clock.running = false
            clock.now = new Date(0)
            clock.running = true
            check(Math.abs(Date.now() - clock.now.getTime()) < 1000, "stale after resuming")
            console.log("clock checks passed")
            Qt.quit()
        }
    }
}
"""

if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as folder:
        source = Path(__file__).resolve().parents[1] / "modules/valora/ValoraTimeSource.qml"
        shutil.copy(source, folder)
        (Path(folder) / "Check.qml").write_text(CHECK)
        env = dict(os.environ, QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software", LC_ALL="C.UTF-8")
        result = subprocess.run([env.get("QML", "qml"), "Check.qml"], cwd=folder, env=env,
                                timeout=10, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        print(result.stdout, end="")
        if (result.returncode or "clock checks passed" not in result.stdout
                or "file:///" in result.stdout or "Binding loop" in result.stdout):
            raise SystemExit(1)
