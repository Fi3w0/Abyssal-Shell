pragma ComponentBehavior: Bound

import QtQuick
import "../components"
import "../services"

// One item in the quick settings grid: the tile for its id at its packed
// spot, and while editing the drag area and remove/resize handles.
Item {
    id: cell
    required property int index
    required property var grid
    readonly property QuickMenuModel menu: cell.grid.menu
    readonly property var it: cell.menu.items[index] || ({ id: "", w: 1, h: 1 })
    readonly property var p: cell.menu.packed.pos[index] || ({ c: 0, r: 0, w: 1, h: 1 })
    readonly property bool dragged: cell.menu.dragFrom === index
    property real dragX: 0
    property real dragY: 0

    x: dragged ? dragX : p.c * (cell.grid.cellWidth + cell.grid.gap)
    y: dragged ? dragY : p.r * (cell.grid.rowHeight + cell.grid.gap)
    width: p.w * cell.grid.cellWidth + (p.w - 1) * cell.grid.gap
    height: p.h * cell.grid.rowHeight + (p.h - 1) * cell.grid.gap
    z: dragged ? 5 : 1
    scale: dragged ? 1.03 : 1
    opacity: dragged ? 0.9 : 1
    Behavior on x { enabled: !cell.dragged; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
    Behavior on y { enabled: !cell.dragged; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
    Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
    Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: 120 } }

    Loader {
        anchors.fill: parent
        sourceComponent: cell.it.id === "header" ? headerTile
                       : cell.it.id === "media" ? mediaTile
                       : cell.it.id === "volume" || cell.it.id === "micvolume" ? sliderTile
                       : toggleTile
    }

    // Editing: the whole item drags; handles on top.
    Rectangle {
        visible: cell.menu.editing
        anchors.fill: parent
        radius: 13
        color: "transparent"
        border.width: 1
        border.color: dragArea.containsMouse || cell.dragged ? Theme.alpha(Theme.cyan, 0.6) : Theme.alpha(Theme.accent, 0.4)
    }
    MouseArea {
        id: dragArea
        visible: cell.menu.editing
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        property point grab
        onPressed: mouse => {
            grab = Qt.point(mouse.x, mouse.y)
            cell.dragX = cell.x
            cell.dragY = cell.y
            cell.menu.dragTo = cell.index
            cell.menu.dragFrom = cell.index
        }
        onPositionChanged: mouse => {
            if (!pressed) return
            const pt = mapToItem(cell.grid, mouse.x, mouse.y)
            cell.dragX = pt.x - grab.x
            cell.dragY = pt.y - grab.y
            const slot = cell.grid.slotAt(pt.x, pt.y, cell.index)
            if (slot >= 0) cell.menu.dragTo = slot
        }
        onReleased: {
            const from = cell.menu.dragFrom, to = cell.menu.dragTo
            cell.menu.dragFrom = -1
            cell.menu.dragTo = -1
            cell.menu.moveItem(from, to)
        }
    }
    EditHandle {
        visible: cell.menu.editing && !cell.dragged
        x: -6; y: -6
        icon: "x"
        hoverColor: Theme.danger
        onClicked: cell.menu.removeAt(cell.index)
    }
    EditHandle {
        visible: cell.menu.editing && !cell.dragged && cell.menu.catalog[cell.it.id].sizes.length > 1
        x: cell.width - 12; y: cell.height - 12
        icon: "resize"
        hoverColor: Theme.cyan
        onClicked: cell.menu.cycleSize(cell.index)
    }

    // ── Item kinds (declared here so they see `cell`) ─
    Component {
        id: toggleTile
        QuickToggleTile {
            info: cell.grid.tiles.info(cell.it.id)
            small: cell.p.w === 1
            onPageRequested: page => cell.grid.pageRequested(page)
        }
    }
    Component {
        id: sliderTile
        QuickSliderTile {
            mic: cell.it.id === "micvolume"
            wide: cell.p.w >= 4
            onPageRequested: page => cell.grid.pageRequested(page)
        }
    }
    Component {
        id: headerTile
        QuickHeaderTile {
            icon: cell.it.icon || ""
            editing: cell.menu.editing
            screenName: cell.grid.screenName
            onEditToggled: cell.menu.editing = !cell.menu.editing
        }
    }
    Component {
        id: mediaTile
        Rectangle {
            radius: Theme.archiveRadius
            color: Theme.archiveDeep
            border.width: 1
            border.color: Theme.hairline
            MediaTile {
                anchors.fill: parent
                compact: cell.p.w < 4
                active: cell.grid.mediaActive
            }
        }
    }
}
