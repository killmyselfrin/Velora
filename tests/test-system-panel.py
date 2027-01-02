"""Offscreen Qt test for the system panel frame and shared placement contract."""

import os
from pathlib import Path
import runpy
import shutil
import subprocess
import tempfile

CHECK = """
import QtQuick
import qs.modules.valora.services
import "ValoraPanelPlacement.js" as Placement

Window {
    id: win
    visible: true
    width: 720
    height: 600
    color: "#415260"

    ValoraPanelChrome {
        id: frame
        anchors.fill: parent
    }

    // Two actual surface instances form a centered, wider attached
    // sheet. Capture real Qt pixels as well as testing path geometry.
    ValoraSurface {
        id: upper
        visible: false
        x: 240; y: 50; width: 240; height: 60
        surfaceRadius: 16
        idleColor: "#253247"
        idleBorderColor: "#ffffff"
        showInnerRim: false
        showSheen: false
        joinBottom: 1
        connectionEdge: "bottom"
        connectionSpan: width
        connectionAmount: 1
    }
    ValoraSurface {
        id: lower
        visible: upper.visible
        x: 160; y: 110; width: 400; height: 200
        surfaceRadius: 24
        idleColor: upper.idleColor
        idleBorderColor: upper.idleBorderColor
        showInnerRim: false
        showSheen: false
        connectionEdge: "top"
        connectionSpan: upper.width
        connectionAmount: 1
    }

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
        interval: 100
        running: true
        repeat: true
        property int step: 0

        onTriggered: {
            if (step++ === 0) {
                for (const style of ["hug", "floating", "panel"]) {
                    for (const scale of [0.75, 1, 1.25, 1.5, 2]) {
                        for (let h = 33; h <= 65; ++h) {
                            const bar = Placement.horizontalBar(h, scale, style)
                            const bottom = bar.outerGap + (bar.baseHeight + bar.podHeight) / 2
                            win.check(bar.launcherTop === Math.floor(bottom) + bar.launcherStretch,
                                "launcher must share the logical edge of the extended island")
                            for (const progress of [0, .13, .33, .57, .81, 1]) {
                                const extension = Placement.launcherExtension(bar, progress)
                                win.check(Placement.launcherAttachmentTop(bar, progress) === Math.floor(bottom) + extension,
                                    "launcher and island diverged during travel")
                            }
                        }
                    }
                }
                for (const display of [160, 320, 800, 1280, 1920]) {
                    const panelWidth = Placement.launcherPanelWidth(680, display, 14)
                    win.check(panelWidth > 0 && panelWidth <= display, "launcher panel width exceeded output")
                    const bar = Placement.horizontalBar(43, 1.25, "hug")
                    for (const islandWidth of [32, 91, 200, 401, 680]) {
                        const center = Placement.launcherConnectionCenter(display, islandWidth, panelWidth)
                        win.check(center + Placement.centeredStart(display, panelWidth)
                            === Placement.centeredStart(display, islandWidth) + islandWidth / 2,
                            "odd-width layer seam is not aligned")
                        for (const p of [0, .13, .57, 1]) {
                            const flare = Placement.launcherFlare(bar, p, islandWidth, panelWidth, 24)
                            win.check(flare >= 0 && flare <= 20, "flare out of range")
                            if (Placement.launcherCanJoin(islandWidth, panelWidth, 24))
                                win.check(islandWidth + 2 * flare <= panelWidth - 48 + .001,
                                    "joined shoulders enter rounded search corners")
                            else
                                win.check(flare === 0, "oversize island must not dock")
                        }
                    }
                }
                for (const [vertical, bottom, surface, preset, background, modules, expected] of [
                    [false, false, "hug", "nocturne", true, ["context"], true],
                    [false, true, "hug", "nocturne", true, ["context"], false],
                    [true, false, "floating", "nocturne", true, ["context"], false],
                    [false, false, "hug", "orbit", true, ["context"], false],
                    [false, false, "hug", "nocturne", true, ["clock"], false],
                    [false, false, "hug", "nocturne", false, ["context"], false]
                ]) win.check(Placement.launcherCanDock(vertical, bottom, surface, preset, background, modules)
                    === expected, "only attach to an available top island")
                const side = Placement.verticalBar(44, "floating", 12)
                win.check(side.thickness === 62 && side.gap === 4, "floating vertical geometry")
                win.check(Placement.verticalBar(90, "panel", 30).gap === 0, "flush bar must touch edge")
                for (const scale of [0.75, 1, 1.25]) {
                    const margin = side.thickness + side.gap + 12
                    const x = Placement.railInset(margin, 800, scale)
                    win.check(Math.abs(400 + (x - 400) * scale - margin) < 0.01,
                              "scaled widget entered the bar")
                    for (const balanced of [true, false]) {
                        const fit = Placement.fitRails(scale, balanced, 694, 376, 336, 462, 226, 290)
                        const stack = balanced ? 462 : 462 + 290 + 12
                        const across = balanced ? 336 + 226 + 12 : 336
                        win.check(fit <= scale && fit > 0 && fit * stack <= 376.01 && fit * across <= 694.01,
                                  "desktop widgets cropped or overlapping at 800x540")
                        win.check(Placement.fitRails(scale, balanced, 1760, 960, 480, 452, 278, 256) === scale,
                                  "unnecessary zoom change with enough space")
                    }
                }
                const top = Placement.systemPanel(1920, 1080, false, false, false, 40, 0)
                const bottom = Placement.systemPanel(1280, 720, false, false, true, 40, 44)
                const left = Placement.systemPanel(800, 600, true, false, false, 40, 0)
                const right = Placement.systemPanel(600, 800, true, true, false, 40, 55)
                const tiny = Placement.systemPanel(160, 96, false, false, true, 40, 900)
                win.check(top.right && !top.bottom && top.enterX === 0 && top.enterY < 0
                          && top.topMargin === top.rightMargin, "top placement and entry vector")
                win.check(bottom.bottom && bottom.enterY > 0 && bottom.bottomMargin === 56
                          && bottom.topMargin === 12, "bottom bar inset must follow the bar")
                win.check(!left.right && left.enterX < 0 && left.enterY === 0 && left.width <= 718,
                          "left bar must reserve horizontal room")
                win.check(right.right && right.enterX > 0 && right.rightMargin === 67
                          && right.leftMargin === 12, "right bar inset and entry vector")
                win.check(tiny.height > 0 && tiny.height < 96 && tiny.width > 0 && tiny.bottomMargin === 12,
                          "extreme small screen must remain bounded")
                // Panel positions use the actual opening module and do not
                // depend on the focused monitor or the compositor scale.
                for (const [w, h] of [[1920,1080], [853,480], [600,800], [240,180], [16,8]]) {
                    for (const edge of ["top", "bottom", "left", "right"]) {
                        const vertical = edge === "left" || edge === "right"
                        const axis = vertical ? h : w
                        for (const center of [3, axis / 2, axis - 3]) {
                            const anchor = { edge, center, clearance: 46 }
                            const limits = Placement.controlDockLimits(w, h, anchor)
                            const pw = Math.min(428, limits.width)
                            const ph = Math.min(462, limits.height)
                            const dock = Placement.controlDockPanel(w, h, anchor, pw, ph)
                            const x = dock.right ? w - pw - dock.rightMargin : dock.leftMargin
                            const y = dock.bottom ? h - ph - dock.bottomMargin : dock.topMargin
                            win.check(x >= 0 && y >= 0 && x + pw <= w && y + ph <= h,
                                "anchored drawer exceeds " + w + "x" + h + " on " + edge)
                            win.check(dock.attached && dock.right === (edge === "right")
                                && dock.bottom === (edge === "bottom"), "drawer attached to incorrect edge")
                            const leading = vertical ? y : x
                            const extent = vertical ? ph : pw
                            win.check(Math.abs(leading + extent / 2 - center) <= .51
                                || leading === limits.gap || leading + extent === axis - limits.gap,
                                "drawer failed to follow button coordinates")
                            if (w >= 100 && h >= 100) {
                                const clear = edge === "top" ? y : edge === "bottom" ? h - y - ph
                                    : edge === "left" ? x : w - x - pw
                                win.check(clear === 48, "drawer overlapped bar or applied inset twice")
                            }
                        }
                    }
                }
                win.check(frame.color.a < 1 && !frame.opaqueFallback, "normal translucent material")
                frame.joinTop = 1
                frame.joinRight = .5
                win.check(frame.cornerRadii.x === 0 && frame.cornerRadii.y === 0
                    && frame.cornerRadii.z === frame.contourRadius * .5
                    && frame.cornerRadii.w === frame.contourRadius, "per-edge contour contract")
                frame.joinTop = 0
                frame.joinRight = 0
                for (const edge of ["top", "bottom", "left", "right"]) {
                    frame.connectionEdge = edge
                    frame.connectionSpan = 80
                    frame.connectionCenter = -1
                    frame.connectionAmount = .5
                    win.check(frame.connectionActive && frame.border.width === 0
                        && frame.connectionEnd - frame.connectionStart === 40,
                        "connected perimeter missing partial span on " + edge)
                    const path = frame.connectionOutline()
                    win.check((path.match(/M /g) ?? []).length === 2 && !path.includes("NaN"),
                        "outline lost its local seam on " + edge)
                    win.check(frame.opticalRadii(1).x === Math.max(0, frame.topLeftRadius - 1),
                        "shader corner contract diverged")
                    frame.connectionMarker = true
                    frame.connectionCenter = 0
                    win.check(frame.connectionStart >= frame.connectionLeadingRadius,
                        "attachment marker entered rounded corner")
                    frame.connectionAmount = 0
                    win.check(!frame.connectionActive && frame.border.width === 1,
                        "detached rim not restored on " + edge)
                    frame.connectionMarker = false
                }
                frame.connectionEdge = ""
                ValoraPerformance.gameModeActive = true
            } else if (step === 2) {
                win.check(frame.opaqueFallback && frame.color.a === 1,
                          "gaming mode must use a fully opaque frame")
                frame.entered = false
                win.check(frame.opacity === 0 && frame.scale === 1, "motion disabled must close immediately")
                ValoraPerformance.gameModeActive = false
                ValoraMotion.panelMotionEnabled = true
                ValoraMotion.panelEnterDuration = 480
                frame.entered = true
            } else if (step === 3) {
                win.check(frame.reveal > 0 && frame.reveal < 1 && frame.scale < 1,
                          "opening must animate inside the layer")
                const halfway = frame.reveal
                frame.entered = false
                win.check(Math.abs(halfway - frame.reveal) < 0.001, "interrupted entry jumped")
                win.check(frame.transitionDuration < ValoraMotion.panelExitDuration, "partial close uses full traversal duration")
                frame.entered = true
                win.check(Math.abs(halfway - frame.reveal) < 0.001, "reopen restarted at zero")
                win.check(frame.transitionDuration < Math.round(ValoraMotion.panelEnterDuration * 1.28), "partial reopen uses full traversal duration")
            } else if (step >= 11) {
                win.check(frame.opacity === 1 && frame.scale === 1, "reopened frame must settle")
                ValoraMotion.panelMotionEnabled = false
                frame.entered = false
                win.check(frame.opacity === 0 && frame.scale === 1, "reduced motion after a full animation")
                frame.lockSurfaceGeometry = true
                frame.progress = .5
                win.check(frame.scale === 1 && frame.retreat === 0, "joined panel moved outside layer")
                frame.visible = false
                upper.visible = true
                win.check(upper.connectionStart === 0 && upper.connectionEnd === upper.width,
                    "island full-width seam not open")
                win.check(lower.connectionStart === 80 && lower.connectionEnd === 320
                    && lower.topLeftRadius === 24 && lower.topRightRadius === 24,
                    "search shoulder corners and precise seam")
                probe.stop()
                Qt.callLater(() => win.contentItem.grabToImage(result => {
                    win.check(result.saveToFile("joined-surfaces.png"), "capture connected surfaces")
                    console.log("system panel checks passed")
                    Qt.quit()
                }))
            }
        }
    }
}
"""


def prepare_chrome(folder):
    source = Path(__file__).resolve().parents[1] / "modules" / "valora"
    for filename in ("ValoraPanelChrome.qml", "ValoraPanelPlacement.js"):
        shutil.copy(source / filename, folder)
    theme = folder / "ValoraTheme.qml"
    current_theme = theme.read_text().rstrip()
    current_theme = current_theme.replace('property color surface: "gray"', 'property color surface: "#d2191d28"')
    if "property int radiusHero:" not in current_theme:
        current_theme = current_theme[:-1] + "property int radiusHero: 20\n}"
    if "property color background:" not in current_theme:
        current_theme = current_theme[:-1] + 'property color background: "#10131a"\n}'
    current_theme = current_theme[:-1] + """
        property color materialLight: accent
        property real materialGloss: 0.6
        property string material: "prism"
    }"""
    theme.write_text(current_theme + "\n")


if __name__ == "__main__":
    prepare = runpy.run_path(str(Path(__file__).with_name("test-control-radios.py")))["prepare"]
    with tempfile.TemporaryDirectory() as directory:
        folder = Path(directory)
        prepare(folder)
        prepare_chrome(folder)
        (folder / "Check.qml").write_text(CHECK)
        env = dict(os.environ, QML_IMPORT_PATH=directory, QT_QPA_PLATFORM="offscreen",
                   QT_QUICK_BACKEND="software")
        result = subprocess.run([env.get("QML", "qml"), "Check.qml"], cwd=folder, env=env,
                                timeout=10, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        print(result.stdout, end="")
        if result.returncode or "system panel checks passed" not in result.stdout or "file:///" in result.stdout:
            raise SystemExit(1)
        from PySide6.QtGui import QImage
        joined = QImage(str(folder / "joined-surfaces.png"))
        assert not joined.isNull(), "Qt did not render the connected panels"
        def rgb(x, y):
            return joined.pixelColor(x, y).getRgb()[:3]
        # Centered fill must remain uninterrupted at the common edge. Both
        # detached shoulders, and the left/right pod sides, retain their rim.
        assert rgb(360, 109) == rgb(360, 110) == (37, 50, 71), "painted seam crosses the connection"
        for x, y in ((205, 110), (515, 110), (240, 85), (479, 85)):
            assert max(rgb(x, y)) > 130, f"unrelated rim missing at {x},{y}: {rgb(x,y)}"
