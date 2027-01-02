"""Measure the real shared navigation, tab strip, header and form controls."""
import json
import os
from pathlib import Path
import runpy
import shutil
import tempfile

os.environ.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
from PySide6.QtCore import Qt, QTranslator, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickItem, QQuickView
from PySide6.QtTest import QTest

app = QGuiApplication([])
fixture = runpy.run_path(str(Path(__file__).with_name("test-control-radios.py")))
source = fixture["SOURCE"]
single = fixture["singleton"]


class RussianCatalog(QTranslator):
    # The runtime translates its QML using these same catalogs. Exercise the
    # actual localized labels with the standard Qt translation hook here.
    def __init__(self):
        super().__init__()
        self.values = {}
        for file in sorted((source.parents[1] / "translations/valora").glob("ru_RU*.json")):
            self.values.update(json.loads(file.read_text()))

    def isEmpty(self):
        return False

    def translate(self, context, text, disambiguation=None, n=-1):
        return self.values.get(text, "")


def find_item(parent, name):
    if parent.objectName() == name:
        return parent
    for child in parent.childItems():
        result = find_item(child, name)
        if result is not None:
            return result
    return None


def extend(path, content):
    path.write_text(path.read_text().rstrip()[:-1] + "\n" + content + "\n}")


with tempfile.TemporaryDirectory() as tmp:
    folder = Path(tmp) / "modules/valora"
    folder.mkdir(parents=True)
    icons = Path(tmp) / "assets/icons"
    icons.mkdir(parents=True)
    shutil.copy(source.parents[1] / "assets/icons/valora.svg", icons)
    fixture["prepare"](folder)
    for name in ("SettingsTabs", "SettingsPageHeader", "SettingsNavigation", "SettingsControlRow",
                 "Slider", "Switch", "SettingsChoice", "Divider"):
        shutil.copy(source / f"Valora{name}.qml", folder)
    shutil.copy(source / "ValoraSettingsPageRegistry.qml", folder)
    with (folder / "qmldir").open("a") as out:
        out.write("singleton ValoraSettingsPageRegistry 1.0 ValoraSettingsPageRegistry.qml\n")
    single(folder, "ValoraActionRegistry", "function hotCornerOptions() { return [] }")
    single(folder, "ValoraUiFeedback", "function play(effect) {}")
    single(folder / "qs/modules/valora/services", "ValoraSystemInfo",
           'property string username: "test"; property string distroName: "CachyOS"')
    single(folder / "qs/modules/valora/config", "ValoraPaths",
           'property string defaultAvatarUrl: ""; function fileUrl(path) { return "" }')
    extend(folder / "ValoraMotion.qml", "property int standard: 0; property int selectionTravel: 0")
    theme = folder / "ValoraTheme.qml"
    text = theme.read_text()
    for key, size in {"typeClock": 12, "typeLabel": 11, "typeBody": 13, "typeTitle": 16,
                      "typeDisplay": 20, "spacing": 10, "spacingSmall": 7,
                      "radiusLarge": 16, "radius": 12, "radiusSmall": 10}.items():
        text = text.replace(f"property int {key}: 10", f"property int {key}: {size}")
    theme.write_text(text[:-2] + "property int spacingLarge: 16; property int panelPadding: 14\n}")
    extend(folder / "qs/modules/valora/config/ValoraConfig.qml", """
        property string profileDisplayName: "Tester"
        property string profileAvatarPath: ""
        property bool available: false
        property int numeric: 10
        property string choice: "a"
        property string textTest: "text"
        property bool toggle: false
        property var lastControlEdit: null
    """)
    (folder / "Layout.qml").write_text("""
import QtQuick
import qs.modules.valora.config
Item {
    id: root
    width: 900; height: 660
    readonly property int pageCount: ValoraSettingsPageRegistry.pages.length
    property int pageNumber: 0
    property int index: 0
    property int targetWidth: 240
    property bool compact: true
    readonly property bool toggled: ValoraConfig.toggle
    readonly property int number: ValoraConfig.numeric

    function pageAt(i) {
        pageNumber = i
        nav.focusPage(i)
    }
    function focusTab(i) { tabs.moveTo(i) }
    function setAvailable(value) { ValoraConfig.available = value }

    ValoraSettingsNavigation {
        id: nav
        objectName: "nav"
        width: implicitWidth; height: parent.height
        pages: ValoraSettingsPageRegistry.pages
        compact: root.compact
        currentPage: root.pageNumber
        onPageRequested: i => root.pageNumber = i
    }
    Item {
        x: nav.width + 10
        width: root.targetWidth; height: parent.height
        ValoraSettingsPageHeader {
            id: header
            objectName: "headerReal"
            width: parent.width; height: implicitHeight
            pageInfo: ValoraSettingsPageRegistry.pages[root.pageNumber]
            compact: root.compact
        }
        ValoraSettingsTabs {
            id: tabs
            objectName: "tabs"
            y: header.height + 5; width: parent.width; height: implicitHeight
            currentIndex: root.index
            labels: ["Оформление", "Приложения и прозрачность", "Расширенные параметры", "Анимации"]
            onChosen: i => root.index = i
        }
        Column {
            y: tabs.y + tabs.height + 5
            width: parent.width
            ValoraSettingsControlRow {
                width: parent.width
                entry: ({type:"number", key:"numeric", label:"Масштаб интерфейса и элементов управления",
                    detail: "Определяет размеры панели, не уменьшая читаемость основного текста", min:0, max:20, step:1})
            }
            ValoraSettingsControlRow {
                width: parent.width
                entry: ({type:"choice", key:"choice", label:"Продолжительное название настройки",
                    detail:"Выберите доступный вариант", options: [{label:"Первый режим", value:"a"}, {label:"Второй режим", value:"b"}]})
            }
            ValoraSettingsControlRow {
                width: parent.width
                entry: ({type:"text", key:"textTest", label:"Строка для проверки длинного поля", detail:"Описание параметра"})
            }
            ValoraSettingsControlRow {
                width: parent.width
                entry: ({type:"toggle", key:"toggle", label:"Недоступная настройка",
                    detail:"Сохранить это значение, пока функция отключена", requiresKey:"available"})
            }
        }
    }
}
""")

    view = QQuickView()
    view.engine().addImportPath(str(folder))
    warnings = []
    view.engine().warnings.connect(lambda errors: warnings.extend(e.toString() for e in errors))
    view.setSource(QUrl.fromLocalFile(str(folder / "Layout.qml")))
    view.show()
    root = view.rootObject()
    assert root, warnings
    tabstrip = root.findChild(QQuickItem, "tabs")
    viewport = root.findChild(QQuickItem, "settingsTabViewport")
    nav = root.findChild(QQuickItem, "nav")
    header = root.findChild(QQuickItem, "headerReal")
    subtitle = root.findChild(QQuickItem, "settingsHeaderSubtitle")
    title = root.findChild(QQuickItem, "settingsHeaderTitle")

    # Every current page descriptor uses this header/navigation; route changes
    # preserve accessible page labels and do not fade the scrolled delegates.
    assert root.property("pageCount") == 24
    translator = RussianCatalog()
    for localized in (False, True):
        if localized:
            assert app.installTranslator(translator)
            view.engine().retranslate()
            root.pageAt(2)
            QTest.qWait(20)
            assert title.property("text") == translator.values["Appearance"]
        for compact, width in ((True, 240), (True, 380), (False, 650)):
            root.setProperty("compact", compact)
            root.setProperty("targetWidth", width)
            for i in range(root.property("pageCount")):
                root.pageAt(i)
                # The subtitle starts out hidden on Home. The next layout
                # polish assigns its width, calculates wrapping, then updates
                # the header's implicit height. A non-truncated Text alone
                # does not mean all these passes have completed.
                def fits(item):
                    if not item.isVisible():
                        return True
                    pos = item.mapToItem(header, 0, 0)
                    return pos.y() >= -1 and pos.y() + item.height() <= header.height() + 1
                QTest.qWait(8)
                for _ in range(25):
                    if (not title.property("truncated") and not subtitle.property("truncated")
                            and fits(title) and fits(subtitle)):
                        break
                    QTest.qWait(10)
                assert title.property("lineCount") <= 2 and subtitle.property("lineCount") <= 3
                assert not title.property("truncated"), (i, width, title.property("text"))
                assert not subtitle.property("truncated"), (i, width, subtitle.property("text"))
                assert fits(title) and fits(subtitle), (i, width, header.height(), title.property("text"))
                if i not in (0, 1):
                    delegate = find_item(root, f"settingsNavPage-{i}")
                    assert delegate.isVisible() and delegate.opacity() == 1
                    scroll = nav.findChild(QQuickItem, "settingsNavViewport")
                    mapped = delegate.mapToItem(scroll, 0, 0)
                    assert mapped.y() >= -1 and mapped.y() + delegate.height() <= scroll.height() + 1, (i, width, mapped)
            for i in (0, 2, 1, 3):
                root.focusTab(i)
                QTest.qWait(15)
                tab = find_item(tabstrip, f"settingsTab-{i}")
                label = find_item(tab, f"settingsTabLabel-{i}")
                assert not label.property("truncated")
                mapped = tab.mapToItem(viewport, 0, 0)
                assert mapped.x() >= -1 and mapped.x() + tab.width() <= viewport.width() + 1, (i, width, mapped)
            # Keyboard cycling stays within the tab strip and reveals the target.
            QTest.keyClick(view, Qt.Key_Right)
            assert root.property("index") == 0
            QTest.keyClick(view, Qt.Key_End)
            assert root.property("index") == 3
            for key in ("numeric", "choice", "textTest", "toggle"):
                row = root.findChild(QQuickItem, key)
                assert row.height() >= 62
                label = row.findChild(QQuickItem, "settingLabel")
                detail = row.findChild(QQuickItem, "settingDetail")
                editor = row.findChild(QQuickItem, "settingEditor")
                for item in (label, detail, editor):
                    mapped = item.mapToItem(row, 0, 0)
                    assert mapped.x() >= -1 and mapped.x() + item.width() <= row.width() + 1, (key, width, mapped)
                    assert mapped.y() >= -1 and mapped.y() + item.height() <= row.height() + 1, (key, width, mapped)
                assert not label.property("truncated"), (key, width)
                assert not detail.property("truncated"), (key, width)

    toggle = root.findChild(QQuickItem, "toggle")
    assert not toggle.isEnabled() and toggle.opacity() == 1 and not root.property("toggled")
    root.setAvailable(True)
    QTest.qWait(20)
    toggle.forceActiveFocus()
    QTest.keyClick(view, Qt.Key_Space)
    assert root.property("toggled")
    assert not warnings, warnings
    view.close()

print("All 24 Settings headers and navigation rows, localized scrolling tabs and responsive form controls passed")
