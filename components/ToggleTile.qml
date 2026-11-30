import QtQuick
import QtQuick.Layouts
import "../services"

// Quick settings tile: icon, title, state line. Violet when on.
Rectangle {
    id: root

    property string icon: "square"
    property string title: ""
    property string detail: ""
    property bool on: false
    property color onColor: Theme.accent
    // Shows a › on the right that opens the tile's detail page.
    property bool more: false
    signal toggled()
    signal moreClicked()

    implicitHeight: 58
    radius: Theme.archiveRadius
    color: on ? Theme.alpha(onColor, 0.16) : area.containsMouse ? Theme.hover : Theme.archiveDeep
    border.width: 1
    border.color: on ? Theme.alpha(onColor, 0.55) : area.containsMouse ? Theme.archiveGlowEdge : Theme.hairline
    opacity: enabled ? 1 : 0.4
    Behavior on color { ColorAnimation { duration: Theme.anim } }

    Rectangle {
        visible: root.on
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom; topMargin: 7; bottomMargin: 7 }
        width: 2
        radius: 1
        color: root.onColor
    }

    RowLayout {
        anchors { fill: parent; leftMargin: 12; rightMargin: root.more ? 38 : 12 }
        spacing: 10

        Rectangle {
            implicitWidth: 32
            implicitHeight: 32
            radius: Theme.archiveRadius - 1
            color: root.on ? Theme.alpha(root.onColor, 0.16) : Theme.alpha(Theme.text, 0.04)
            border.width: 1
            border.color: root.on ? Theme.alpha(root.onColor, 0.35) : Theme.hairline
            Icon {
                anchors.centerIn: parent
                name: root.icon
                size: 15
                color: root.on ? root.onColor : Theme.subtext
            }
        }

        ColumnLayout {
            spacing: 1
            Layout.fillWidth: true
            Text {
                text: root.title
                color: Theme.text
                font { family: Theme.monoFont; pixelSize: 11; bold: true }
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
            Text {
                text: root.detail
                color: root.on ? Theme.subtext : Theme.overlay
                font { family: Theme.monoFont; pixelSize: 10 }
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: if (root.enabled) root.toggled()
    }

    Item {
        visible: root.more
        anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
        width: 34
        Rectangle {
            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
            width: 1
            height: parent.height - 22
            color: Theme.hairline
        }
        Icon {
            anchors.centerIn: parent
            name: "chevron-right"
            size: 13
            color: root.on ? root.onColor : Theme.subtext
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.moreClicked()
        }
    }
}
