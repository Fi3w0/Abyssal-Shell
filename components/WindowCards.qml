import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../services"

Item {
    id: root
    property var windows: []
    property string iconName: ""
    property bool captureEnabled: false
    property int selected: 0
    property real cardWidth: 220
    signal chosen(var window)
    signal closeRequested(var window)
    signal hovered(bool inside)
    implicitHeight: 176
    implicitWidth: Math.max(1, windows.length) * (cardWidth + 8) - 8
    onWindowsChanged: selected = Math.max(0, Math.min(selected, windows.length - 1))
    onSelectedChanged: cards.positionViewAtIndex(selected, ListView.Contain)
    function step(delta) { if (windows.length) selected = (selected + delta + windows.length) % windows.length; }
    function choose() { if (windows[selected]) chosen(windows[selected]); }
    HoverHandler { onHoveredChanged: root.hovered(hovered) }
    Keys.onPressed: event => {
        if ([Qt.Key_Right, Qt.Key_Down, Qt.Key_Tab].includes(event.key)) { step(1); event.accepted = true; }
        else if ([Qt.Key_Left, Qt.Key_Up, Qt.Key_Backtab].includes(event.key)) { step(-1); event.accepted = true; }
        else if ([Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space].includes(event.key)) { choose(); event.accepted = true; }
    }
    ListView {
        id: cards
        objectName: "taskWindowCards"
        anchors.fill: parent
        orientation: ListView.Horizontal
        spacing: 8
        clip: true
        model: root.windows
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.horizontal: ScrollBar { policy: ScrollBar.AsNeeded }
        delegate: Item {
            id: card
            required property var modelData
            required property int index
            objectName: "taskWindowCard-" + index
            width: Math.min(root.cardWidth, cards.width)
            height: cards.height - 10
            readonly property bool inView: x + width > cards.contentX && x < cards.contentX + cards.width
            readonly property bool current: index === root.selected
            Rectangle {
                anchors.fill: parent
                radius: Theme.controlRadius
                color: card.current ? Theme.accentSoft : Theme.hover
                border.color: card.current ? Theme.accent : Theme.hairline
            }
            Rectangle {
                id: shot
                x: 6; y: 6
                width: parent.width - 12; height: parent.height - 42
                radius: Math.max(2, Theme.controlRadius - 4)
                color: Theme.base
                clip: true
                Loader {
                    id: view
                    objectName: "taskWindowCapture-" + card.index
                    anchors.fill: parent
                    active: root.captureEnabled && card.inView
                    source: "WindowThumbnail.qml"
                    onLoaded: { item.window = Qt.binding(() => card.modelData); item.iconName = Qt.binding(() => root.iconName); }
                }
                Icon { anchors.centerIn: parent; visible: !view.item; name: "app"; size: 36 }
                Text {
                    anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter; bottomMargin: 8 }
                    visible: !view.item || !view.item.hasContent
                    text: "Preview unavailable"
                    color: Theme.subtext
                    font { family: Theme.font; pixelSize: 10 }
                }
            }
            Text {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 10 }
                text: card.modelData.title || card.modelData.appId || "Untitled window"
                color: Theme.text
                font { family: Theme.font; pixelSize: 11; bold: card.modelData.activated || false }
                elide: Text.ElideRight
            }
            MouseArea {
                id: area
                objectName: "chooseTaskWindow-" + card.index
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton
                cursorShape: Qt.PointingHandCursor
                onEntered: root.selected = card.index
                onClicked: root.chosen(card.modelData)
            }
            Rectangle {
                anchors { top: parent.top; right: parent.right; margins: 9 }
                width: 24; height: 24; radius: 12
                color: closeArea.containsMouse ? Theme.danger : Theme.glassStrong
                border.color: Theme.hairline
                Text { anchors.centerIn: parent; text: "×"; color: Theme.text; font.pixelSize: 17 }
                MouseArea {
                    id: closeArea
                    objectName: "closeTaskWindow-" + card.index
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton
                    cursorShape: Qt.PointingHandCursor
                    Accessible.role: Accessible.Button
                    Accessible.name: "Close " + (card.modelData.title || "window")
                    onClicked: root.closeRequested(card.modelData)
                }
            }
        }
    }
}
