import QtQuick
import Quickshell
import "../components"
import "../services"

PopupWindow {
    id: root
    property var windows: []
    property string appName: ""
    property string iconName: ""
    property string edge: "top"
    property bool interactive: false
    signal chosen(var window)
    signal closeRequested(var window)
    signal hovered(bool inside)
    anchor.edges: edge === "bottom" ? Edges.Top : edge === "left" ? Edges.Right : edge === "right" ? Edges.Left : Edges.Bottom
    anchor.gravity: anchor.edges
    anchor.margins { top: 6; bottom: 6; left: 6; right: 6 }
    grabFocus: interactive
    color: "transparent"
    implicitWidth: Math.min(Math.max(230, windows.length * 228 + 16), Math.max(180, (screen ? screen.width : 800) - 32))
    implicitHeight: 222
    onVisibleChanged: if (visible && interactive) Qt.callLater(() => cards.forceActiveFocus())
    onInteractiveChanged: if (visible && interactive) Qt.callLater(() => cards.forceActiveFocus())
    // Keep teardown out of a context-menu event, as in the existing task menu.
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
    ArchiveFrame {
        anchors.fill: parent
        ocean: true
        shaft: true
        corners: true
        cornerLength: 9
        radius: Theme.archiveGroupRadius
        border.color: Theme.archiveGlowEdge
        HoverHandler { onHoveredChanged: root.hovered(hovered) }
        Text {
            x: 12; y: 10
            width: parent.width - 24
            text: (root.appName + " · " + root.windows.length + (root.windows.length === 1 ? " window" : " windows")).toUpperCase()
            color: Theme.subtext
            font { family: Theme.monoFont; pixelSize: 10; bold: true; letterSpacing: 0.8 }
            elide: Text.ElideRight
        }
        WindowCards {
            id: cards
            x: 8; y: 36
            width: parent.width - 16
            height: parent.height - 44
            windows: root.windows
            iconName: root.iconName
            captureEnabled: root.visible
            onChosen: window => root.chosen(window)
            onCloseRequested: window => root.closeRequested(window)
            Keys.onEscapePressed: root.visible = false
        }
    }
}
