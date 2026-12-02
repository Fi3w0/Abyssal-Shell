import QtQuick
import QtQuick.Layouts
import "../services"

// Bar shape cards (fill, fit, islands, dock, capsules, custom), each with a
// miniature silhouette of the bar.
GridLayout {
    id: picker
    required property var config
    signal edited(string key, var value)

    Layout.fillWidth: true
    columns: 3
    columnSpacing: 8
    rowSpacing: 8

    Repeater {
        model: [
            { id: "fill", label: "Fill strip" },
            { id: "fit", label: "Fit pill" },
            { id: "islands", label: "Islands" },
            { id: "dock", label: "Dock" },
            { id: "capsules", label: "Capsules" },
            { id: "custom", label: "Custom %" }
        ]
        delegate: Rectangle {
            id: scard
            required property var modelData
            readonly property bool on: picker.config.width === scard.modelData.id
            Layout.fillWidth: true
            implicitHeight: 52
            radius: Theme.archiveRadius
            color: on ? Theme.accentSoft : sArea.containsMouse ? Theme.hover : Theme.archiveDeep
            border.width: 1
            border.color: on ? Theme.accent : Theme.hairline

            // Miniature bar silhouette.
            Item {
                anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 10 }
                width: 68; height: 14

                Rectangle {
                    visible: scard.modelData.id === "fill"
                    anchors.centerIn: parent
                    width: 64; height: 8; radius: 2
                    color: scard.on ? Theme.accent : Theme.overlay
                }
                Rectangle {
                    visible: scard.modelData.id === "fit"
                    anchors.centerIn: parent
                    width: 42; height: 9; radius: 4
                    color: scard.on ? Theme.accent : Theme.overlay
                }
                Row {
                    visible: scard.modelData.id === "islands"
                    anchors.centerIn: parent; spacing: 4
                    Repeater { model: 3; Rectangle { width: 17; height: 9; radius: 4; color: scard.on ? Theme.accent : Theme.overlay } }
                }
                Item {
                    visible: scard.modelData.id === "dock"
                    anchors.centerIn: parent; width: 52; height: 12
                    Rectangle { width: 52; height: 10; radius: 4; color: scard.on ? Theme.accent : Theme.overlay }
                    Rectangle { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom } width: 32; height: 2; radius: 1; color: scard.on ? Theme.cyan : Theme.subtext }
                }
                Row {
                    visible: scard.modelData.id === "capsules"
                    anchors.centerIn: parent; spacing: 3
                    Repeater { model: 4; Rectangle { width: 12; height: 9; radius: 4; color: scard.on ? Theme.accent : Theme.overlay } }
                }
                Rectangle {
                    visible: scard.modelData.id === "custom"
                    anchors.centerIn: parent
                    width: 48; height: 9; radius: 3
                    color: Theme.alpha(scard.on ? Theme.accent : Theme.overlay, 0.35)
                    border.width: 1; border.color: scard.on ? Theme.accent : Theme.overlay
                }
            }

            Text {
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 7 }
                text: scard.modelData.label
                color: scard.on ? Theme.text : Theme.subtext
                font { family: Theme.monoFont; pixelSize: 10; bold: scard.on }
            }

            MouseArea {
                id: sArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: picker.edited("width", scard.modelData.id)
            }
        }
    }
}
