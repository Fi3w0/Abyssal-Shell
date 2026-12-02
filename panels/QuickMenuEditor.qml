pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../components"
import "../services"

// Quick settings edit mode extras: the hide-unavailable switch and the
// catalog of items not in the menu yet.
ColumnLayout {
    id: root
    required property QuickMenuModel menu
    spacing: 12

    RowLayout {
        spacing: 10
        Layout.fillWidth: true
        Layout.leftMargin: 4
        Text {
            text: "Hide unavailable tiles"
            color: Theme.subtext
            font { family: Theme.font; pixelSize: 11 }
            Layout.fillWidth: true
        }
        Switch {
            checked: PanelLayout.quickMenuHideUnavailable
            onToggled: PanelLayout.setQuickMenuHideUnavailable(!checked)
        }
    }
    SectionLabel {
        text: root.menu.unused.length ? "Add" : "Everything is in the menu"
    }
    Flow {
        visible: root.menu.unused.length > 0
        Layout.fillWidth: true
        spacing: 6
        Repeater {
            model: root.menu.unused
            TextButton {
                required property string modelData
                text: root.menu.catalog[modelData].label
                icon: "plus"
                onClicked: root.menu.add(modelData)
            }
        }
    }
}
