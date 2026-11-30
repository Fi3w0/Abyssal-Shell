import QtQuick
import QtTest
import "../components"
Item {
    id: scene
    width: 700; height: 400
    QtObject { id: first; property string title: "First document"; property string appId: "test"; property bool activated: true }
    QtObject { id: second; property string title: "Second document"; property string appId: "test"; property bool activated: false }
    WindowCards { id: cards; width: 480; height: 176; windows: [first, second]; captureEnabled: false }
    SignalSpy { id: chosen; target: cards; signalName: "chosen" }
    SignalSpy { id: closed; target: cards; signalName: "closeRequested" }
    TestCase {
        name: "TaskWindowCards"; when: windowShown
        function init() { cards.windows = [first, second]; cards.selected = 0; chosen.clear(); closed.clear(); wait(30) }
        function test_chooseSpecificWindow() {
            const item = findChild(cards, "chooseTaskWindow-1")
            verify(item)
            mouseClick(item, item.width / 2, item.height / 2)
            compare(chosen.count, 1)
            compare(chosen.signalArguments[0][0], second)
        }
        function test_closeIsSeparateFromActivate() {
            const item = findChild(cards, "closeTaskWindow-0")
            verify(item)
            mouseClick(item, item.width / 2, item.height / 2)
            compare(closed.count, 1)
            compare(closed.signalArguments[0][0], first)
            compare(chosen.count, 0)
        }
        function test_keyboardChoosesAndWraps() {
            cards.forceActiveFocus()
            keyClick(Qt.Key_Right)
            compare(cards.selected, 1)
            keyClick(Qt.Key_Return)
            compare(chosen.signalArguments[0][0], second)
            keyClick(Qt.Key_Right)
            compare(cards.selected, 0)
        }
        function test_removingAWindowKeepsSelectionValid() {
            cards.selected = 1
            cards.windows = [first]
            compare(cards.selected, 0)
        }
        function test_captureReleasedWhenDisabled() {
            const view = findChild(cards, "taskWindowCapture-0")
            verify(view)
            compare(view.item, null)
            compare(view.active, false)
        }
    }
}
