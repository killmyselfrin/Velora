"""Exercise the cover extractor and the real QML cache without a network or a player."""
from pathlib import Path
import os
import re
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "scripts/cover-accent.py"


def extract(source):
    return subprocess.run([sys.executable, str(SCRIPT), "--stdin"], input=source + "\n",
                          capture_output=True, timeout=5, text=True)


with tempfile.TemporaryDirectory() as directory:
    folder = Path(directory)
    cover = folder / "Тест cover.ppm"
    cover.write_bytes(b"P6\n2 2\n255\n" + bytes([39, 183, 142]) * 4)
    accent = extract(cover.as_uri())
    assert accent.returncode == 0 and re.fullmatch(r"#[a-fA-F0-9]{6}\n", accent.stdout), accent
    for source in ("", "file:///missing\nsecond", "data:" + "a" * 8300, folder.as_uri()):
        invalid = extract(source)
        assert invalid.returncode == 1 and not invalid.stdout and not invalid.stderr, invalid

    # Replace the process boundary only. The test owns delivery order, which
    # lets it switch tracks while the previous cover is still in flight.
    service = (ROOT / "modules/valora/services/ValoraCoverAccent.qml").read_text()
    service = "\n".join(line for line in service.splitlines() if not line.startswith(
        ("import Quickshell", "pragma Singleton")))
    (folder / "Colors.qml").write_text(service.replace("Singleton {", "Item {", 1))
    (folder / "qmldir").write_text("singleton Quickshell 1.0 Quickshell.qml\n")
    (folder / "Quickshell.qml").write_text("""
pragma Singleton
import QtQuick
QtObject { function shellPath(name) { return name } }
""")
    (folder / "StdioCollector.qml").write_text("import QtQuick\nQtObject { property string text }\n")
    (folder / "Process.qml").write_text("""
import QtQuick
Item {
    property bool stdinEnabled
    property bool running
    property var stdout
    property var command: []
    property string input
    property int launches
    signal exited(int exitCode, int exitStatus)
    function exec(cmd) { running = true; command = cmd; launches++ }
    function write(text) { if (stdinEnabled) input = text }
    function finish(output) { running = false; stdout.text = output; exited(0, 0) }
}
""")
    (folder / "Check.qml").write_text(r"""
import QtQuick
Colors {
    id: colors
    readonly property Item worker: children.find(item => item instanceof Process) ?? null
    function check(ok, label) {
        if (!ok) { console.error(label); Qt.exit(1); throw Error(label) }
    }
    Timer {
        running: true
        interval: 1
        onTriggered: {
            const privateUrl = "file:///home/test/Private%20track.jpeg"
            colors.artwork = privateUrl
            colors.startExtraction()
            colors.check(colors.busy && colors.worker.input === privateUrl + "\n"
                && colors.worker.command.join(" ") === "python3 scripts/cover-accent.py --stdin",
                "cover source exposed in arguments or lost from stdin")
            colors.artwork = "file:///second.jpg"
            colors.worker.finish("#7391ef\n")
            colors.check(!colors.available && colors.cache.size === 1, "stale accent replaced new track")
            colors.startExtraction()
            colors.worker.finish("#001122\n")
            colors.check(colors.accentHex === "#001122", "wrong active color")
            colors.artwork = privateUrl
            colors.check(colors.accentHex === "#7391ef" && colors.worker.launches === 2, "cache miss")
            colors.artwork = ""
            colors.check(!colors.available && !colors.busy, "hidden overlay kept an active color")
            for (let i = 0; i < 80; ++i) colors.applyResult("file:///cover" + i, "#123456")
            colors.check(colors.cache.size === 32 && !colors.cache.has(privateUrl)
                && colors.cache.has("file:///cover79"), "long playlists must evict old covers")
            colors.artwork = "data:" + "x".repeat(9000)
            colors.startExtraction()
            colors.check(colors.worker.launches === 2, "unbounded data URI reached the process")
            console.log("cover cache passed")
            Qt.quit()
        }
    }
}
""")
    env = dict(os.environ, QML_IMPORT_PATH=directory, QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
    result = subprocess.run([env.get("QML", "qml"), "Check.qml"], cwd=folder, env=env, timeout=10,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    print(result.stdout, end="")
    if result.returncode or "cover cache passed" not in result.stdout or "file:///" in result.stdout:
        raise SystemExit(1)
