import QtQuick
import "../services"

// Small round edit handle (remove, resize) shown on an item while editing.
Rectangle {
    id: h
    property string icon: "x"
    property color hoverColor: Theme.accent
    signal clicked()
    z: 6
    width: 18
    height: 18
    radius: 9
    color: Theme.base
    border.width: 1
    border.color: ha.containsMouse ? hoverColor : Theme.alpha(Theme.text, 0.18)
    Icon { anchors.centerIn: parent; name: h.icon; size: 10; color: ha.containsMouse ? h.hoverColor : Theme.subtext }
    MouseArea {
        id: ha
        anchors.fill: parent
        anchors.margins: -3
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: h.clicked()
    }
}
