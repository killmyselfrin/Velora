"""Use the real bar viewport and buttons with software Qt and a crowded tray."""
import importlib.util
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("radio_fixture", HERE / "test-control-radios.py")
fixture = importlib.util.module_from_spec(spec)
spec.loader.exec_module(fixture)

CHECK = """
import QtQuick
import QtQuick.Layouts

Window {
    id: win
    width: 650
    height: 100
    visible: true

    ValoraBarViewport {
        id: viewport
        width: 212
        height: 44
        naturalWidth: buttons.implicitWidth
        alignRight: true

        RowLayout {
            id: buttons
            anchors.fill: parent
            spacing: 5
            Repeater {
                id: controls
                model: 12
                ValoraIconButton {
                    icon: "tune"
                    buttonSize: 36
                    idleColor: ValoraTheme.surfaceRaised
                }
            }
        }
    }

    function check(ok, label) {
        if (!ok) {
            console.error(label)
            Qt.exit(1)
            throw Error(label)
        }
    }

    function reachable(i) {
        const button = controls.itemAt(i)
        const rect = button.mapToItem(viewport, Qt.rect(0, 0, button.width, button.height))
        check(rect.width >= 32 && rect.left >= viewport.gutter - 0.6
              && rect.right <= viewport.width - viewport.gutter + 0.6, "clipped button " + i)
    }

    Timer {
        running: true
        repeat: true
        interval: 60
        property int step: 0
        onTriggered: {
            switch (step++) {
            case 0:
                win.check(viewport.overflow && viewport.offset === viewport.last, "wrong initial edge")
                win.reachable(11)
                viewport.page(-1)
                win.check(viewport.offset < viewport.last, "cannot page back")
                for (const index of [0, 1, 4, 8, 11]) {
                    controls.itemAt(index).forceActiveFocus()
                    win.reachable(index)
                }
                viewport.width = 530
                break
            case 1:
                win.check(!viewport.overflow && viewport.offset === 0, "orphan offset after resize")
                win.reachable(0)
                win.reachable(11)
                viewport.width = 180
                break
            case 2:
                win.reachable(11)
                viewport.alignRight = false
                win.reachable(0)
                controls.model = 4
                ValoraTheme.surfaceRaised = "#222230"
                ValoraTheme.textMuted = "#dedde8"
                break
            case 3: {
                win.check(!viewport.overflow, "tray reduction left empty pages")
                ValoraMotion.micro = 450
                ValoraMotion.transformMotionEnabled = true
                // Some offscreen backends park the mouse over the first
                // button on startup. Exercise the idle ink and fill.
                const button = buttons.children.find(item => item.icon === "tune" && !item.hovered)
                const glyph = button.children.find(item => item.text === "tune")
                ValoraTheme.surfaceRaised = "#f3f1ef"
                ValoraTheme.textMuted = "#494852"
                win.check(button.color === ValoraTheme.surfaceRaised && glyph.color === ValoraTheme.textMuted,
                          "light theme faded through illegible grey")
                ValoraTheme.surfaceRaised = "#20202d"
                ValoraTheme.textMuted = "#bbbacc"
                win.check(button.color === ValoraTheme.surfaceRaised && glyph.color === ValoraTheme.textMuted,
                          "dark theme faded through illegible grey")
                ValoraTheme.surfaceRaised = "#393948"
                win.check(button.color !== ValoraTheme.surfaceRaised, "local feedback no longer interpolates")
                console.log("bar overflow and theme switch passed")
                Qt.quit()
            }
            }
        }
    }
}
"""

with tempfile.TemporaryDirectory() as directory:
    folder = Path(directory)
    fixture.prepare(folder)
    shutil.copy(fixture.SOURCE / "ValoraBarViewport.qml", folder)
    (folder / "Check.qml").write_text(CHECK)
    env = dict(os.environ, QML_IMPORT_PATH=directory, QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
    result = subprocess.run([env.get("QML", "qml"), "Check.qml"], cwd=folder, env=env, timeout=12,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    print(result.stdout, end="")
    if result.returncode or "bar overflow and theme switch passed" not in result.stdout or "file:///" in result.stdout:
        raise SystemExit(1)
