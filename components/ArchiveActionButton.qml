import QtQuick
import "../services"

// Crisp Drowned Archive button matching settings/qml/ArchiveButton.qml.
// Icons are centered explicitly inside the control box; zero hardcoded colours.
Item {
    id: root

    property string text: ""
    property string icon: ""
    property real iconSize: 14
    property bool highlighted: false
    property bool checked: false
    property bool spinning: false
    property color edgeColor: "transparent"
    property color textColor: highlighted ? Theme.crust : checked ? Theme.accent : Theme.text
    property int horizontalPadding: text === "" ? 0 : 12
    property int verticalPadding: 0
    property bool iconOnly: text === "" && icon !== ""

    signal clicked()

    implicitWidth: iconOnly ? Math.max(28, iconSize + 14) : Math.max(30, contentRow.implicitWidth + horizontalPadding * 2)
    implicitHeight: Math.max(28, contentRow.implicitHeight + verticalPadding * 2 + 8)
    opacity: enabled ? 1 : 0.45
    activeFocusOnTab: enabled
    Accessible.role: Accessible.Button
    Accessible.name: text !== "" ? text : icon

    Keys.onReturnPressed: if (enabled) clicked()
    Keys.onSpacePressed: if (enabled) clicked()

    Rectangle {
        anchors.fill: parent
        radius: Theme.archiveRadius
        color: root.highlighted
            ? (area.containsPress ? Theme.alpha(Theme.accent, 0.82) : area.containsMouse ? Qt.lighter(Theme.accent, 1.08) : Theme.accent)
            : (area.containsPress || root.checked ? Theme.accentSoft : area.containsMouse ? Theme.hover : Theme.archiveDeep)
        border.width: root.activeFocus ? 2 : 1
        border.color: root.activeFocus ? Theme.accent
            : root.highlighted || root.checked ? Theme.archiveGlowEdge
            : root.edgeColor.a > 0 ? Theme.alpha(root.edgeColor, 0.42)
            : Theme.hairline
        Behavior on color { ColorAnimation { duration: 120 } }
    }

    // Optional lit left edge accent bar (for status/warning/important chips).
    Rectangle {
        visible: root.edgeColor.a > 0 && !root.highlighted
        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
        width: 2
        height: Math.max(12, parent.height - 10)
        radius: 1
        color: root.edgeColor
    }

    // Lit bottom bar when checked (matches active filter tab style).
    Rectangle {
        visible: root.checked && !root.highlighted && !root.iconOnly
        anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
        width: Math.max(16, parent.width - 18)
        height: 2
        radius: 1
        color: root.edgeColor.a > 0 ? root.edgeColor : Theme.accent
    }

    Row {
        id: contentRow
        anchors.centerIn: parent
        spacing: root.icon !== "" && root.text !== "" ? 6 : 0

        Icon {
            id: glyph
            visible: root.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            name: root.icon
            size: root.iconSize
            color: root.textColor
            RotationAnimator on rotation {
                running: root.spinning && root.visible
                from: 0
                to: 360
                duration: 900
                loops: Animation.Infinite
                onRunningChanged: if (!running) glyph.rotation = 0
            }
        }

        Text {
            visible: root.text !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            color: root.textColor
            font { family: Theme.monoFont; pixelSize: 11; bold: root.highlighted || root.checked }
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
