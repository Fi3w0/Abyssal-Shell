import QtQuick
import QtQuick.Layouts
import "../components"
import "../services"

// One catalog entry: icon, name and description; click adds the widget to
// the selected panel. Dimmed when the widget is unavailable on this machine.
Rectangle {
    id: wcard
    required property string modelData
    signal added(string name)
    readonly property var info: Widgets.registry[modelData]
    readonly property bool usable: Widgets.available(modelData)
    Layout.fillWidth: true
    implicitHeight: 54
    radius: Theme.archiveRadius
    color: wArea.containsMouse && usable ? Theme.hover : Theme.archiveDeep
    border.width: 1
    border.color: wArea.containsMouse && usable ? Theme.archiveGlowEdge : Theme.hairline
    opacity: usable ? 1 : 0.45

    RowLayout {
        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
        spacing: 10

        Rectangle {
            Layout.preferredWidth: 30; Layout.preferredHeight: 30
            radius: Theme.archiveRadius - 1
            color: Theme.alpha(Theme.accent, 0.10)
            border.width: 1; border.color: Theme.hairline
            Icon {
                anchors.centerIn: parent
                name: wcard.info.icon || "app"
                size: 16
                color: wcard.usable ? Theme.accent : Theme.overlay
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1
            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: wcard.info.name
                color: Theme.text
                font { family: Theme.monoFont; pixelSize: 11; bold: true }
            }
            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: wcard.usable ? wcard.info.desc : "Not available on this machine"
                color: Theme.subtext
                font { family: Theme.monoFont; pixelSize: 9 }
            }
        }

        Item {
            visible: wcard.usable
            Layout.preferredWidth: 18; Layout.preferredHeight: 18
            Icon {
                anchors.centerIn: parent
                name: "plus"
                size: 12
                color: wArea.containsMouse ? Theme.accent : Theme.overlay
            }
        }
    }

    MouseArea {
        id: wArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: wcard.usable ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: {
            if (!wcard.usable) return
            Shell.addWidget(wcard.modelData)
            wcard.added(wcard.info.name)
        }
    }
}
