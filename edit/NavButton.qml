import QtQuick
import QtQuick.Layouts
import "../components"
import "../services"

// Left-rail tab button: icon, label, optional count badge, accent bar when active.
Rectangle {
    id: nb
    property string label: ""
    property string iconName: "square"
    property string badge: ""
    property bool active: false
    signal clicked()

    Layout.fillWidth: true
    implicitHeight: 32
    radius: Theme.archiveRadius - 1
    color: active ? Theme.accentSoft : nbArea.containsMouse ? Theme.hover : "transparent"
    border.width: active ? 1 : 0
    border.color: Theme.archiveGlowEdge

    Rectangle {
        visible: nb.active
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom; topMargin: 6; bottomMargin: 6 }
        width: 2; radius: 1; color: Theme.accent
    }

    RowLayout {
        anchors { fill: parent; leftMargin: 10; rightMargin: 8 }
        spacing: 8
        Item {
            Layout.preferredWidth: 16; Layout.preferredHeight: 16
            Icon { anchors.centerIn: parent; name: nb.iconName; size: 13; color: nb.active ? Theme.accent : Theme.subtext }
        }
        Text {
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: nb.label
            color: nb.active ? Theme.text : Theme.subtext
            font { family: Theme.monoFont; pixelSize: 11; bold: nb.active }
        }
        Text {
            visible: nb.badge !== ""
            text: nb.badge
            color: Theme.overlay
            font { family: Theme.monoFont; pixelSize: 9 }
        }
    }

    MouseArea {
        id: nbArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: nb.clicked()
    }
}
