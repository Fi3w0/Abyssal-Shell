import QtQuick
import QtQuick.Layouts
import "../services"

// Pill button with an optional icon. `accent` fills it violet, `danger`
// tints it for destructive actions.
Item {
    id: root

    property string text: ""
    property string icon: ""
    property bool accent: false
    property bool danger: false
    signal clicked()

    implicitHeight: Theme.controlHeight
    implicitWidth: row.implicitWidth + 24
    opacity: enabled ? 1 : 0.4

    Rectangle {
        anchors.fill: parent
        radius: Theme.archiveRadius
        color: root.accent ? (area.containsMouse ? Theme.alpha(Theme.accent, 0.28) : Theme.accentSoft)
             : area.containsMouse ? Theme.alpha(root.danger ? Theme.danger : Theme.text, 0.12)
             : Theme.archiveDeep
        border.width: 1
        border.color: root.accent ? Theme.accent
             : root.danger ? Theme.alpha(Theme.danger, 0.45)
             : area.containsMouse ? Theme.archiveGlowEdge : Theme.hairline
        Behavior on color { ColorAnimation { duration: Theme.anim } }
    }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 6
        Item {
            visible: root.icon !== ""
            Layout.preferredWidth: 15
            Layout.preferredHeight: 15
            Layout.alignment: Qt.AlignVCenter
            Icon {
                anchors.centerIn: parent
                name: root.icon
                size: 14
                color: root.accent ? Theme.accent : root.danger ? Theme.danger : Theme.subtext
            }
        }
        Text {
            visible: root.text !== ""
            text: root.text
            color: root.accent ? Theme.text : root.danger ? Theme.danger : Theme.text
            font { family: Theme.monoFont; pixelSize: Theme.controlFontSize; bold: root.accent }
            Layout.alignment: Qt.AlignVCenter
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: if (root.enabled) root.clicked()
    }
}
