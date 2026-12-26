"""Exercise a live mode switch, seek and metadata changes in the desktop lyric view."""
import os
from pathlib import Path
import runpy
import shutil
import subprocess
import tempfile

fixture = runpy.run_path(str(Path(__file__).with_name("test-control-radios.py")))
source = fixture["SOURCE"]
single = fixture["singleton"]

CHECK = r"""
import QtQuick
import qs.modules.valora.config
import qs.modules.valora.services
import "ValoraLyricTiming.js" as Timing

Window {
    id: win
    width: 420
    height: 190
    visible: true

    ValoraDesktopLyrics { id: full; width: 400; height: 110 }
    ValoraDesktopLyrics { id: mini; y: 120; singleLine: true; width: 164; height: 18 }

    function check(ok, label) {
        if (!ok) {
            console.error(label)
            Qt.exit(1)
            throw Error(label)
        }
    }

    function phrase(item) {
        const label = item.children.find(child => child.objectName === "sungPhrase")
        if (label)
            return label
        for (const child of item.children) {
            const nested = phrase(child)
            if (nested)
                return nested
        }
        return null
    }

    Timer {
        running: true
        repeat: true
        interval: 60
        property int step: 0
        onTriggered: {
            switch (step++) {
            case 0:
                ValoraLyrics.displayLines = Timing.parse("[00:00]Снова прошёл тёплый дождь\n[00:04]Свет & <сон>\n[00:07]\n[00:09]Звёзды")
                ValoraMedia.position = 0.1
                break
            case 1:
                win.check(full.list && mini.line.text.includes("тёплый"), "initial timestamp")
                ValoraConfig.widgetLyricMode = "karaoke"
                break
            case 2:
                for (const face of [full, mini]) {
                    win.check(win.phrase(face).text.includes("Снова </font>прошёл"), "first highlighted word")
                }
                ValoraMedia.position = 3.9
                break
            case 3:
                win.check(win.phrase(full).text.includes("дождь</font>"), "last highlighted word")
                ValoraMedia.position = 6.9
                break
            case 4:
                win.check(win.phrase(mini).text.includes("&amp; &lt;сон&gt;"), "unescaped lyric")
                ValoraMedia.position = 7.5
                break
            case 5:
                win.check(full.index === -1 && win.phrase(full).text === "♪", "instrumental gap")
                ValoraMedia.position = 0.2
                break
            case 6:
                win.check(win.phrase(mini).text.includes("Снова </font>"), "backward seek")
                ValoraLyrics.displayLines = []
                break
            case 7:
                win.check(full.sung === null && mini.sung === null, "stale words after closing player")
                ValoraLyrics.displayLines = Timing.parse("[00:00]<00:00>Лунная <00:02>тропа")
                break
            case 8:
                win.check(win.phrase(full).text.includes("Лунная </font>тропа"), "enhanced timestamps")
                ValoraConfig.widgetLyricMode = "focus"
                break
            case 9:
                win.check(win.phrase(full).text === "Лунная тропа", "focus retained karaoke markup")
                console.log("desktop karaoke checks passed")
                Qt.quit()
            }
        }
    }
}
"""

with tempfile.TemporaryDirectory() as directory:
    folder = Path(directory)
    fixture["prepare"](folder)
    for name in ("ValoraDesktopLyrics.qml", "ValoraLyricTiming.js"):
        shutil.copy(source / name, folder)
    services = folder / "qs/modules/valora/services"
    config = services.parent / "config/ValoraConfig.qml"
    config.write_text(config.read_text().rstrip()[:-1] + 'property string widgetLyricMode: "flow"\n}')
    single(services, "ValoraMedia", """
        property bool isPlaying: false
        property bool canSeek: true
        property real position: 0
        property real length: 60
        property real playbackRate: 1
        function positionAt(t) { return position }
    """)
    single(services, "ValoraLyrics", """
        property var displayLines: []
        property bool syncedAvailable: displayLines.length > 0
    """)
    (folder / "ValoraMediaLyricsViewport.qml").write_text("""
import QtQuick
Item {
    property int lineSize
    property bool softenEdges
    property var lines
    property bool syncedAvailable
    property int syncedIndex
    property bool canSeek
    property bool dragging
    property bool flicking
    signal seekRequested(real time)
    function centerCurrentLine(smooth) {}
    function positionViewAtBeginning() {}
}
""")
    (folder / "Check.qml").write_text(CHECK)
    env = dict(os.environ, QML_IMPORT_PATH=directory, QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
    result = subprocess.run([env.get("QML", "qml"), "Check.qml"], cwd=folder, env=env, timeout=12,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    print(result.stdout, end="")
    if result.returncode or "desktop karaoke checks passed" not in result.stdout \
            or "file:///" in result.stdout or "QTextCursor" in result.stdout:
        raise SystemExit(1)
