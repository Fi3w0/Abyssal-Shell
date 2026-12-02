pragma ComponentBehavior: Bound

import QtQuick
import "../services"

// The quick settings 4-column grid: items packed densely in saved order,
// with empty-slot guides while editing.
Item {
    id: root
    required property QuickMenuModel menu
    required property QuickTileInfo tiles
    required property string screenName
    // The media tile plays its visualiser only while this is true.
    property bool mediaActive: false
    signal pageRequested(string page)

    readonly property int gap: 6
    readonly property int rowHeight: 58
    implicitHeight: Math.max(root.rowHeight, root.menu.packed.rows * (root.rowHeight + root.gap) - root.gap)
    readonly property real cellWidth: (width - 3 * root.gap) / 4
    Behavior on implicitHeight { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

    // Item index whose slot is under (x, y), as an insert
    // position among the others (after it on its right half).
    function slotAt(x, y, self) {
        const others = root.menu.items.map((_, i) => i).filter(i => i !== self)
        for (let k = 0; k < others.length; k++) {
            const p = root.menu.packed.pos[others[k]]
            if (!p) continue
            const left = p.c * (cellWidth + root.gap), top = p.r * (root.rowHeight + root.gap)
            const w = p.w * cellWidth + (p.w - 1) * root.gap, h = p.h * root.rowHeight + (p.h - 1) * root.gap
            if (x >= left && x < left + w && y >= top && y < top + h)
                return x > left + w / 2 ? k + 1 : k
        }
        return -1
    }

    // Empty slots, as a guide while editing.
    Repeater {
        model: root.menu.editing ? (root.menu.packed.rows + 1) * 4 : 0
        Rectangle {
            required property int index
            x: (index % 4) * (root.cellWidth + root.gap)
            y: Math.floor(index / 4) * (root.rowHeight + root.gap)
            width: root.cellWidth
            height: root.rowHeight
            radius: 13
            color: Theme.alpha(Theme.text, 0.02)
            visible: y < root.height
        }
    }

    Repeater {
        model: root.menu.items.length
        delegate: QuickGridCell { grid: root }
    }
}
