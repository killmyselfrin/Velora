"""Check the real wing paths, live motion gates and the installed vector marks."""

import os
from pathlib import Path
import re
import runpy
import subprocess
import tempfile
import xml.etree.ElementTree as ET


ROOT = Path(__file__).resolve().parents[1]
WIDGET = ROOT / "modules/valora/ValoraDesktopVelaWidget.qml"
CHECK = """
import QtQuick

Window {
    id: win
    visible: true
    width: 240
    height: 200
    ValoraDesktopVelaWidget { id: vela; anchors.centerIn: parent; flutter: true }

    function check(ok, label) {
        if (!ok) {
            probe.stop()
            console.error(label)
            Qt.exit(1)
            throw Error(label)
        }
    }

    Timer {
        id: probe
        interval: 130
        repeat: true
        running: true
        property int step: 0

        onTriggered: {
            switch (++step) {
            case 1:
                win.check(!vela.animating && !vela.fold, "motion should start disabled")
                ValoraMotion.transformMotionEnabled = true
                break
            case 2:
                win.check(vela.animating && vela.beat > 0 && vela.fold > 0 && vela.trailingFold > 0,
                          "the two pairs of wings did not open")
                vela.airborne = true
                vela.effort = 1
                vela.tilt = -24
                break
            case 3:
                win.check(vela.fold < 80 && vela.trailingFold < 80, "invalid wing travel")
                vela.visible = false
                break
            case 4:
                win.check(!vela.animating && !vela.fold && !vela.trailingFold, "hidden wings still moving")
                vela.visible = true
                break
            case 5:
                win.check(vela.animating, "flight did not resume")
                ValoraMotion.transformMotionEnabled = false
                break
            case 6:
                win.check(!vela.animating && !vela.fold && !vela.trailingFold, "motion gate failed")
                ValoraMotion.transformMotionEnabled = true
                vela.flutter = false
                probe.interval = 420
                break
            case 7:
                win.check(!vela.animating && !vela.fold && !vela.trailingFold, "perched wings did not settle")
                vela.airborne = false
                vela.wake("return")
                win.check(vela.greetingActive && vela.animating, "return cue did not acknowledge a completed event")
                probe.interval = 110
                break
            case 8:
                win.check(vela.greetingActive && vela.fold > 0, "return cue did not move wings")
                vela.visible = false
                win.check(!vela.greetingActive && !vela.animating && !vela.fold, "hidden cue retained animation")
                vela.wake("return")
                win.check(!vela.greetingActive, "hidden instance accepted a cue")
                vela.visible = true
                ValoraMotion.transformMotionEnabled = false
                vela.wake("return")
                win.check(!vela.greetingActive, "reduced motion accepted a return cue")
                ValoraMotion.transformMotionEnabled = true
                vela.wake("return")
                probe.interval = 1300
                break
            case 9:
                win.check(!vela.greetingActive && !vela.animating && !vela.fold && !vela.trailingFold,
                          "return cue did not return to idle")
                vela.externalClock = true
                vela.airborne = true
                vela.flutter = true
                win.check(vela.animating && !vela.localClockRunning, "flight started a duplicate frame clock")
                const previousBeat = vela.beat
                // The caller supplies real elapsed seconds, at different refresh rates.
                for (let i = 0; i < 12; i++) vela.advanceStroke(1 / 120)
                win.check(vela.beat !== previousBeat && vela.fold > 0, "external clock did not drive wings")
                vela.motionAllowed = false
                const stoppedBeat = vela.beat
                vela.advanceStroke(1 / 60)
                win.check(!vela.animating && vela.beat === stoppedBeat && !vela.fold,
                          "covered flight still animated")
                vela.motionAllowed = true
                vela.externalClock = false
                win.check(vela.localClockRunning, "standalone clock did not restore")
                probe.stop()
                console.log("Vela motion checks passed")
                Qt.quit()
            }
        }
    }
}
"""


def check_paths():
    paths = re.findall(r'PathSvg \{ path: "([^"]+)"', WIDGET.read_text())
    assert len(set(paths)) == 4
    for name in ("valora.svg", "valora-settings.svg"):
        svg = ET.parse(ROOT / "assets/icons" / name)
        assert [node.attrib["d"] for node in svg.findall(".//{*}path")] == paths, name
        assert len(svg.findall(".//{*}use")) == 2, name


if __name__ == "__main__":
    check_paths()
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp)
        runpy.run_path(str(Path(__file__).with_name("test-control-radios.py")))["prepare"](folder)
        (folder / "Check.qml").write_text(CHECK)
        env = dict(os.environ, QML_IMPORT_PATH=tmp, QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
        result = subprocess.run([env.get("QML", "qml"), "Check.qml"], cwd=folder, env=env,
                                timeout=10, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        print(result.stdout, end="")
        if result.returncode or "Vela motion checks passed" not in result.stdout or "file:///" in result.stdout:
            raise SystemExit(1)
