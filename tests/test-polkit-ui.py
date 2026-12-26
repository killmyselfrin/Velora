"""Route synthetic prompt events to the real dialog, without running a Polkit agent."""
import os
from pathlib import Path
import runpy
import tempfile

os.environ.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
from PySide6.QtCore import Qt, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickItem, QQuickView
from PySide6.QtTest import QTest


MOCK = """import QtQuick

// Test transport only. No system connection. Discard each answer and count
// requests so the test can detect accidental duplicate submissions.
QtObject {
    id: agent
    signal authenticationRequestStarted()
    property bool isActive: false
    property int submissions: 0
    property int cancellations: 0
    property QtObject flow: QtObject {
        property bool responseVisible: false
        property bool isResponseRequired: true
        property bool supplementaryIsError: false
        property string actionId: "org.freedesktop.udisks2.filesystem-mount-system"
        property string message: "Подтвердите подключение диска «Архив»."
        property string inputPrompt: "Пароль:"
        property string supplementaryMessage: ""
        signal authenticationFailed()
        signal authenticationSucceeded()
        signal authenticationRequestCancelled()
        function submit(value) {
            agent.submissions++
            isResponseRequired = false
        }
        function cancelAuthenticationRequest() {
            agent.cancellations++
            authenticationRequestCancelled()
            agent.isActive = false
        }
    }

    function begin() {
        flow.responseVisible = false
        flow.isResponseRequired = true
        flow.supplementaryIsError = false
        flow.supplementaryMessage = ""
        flow.inputPrompt = "Пароль:"
        flow.message = "Подтвердите подключение диска «Архив»."
        isActive = true
        authenticationRequestStarted()
    }
    function retry() {
        flow.authenticationFailed()
        flow.isResponseRequired = true
    }
    function step() {
        flow.inputPrompt = "Одноразовый код:"
        flow.responseVisible = true
        flow.isResponseRequired = true
    }
}
"""


def prepare(folder):
    fixture = runpy.run_path(str(Path(__file__).with_name("test-control-radios.py")))
    fixture["prepare"](folder)
    fixture["singleton"](folder, "ValoraState", "property bool screenLocked: false; property bool authenticating: false")
    theme = folder / "ValoraTheme.qml"
    theme.write_text(theme.read_text().rstrip()[:-1] + """
        property int radiusHero: 16
        property bool dark: true
    }""")
    (folder / "TestAgent.qml").write_text(MOCK)
    # Replace only the OS integration. Keep focus, key routing, visibility,
    # prompt handling, theme and the full dialog layout under test.
    raw = (fixture["SOURCE"] / "ValoraPolkit.qml").read_text()
    raw = raw[:raw.index("import Quickshell")] + """
Item {
    id: root
    width: 800
    height: 540
    property bool focusedScreen: true
    property QtObject mock: agent
    property alias dialogHeight: dialog.height
    property alias dialogVisible: authWindow.visible
    property bool preventsCapture: ValoraState.authenticating
    property bool fieldEmpty: inputField.length === 0
    property bool masked: inputField.echoMode === TextInput.Password
    property bool busy: root.submitting
    property bool literal: sampleMessage.textFormat === Text.PlainText
    function lock() { ValoraState.screenLocked = true }
    function unlock() { ValoraState.screenLocked = false }
""" + raw[raw.index("    readonly property var flow:"):]
    raw = raw.replace("PolkitAgent {", "TestAgent {")
    raw = raw.replace("PanelWindow {", "Item {").replace("        screen: root.focusedScreen", "")
    raw = raw[:raw.index('        color: "transparent"')] + """
        anchors.fill: parent
""" + raw[raw.index("        property real reveal:"):]
    raw = raw.replace('objectName: "authMessage"', 'id: sampleMessage\n                            objectName: "authMessage"')
    (folder / "Check.qml").write_text(raw)


def run():
    app = QGuiApplication([])
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp)
        prepare(folder)
        view = QQuickView()
        view.engine().addImportPath(tmp)
        warnings = []
        view.engine().warnings.connect(lambda errors: warnings.extend(e.toString() for e in errors))
        view.setResizeMode(QQuickView.SizeRootObjectToView)
        view.setSource(QUrl.fromLocalFile(str(folder / "Check.qml")))
        view.show()
        page = view.rootObject()
        assert page, warnings
        mock = page.property("mock")
        flow = mock.property("flow")
        field = page.findChild(QQuickItem, "authResponse")
        details = page.findChild(QQuickItem, "authDetails")
        submit = page.findChild(QQuickItem, "authSubmit")
        message = page.findChild(QQuickItem, "authMessage")

        mock.begin()
        assert page.property("preventsCapture")
        QTest.qWait(70)
        assert page.property("dialogVisible") and page.property("masked") and field.hasActiveFocus()
        assert page.property("fieldEmpty") and submit.isEnabled()
        QTest.keyClick(view, Qt.Key_X)
        assert not page.property("fieldEmpty")
        QTest.keyClick(view, Qt.Key_Return)
        QTest.keyClick(view, Qt.Key_Return)
        assert mock.property("submissions") == 1 and page.property("fieldEmpty")
        assert not submit.isEnabled() and page.property("busy")
        mock.retry()
        QTest.qWait(60)
        assert field.hasActiveFocus() and page.property("fieldEmpty") and page.property("hasError")
        QTest.keyClick(view, Qt.Key_X)
        mock.step()
        QTest.qWait(60)
        assert not page.property("masked") and page.property("fieldEmpty") and field.hasActiveFocus()
        assert not page.property("hasError"), "a previous failure leaked into the next prompt"
        flow.setProperty("responseVisible", False)
        QTest.keyClick(view, Qt.Key_X)
        flow.setProperty("responseVisible", True)
        assert page.property("fieldEmpty")
        QTest.keyClick(view, Qt.Key_Escape)
        assert mock.property("cancellations") == 1 and not page.property("dialogVisible")
        assert not page.property("preventsCapture")

        mock.begin()
        assert page.property("preventsCapture")
        flow.setProperty("message", "<b>literal</b> " + "Long message " * 150)
        flow.setProperty("supplementaryMessage", "Temporary warning")
        flow.setProperty("supplementaryIsError", True)
        view.resize(360, 320)
        QTest.qWait(80)
        assert page.property("literal") and message.property("text").startswith("<b>")
        assert page.property("dialogHeight") <= 320 and details.property("contentHeight") > details.height()
        assert submit.mapToScene(submit.boundingRect().bottomRight()).y() < 320
        QTest.keyClick(view, Qt.Key_X)
        page.lock()
        assert page.property("fieldEmpty") and not page.property("dialogVisible")
        assert mock.property("cancellations") == 2

        mock.begin()
        # A request issued while already locked is cancelled synchronously.
        assert not page.property("preventsCapture")
        QTest.qWait(40)
        assert not page.property("dialogVisible") and mock.property("cancellations") == 3
        page.unlock()
        mock.begin()
        assert page.property("preventsCapture")
        QTest.qWait(50)
        assert field.hasActiveFocus() and page.property("masked") and page.property("fieldEmpty")
        QTest.keyClick(view, Qt.Key_X)
        QTest.keyClick(view, Qt.Key_Return)
        QTest.qWait(40)
        QTest.keyClick(view, Qt.Key_Escape)
        assert mock.property("cancellations") == 4 and not page.property("dialogVisible")
        assert not warnings, warnings
        view.close()
        app.processEvents()
    print("Polkit prompt focus, masking, response reset, retry, compact layout, lock and cancellation passed")


if __name__ == "__main__":
    run()
