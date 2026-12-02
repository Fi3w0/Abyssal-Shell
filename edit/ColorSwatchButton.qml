import QtQuick
import QtQuick.Layouts
import "../components"
import "../services"

// Colour field trigger: swatch, label and a chevron that opens the HSV picker.
Rectangle {
    id: csb
    property string label: ""
    property color swatchColor: Theme.base
    property bool active: false
    signal clicked()

    implicitHeight: 30
    radius: Theme.archiveRadius - 1
    color: active ? Theme.accentSoft : csbArea.containsMouse ? Theme.hover : Theme.archiveDeep
    border.width: 1
    border.color: active ? Theme.accent : Theme.hairline

    RowLayout {
        anchors { fill: parent; leftMargin: 9; rightMargin: 9 }
        spacing: 7
        Rectangle {
            Layout.preferredWidth: 14; Layout.preferredHeight: 14
            radius: 3
            color: csb.swatchColor
            border.width: 1; border.color: Theme.hairline
        }
        Text {
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: csb.label
            color: csb.active ? Theme.text : Theme.subtext
            font { family: Theme.monoFont; pixelSize: 10; bold: csb.active }
        }
        Item {
            Layout.preferredWidth: 12; Layout.preferredHeight: 12
            Icon { anchors.centerIn: parent; name: "chevron-down"; size: 10; color: Theme.overlay }
        }
    }

    MouseArea {
        id: csbArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: csb.clicked()
    }
}
