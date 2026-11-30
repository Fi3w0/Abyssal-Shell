import QtQuick
import QtQuick.Layouts
import "../services"

// Title row of a detail page: a back button inside the quick menu (or the
// page icon in a bar popup), the title, and an optional on/off switch.
RowLayout {
    id: root

    property string icon: "square"
    property string title: ""
    property bool showBack: false
    property bool hasSwitch: false
    property bool checked: false
    signal back()
    signal toggled()

    spacing: 8
    Layout.fillWidth: true
    Layout.bottomMargin: 4

    ArchiveActionButton {
        visible: root.showBack
        implicitWidth: 26
        implicitHeight: 26
        icon: "chevron-left"
        iconSize: 13
        onClicked: root.back()
    }
    Item {
        visible: !root.showBack
        Layout.preferredWidth: 20
        Layout.preferredHeight: 20
        Layout.alignment: Qt.AlignVCenter
        Icon {
            anchors.centerIn: parent
            name: root.icon
            size: 15
            stroke: 1.7
            color: Theme.accent
        }
    }
    Text {
        text: root.title.toUpperCase()
        color: Theme.text
        font { family: Theme.monoFont; pixelSize: 12; bold: true; letterSpacing: 1.2 }
        Layout.fillWidth: true
    }
    Switch {
        visible: root.hasSwitch
        checked: root.checked
        onToggled: root.toggled()
    }
}
