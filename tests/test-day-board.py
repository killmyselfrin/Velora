"""Exercise the day panel and shared week strip offline on both sides of New Year."""

import os
from pathlib import Path
import runpy
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
QML = ROOT / "modules/valora"
CHECK = """
import QtQuick
import qs.modules.valora.config
import qs.modules.valora.services

Window {
    id: win
    visible: true
    height: 640
    width: 1100
    ValoraForecastStrip {
        id: lock
        width: 184
        futureOnly: true
        hour: board.hour
    }
    function findStrip(item) {
        if (item instanceof ValoraForecastStrip) return item
        for (const child of item.children) {
            const found = findStrip(child)
            if (found) return found
        }
        return null
    }
    readonly property var outlook: findStrip(board.contentItem)
    ValoraWeekStrip {
        id: strip
        width: 265
        today: new Date(2026, 11, 31)
        todayIndex: 3
    }
    ValoraDayBoard {
        id: board
        y: 80
        width: 736
        height: 460
        focus: true
    }

    function check(ok, expected) {
        if (!ok) {
            probe.stop()
            console.error(expected)
            Qt.exit(1)
            throw Error(expected)
        }
    }
    function mockData(amount) {
        const times = Array.from({length: amount}, (_, i) =>
            new Date(Date.UTC(2026, 11, 31, i)).toISOString().slice(0, 16))
        return {city:"Example", celsius:-6, offset:10800, code:71,
            hourly: {time:times, temperature_2m:times.map(() => -3)},
            daily: {time:times.filter((_, i) => i % 24 === 0).map(t => t.slice(0, 10))}}
    }
    Timer {
        id: probe
        interval: 60
        repeat: true
        running: true
        property int step: 0
        onTriggered: {
            switch (++step) {
            case 1:
                const labels = strip.children.filter(c => c.day !== undefined)
                win.check(labels.length === 7 && labels[0].day.getDate() === 28 &&
                    labels[3].current && labels[4].day.getFullYear() === 2027 &&
                    labels[6].day.getDate() === 3, "week rollover")
                win.check(!board.ready && !board.condensed && board.implicitHeight < 360, "offline size")
                ValoraMotion.panelMotionEnabled = true
                board.shift(1)
                win.check(board.monthNumber === 0 && board.year === 2027, "January")
                board.shift(-2)
                win.check(board.monthNumber === 10 && board.year === 2026, "November")
                ValoraMotion.panelMotionEnabled = false
                board.resetDate()
                win.check(board.monthNumber === 11 && board.year === 2026, "Home")
                win.check(ValoraWeather.symbol(95) === "thunderstorm" && ValoraWeather.symbol(null) === "cloud_off",
                    "weather symbols")
                ValoraWeather.result = win.mockData(120)
                break
            case 2:
                win.check(ValoraWeather.currentIcon === "weather_snowy" && board.ready &&
                    board.condensed && board.implicitHeight <= 460 && board.hour === 23,
                    "small display or offset")
                win.check(lock.hourSlots === 4 && lock.startHour === 26, "future hours")
                board.selectDay(4)
                win.check(lock.hourSlots === 0, "lock shows yesterday instead of missing data")
                win.check(board.hour === 119 && win.outlook.startHour === 101 && win.outlook.hourSlots === 7,
                    "last evening drops selected hour")
                board.width = 1048
                break
            case 3:
                win.check(!board.condensed && board.monthWidth > 270 && board.implicitHeight < 360, "large display")
                board.width = 364
                board.resetDate()
                ValoraLocale.language = "en_US"
                ValoraWeather.result = win.mockData(25)
                break
            case 4:
                win.check(board.stacked && board.interactive && board.selected === 0 &&
                    win.outlook.hourSlots === 5 && win.outlook.startHour + 12 === board.hour, "stacked forecast")
                board.selectDay(1)
                win.check(!board.showHours && board.hour === -1, "partial forecast invented a missing hour")
                break
            case 5:
                win.check(board.contentY > 0, "focused date scrolled out of view")
                board.scrollBy(-board.height)
                win.check(board.contentY === 0, "page up")
                board.scrollBy(board.contentHeight)
                win.check(board.contentY === board.contentHeight - board.height, "End")
                board.resetDate()
                ValoraWeather.result = ({})
                break
            default:
                win.check(board.selected === 0 && !board.ready && board.contentY === 0, "stale weather")
                console.log("calendar layout and forecast passed")
                Qt.quit()
            }
        }
    }
}
"""


def run(folder):
    components = runpy.run_path(str(ROOT / "tests/test-control-radios.py"))
    components["prepare"](folder)
    for name in ("ValoraDayBoard.qml", "ValoraWeekStrip.qml", "ValoraForecastStrip.qml"):
        shutil.copy(QML / name, folder)
    (folder / "ValoraTimeSource.qml").write_text("""
import QtQuick
QtObject {
    property bool running
    property bool seconds
    property date now: new Date(Date.UTC(2026, 11, 31, 20, 35))
    function formatted(use24) { return "20:35" }
}
""")
    config = folder / "qs/modules/valora/config"
    components["singleton"](config, "ValoraLocale", 'property string language: "ru_RU"')
    cfg = config / "ValoraConfig.qml"
    cfg.write_text(cfg.read_text().rstrip()[:-1] + """
        property bool barClockShowSeconds: false
        property string weatherUnit: "celsius"
    }
""")
    # Keep the actual service's formatting, timestamps and symbols. Only
    # substitute the clock and transport, avoiding any external requests.
    service = (QML / "services/ValoraWeather.qml").read_text()
    functions = service[service.index("    readonly property bool available"):service.index("    function refresh")]
    components["singleton"](config.parent / "services", "ValoraWeather", """
        property string city: "Example"
        property var result: ({})
        property bool loading: false
    """ + functions.replace("ValoraConfig.weatherUnit", '"celsius"'))
    (folder / "Check.qml").write_text(CHECK)
    env = dict(os.environ, QML_IMPORT_PATH=str(folder), QT_QPA_PLATFORM="offscreen",
               TZ="UTC", QT_QUICK_BACKEND="software")
    result = subprocess.run([env.get("QML", "qml"), "Check.qml"], cwd=folder, env=env, timeout=10,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    print(result.stdout, end="")
    if result.returncode or "calendar layout and forecast passed" not in result.stdout or "file:///" in result.stdout:
        raise SystemExit(1)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as directory:
        run(Path(directory))
