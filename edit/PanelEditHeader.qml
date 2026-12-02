import QtQuick
import QtQuick.Layouts
import "../components"
import "../services"

// Workbench top row: monitor name, switcher for this monitor's panels,
// add panel, presets toggle, undo delete, added-widget flash, move edge, Done.
RowLayout {
    id: header
    required property string output
    required property string edge
    property bool presetsOpen: false
    property string addedFlash: ""
    signal presetsToggled()

    readonly property var names: ({ top: "Top", bottom: "Bottom", left: "Left", right: "Right" })
    readonly property var monitorPanels: PanelLayout.panelsFor(output)
    readonly property var freeEdges: PanelLayout.freeEdges(output)
    readonly property bool undoAvailable: Shell.removedPanel !== null && Shell.removedPanel.output === output

    spacing: 6

    Rectangle {
        Layout.alignment: Qt.AlignVCenter
        width: 7; height: 7; radius: 4
        color: Theme.cyan
    }
    Text {
        Layout.alignment: Qt.AlignVCenter
        text: header.output
        color: Theme.subtext
        font { family: Theme.monoFont; pixelSize: 11 }
    }

    // Switch panels on this monitor directly.
    Repeater {
        model: header.monitorPanels
        delegate: ArchiveActionButton {
            required property var modelData
            text: (header.names[modelData.edge] || modelData.edge) + " panel"
            checked: modelData.edge === header.edge
            implicitHeight: 26
            horizontalPadding: 9
            onClicked: Shell.selectPanel(header.output, modelData.edge)
        }
    }

    ArchiveActionButton {
        visible: header.freeEdges.length > 0
        icon: "plus"
        iconSize: 12
        text: "Add panel"
        implicitHeight: 26
        horizontalPadding: 8
        onClicked: {
            const e = header.freeEdges[0]
            PanelLayout.addPanel(header.output, e)
            Shell.selectPanel(header.output, e)
        }
    }

    ArchiveActionButton {
        icon: "layout"
        iconSize: 12
        text: "Presets"
        checked: header.presetsOpen
        implicitHeight: 26
        horizontalPadding: 8
        onClicked: header.presetsToggled()
    }

    ArchiveActionButton {
        visible: header.undoAvailable
        icon: "reboot"
        iconSize: 12
        text: "Undo delete"
        edgeColor: Theme.warn
        implicitHeight: 26
        horizontalPadding: 8
        onClicked: Shell.undoRemove()
    }

    Item { Layout.fillWidth: true }

    Text {
        visible: header.addedFlash !== ""
        Layout.alignment: Qt.AlignVCenter
        text: header.addedFlash
        color: Theme.success
        font { family: Theme.monoFont; pixelSize: 10; bold: true }
    }

    ArchiveActionButton {
        icon: "arrows"
        iconSize: 12
        text: "Move edge"
        implicitHeight: 26
        horizontalPadding: 8
        onClicked: Shell.pickingPosition = true
    }

    ArchiveActionButton {
        icon: "check"
        iconSize: 13
        text: "Done"
        highlighted: true
        implicitHeight: 26
        horizontalPadding: 11
        onClicked: Shell.setEditing(false)
    }
}
