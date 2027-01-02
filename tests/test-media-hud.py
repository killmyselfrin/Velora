"""Run the real player HUD in Qt with deterministic artwork and playback fixtures."""
import importlib.util
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

SCRIPTS = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("radio_fixture", SCRIPTS / "test-control-radios.py")
fixture = importlib.util.module_from_spec(spec)
spec.loader.exec_module(fixture)

CHECK = """
import QtQuick

Window {
    id: scene
    width: 540
    height: 126
    visible: true
    color: "#161925"

    ValoraMediaPlayerHud {
        id: hud
        anchors.centerIn: parent
        width: scene.width - 18
        height: implicitHeight
        mediaAvailable: true
        playing: true
        canSeek: true
        canRaise: true
        canGoPrevious: true
        canTogglePlaying: true
        canGoNext: true
        volumeSupported: true
        playerCount: 2
        progress: 0.41
        volume: 0.64
        artUrl: Qt.resolvedUrl("cover.svg")
        accent: "#d8a1be"
        playerName: "Local Player"
        title: "<i>Night Garden</i>"
        artist: "Valora Sessions"
        album: "Nocturne"
        elapsedText: "1:42"
        remainingText: "−2:19"
        onSeekRequested: ratio => scene.seekRatio = ratio
    }

    property real seekRatio: -1
    property int trackActions: 0
    property int commits: 0

    ValoraControlCenterMediaCard {
        id: card
        visible: false
        width: 304
        height: implicitHeight
        mediaAvailable: true
        canGoNext: true
        canTogglePlaying: true
        hasDuration: true
        canSeek: true
        title: "<i>После дождя на улицах города</i>"
        subtitle: "Астра и летний оркестр"
        artUrl: hud.artUrl
        playerName: "Local Player"
        totalText: "1:03:58"
        elapsedText: "1:00:15"
        onNextRequested: scene.trackActions++
        onSeekRequested: ratio => { scene.seekRatio = ratio; scene.commits++ }
    }

    function descendants(parent) {
        let all = []
        for (const child of parent.children)
            all = all.concat(child, descendants(child))
        return all
    }

    function lookup(item, name) {
        if (item.objectName === name)
            return item
        for (const child of item.children) {
            const match = lookup(child, name)
            if (match)
                return match
        }
        return null
    }

    function check(ok, label) {
        if (!ok) {
            console.error(label)
            Qt.exit(1)
            throw Error(label)
        }
    }

    Timer {
        repeat: true
        running: true
        interval: 70
        property int step: 0
        property int loadTicks: 0
        onTriggered: {
            const art = scene.lookup(hud, "mediaHudArtwork")
            const cover = scene.lookup(hud, "mediaHudCover")
            const fallback = scene.lookup(hud, "mediaHudCoverFallback")
            const meter = scene.lookup(hud, "mediaHudProgress")
            const title = scene.lookup(hud, "mediaHudTrackTitle")
            const contents = scene.descendants(card)
            const preview = contents.find(item => item instanceof ValoraPreviewFrame)
            const seek = contents.find(item => item instanceof ValoraSlider)
            const controls = contents.find(item => item instanceof ValoraPlaybackControls)
            const track = contents.find(item => item instanceof Text && item.text === card.title)
            switch (step) {
            case 0:
                if (cover.status === Image.Loading && ++loadTicks < 12)
                    return
                scene.check(art.width === 90 && cover.visible && !fallback.visible, "desktop artwork")
                scene.check(String(meter.fillColor) === String(hud.accent), "timeline accent")
                scene.check(title.font.pixelSize === 18 && title.width > 190, "readable desktop title")
                scene.check(title.textFormat === Text.PlainText && title.text === hud.title,
                            "player metadata must remain literal")
                meter.applyX(meter.width / 2)
                scene.check(scene.seekRatio === 0.5, "seek routing")
                hud.gamingEdgeMode = true
                scene.width = 430
                break
            case 1:
                scene.check(art.width === 76 && title.font.pixelSize === 14 && title.width > 130,
                            "compact Gaming layout")
                hud.lyricsOpen = true
                break
            case 2:
                scene.check(hud.height === 52 && !art.visible && !title.visible && !String(cover.source),
                            "lyrics header must own the only artwork and title")
                scene.check(!scene.lookup(hud, "mediaHudActions").visible && meter.width > 145
                            && scene.lookup(hud, "mediaHudTransport").visible, "lyrics transport geometry")
                hud.gamingEdgeMode = false
                scene.width = 620
                break
            case 3:
                scene.check(!art.visible && !title.visible && meter.width > 336,
                            "expanded lyrics leave the full timeline accessible")
                hud.lyricsOpen = false
                hud.mediaAvailable = false
                hud.canSeek = false
                break
            case 4:
                scene.check(art.width === 60 && title.visible && scene.lookup(hud, "mediaHudActions").visible,
                            "empty player regains its compact cover and actions")
                scene.check(!cover.visible && fallback.visible && String(cover.source) === "",
                            "artwork released when player disappears")
                scene.check(!meter.enabled && !meter.visible, "idle player retained a seek control")
                hud.visible = false
                scene.height = 300
                card.visible = true
                break
            case 5:
                if (!preview.imageReady && ++loadTicks < 16)
                    return
                scene.check(preview.imageReady && preview.resolution === 2 * card.artSize,
                            "dashboard artwork did not load at bounded size")
                scene.check(track.textFormat === Text.PlainText && track.lineCount === 2,
                            "long track titles must stay literal and wrap")
                scene.check(seek.width > 145 && seek.enabled && !seek.wheelEnabled, "timeline too narrow")
                seek.applyX(seek.width / 2)
                scene.check(scene.commits === 0, "pointer samples sent seeks before release")
                seek.commitStep(0.75)
                scene.check(scene.commits === 1 && scene.seekRatio === 0.75, "committed seek")
                scene.check(!controls.children[0].enabled && controls.children[2].enabled,
                            "controls ignored MPRIS capabilities")
                controls.children[2].clicked()
                scene.check(scene.trackActions === 1, "transport did not forward command once")
                card.width = 208
                card.canSeek = false
                break
            case 6:
                scene.check(!seek.enabled && seek.visible && seek.width > 42, "read-only timeline missing")
                for (const item of [track, controls, preview, seek]) {
                    const corner = item.mapToItem(card, item.width, item.height)
                    scene.check(corner.x <= card.width && corner.y <= card.height, "compact card clips controls")
                }
                card.width = 312
                card.compact = true
                break
            case 7:
                scene.check(!seek.visible && controls.visible && card.height <= 72,
                            "drawer should fit transport beside the current track")
                const right = controls.mapToItem(card, controls.width, controls.height)
                scene.check(right.x <= card.width && right.y <= card.height, "drawer transport overflow")
                card.compact = false
                card.hasDuration = false
                scene.check(!seek.visible, "live stream showed a false duration")
                card.visible = false
                scene.check(!String(preview.wallpaper), "hidden card retained cover")
                card.mediaAvailable = false
                card.visible = true
                break
            case 8:
                scene.check(card.height < 100 && !String(preview.wallpaper) && !controls.visible,
                            "empty card retained transport or decode work")
                console.log("media HUD fixture passed")
                Qt.quit()
            }
            step += 1
        }
    }
}
"""

COVER = """<svg xmlns="http://www.w3.org/2000/svg" width="240" height="180" viewBox="0 0 240 180">
<defs><linearGradient id="wash" x1="0" x2="1" y1="0" y2="1">
<stop offset="0" stop-color="#181a36"/><stop offset="1" stop-color="#843e67"/></linearGradient></defs>
<path fill="url(#wash)" d="M0 0h240v180H0z"/>
<circle cx="124" cy="69" r="36" fill="#ecc4cd"/>
<path fill="#412c56" d="M0 144l58-46 47 28 44-23 91 45v32H0z"/>
<path fill="#231c37" d="M0 155l55-16 38 13 61-16 86 15v29H0z"/>
</svg>"""


def prepare(folder):
    fixture.prepare(folder)
    for name in ("MediaPlayerHud", "PlaybackControls", "ControlCenterMediaCard", "PreviewFrame", "Slider"):
        shutil.copy(fixture.SOURCE / f"Valora{name}.qml", folder)
    theme = folder / "ValoraTheme.qml"
    theme.write_text(theme.read_text().replace("typeBody: 10", "typeBody: 13").rstrip()[:-1]
                     + "property int radiusHero: 20; property int typeMicro: 9\n}")
    motion = folder / "ValoraMotion.qml"
    motion.write_text(motion.read_text().rstrip()[:-1] + "property bool conserving: false\n}")
    (folder / "Check.qml").write_text(CHECK)
    (folder / "cover.svg").write_text(COVER)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as directory:
        folder = Path(directory)
        prepare(folder)
        env = dict(os.environ, QML_IMPORT_PATH=directory, QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
        result = subprocess.run([env.get("QML", "qml"), "Check.qml"], cwd=folder, env=env,
                                timeout=10, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        print(result.stdout, end="")
        if result.returncode or "media HUD fixture passed" not in result.stdout or "file:///" in result.stdout:
            raise SystemExit(1)
