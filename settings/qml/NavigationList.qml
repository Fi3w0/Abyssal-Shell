import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Sidebar list of settings halls and their pages, with the sliding selection marker.
ScrollView {
    id: navigation
    objectName: "navigationScroll"
    property bool narrow: false
    property string page: ""
    property string currentHall: ""
    property var groups: []
    property var expandedGroups: ({})
    signal navigateTo(string id)
    signal groupToggled(string group, bool expanded)
    contentWidth: availableWidth
    contentHeight: navColumn.implicitHeight
    clip: true
    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
    ScrollBar.vertical.policy: ScrollBar.AsNeeded
    function reveal(item) {
        const top = item.mapToItem(navColumn, 0, 0).y;
        const bottom = top + item.height;
        const view = contentItem;
        if (top < view.contentY)
            view.contentY = top;
        else if (bottom > view.contentY + availableHeight)
            view.contentY = bottom - availableHeight;
        view.contentY = Math.max(0, Math.min(view.contentY, contentHeight - availableHeight));
    }
    Column {
        id: navColumn
        width: navigation.availableWidth
        spacing: 3
        property Item selectedItem: null
        property real selectionY: 0
        function placeSelection() { selectionY = selectedItem ? selectedItem.mapToItem(navColumn, 0, 0).y : 0; }
        onSelectedItemChanged: Qt.callLater(placeSelection)
        Rectangle {
            id: selection
            parent: navColumn.parent
            z: -1
            visible: !!navColumn.selectedItem && navColumn.selectedItem.visible
            x: 0
            y: navColumn.selectionY
            width: navColumn.width
            height: navColumn.selectedItem ? navColumn.selectedItem.height : 0
            radius: Theme.radius
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Theme.glowSoft }
                GradientStop { position: 0.85; color: Theme.setting("selectionStyle", "edge") === "filled" ? Theme.glowSoft : "transparent" }
            }
            Rectangle {
                width: Theme.setting("selectionStyle", "edge") === "underline" ? parent.width : 2
                height: Theme.setting("selectionStyle", "edge") === "underline" ? 2 : parent.height
                anchors.bottom: parent.bottom
                color: Theme.glow
            }
            Behavior on y { enabled: !Theme.reduceMotion; NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }
        }
        Repeater {
            model: navigation.groups
            Column {
                id: category
                required property var modelData
                width: navColumn.width
                onHeightChanged: Qt.callLater(navColumn.placeSelection)
                readonly property bool expanded: navigation.expandedGroups[modelData.title] === undefined ? navigation.currentHall.toUpperCase() === modelData.title : navigation.expandedGroups[modelData.title]
                ArchiveButton {
                    id: categoryButton
                    objectName: "navigation-group-" + category.modelData.title.toLowerCase()
                    width: parent.width
                    text: (category.expanded ? "⌄ " : "› ") + (navigation.narrow ? category.modelData.title.slice(0, 2) : category.modelData.title.toLowerCase())
                    Accessible.name: category.modelData.title + (category.expanded ? ", expanded" : ", collapsed")
                    contentItem: Text { text: categoryButton.text; font: categoryButton.font; color: categoryButton.visualFocus ? Theme.glow : Theme.subtext; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight }
                    background: Rectangle { color: categoryButton.hovered ? Theme.glass : "transparent"; border.color: categoryButton.visualFocus ? Theme.glow : "transparent"; radius: Theme.radius }
                    onClicked: navigation.groupToggled(category.modelData.title, !category.expanded)
                    onActiveFocusChanged: if (activeFocus) navigation.reveal(categoryButton)
                    Keys.onRightPressed: navigation.groupToggled(category.modelData.title, true)
                    Keys.onLeftPressed: navigation.groupToggled(category.modelData.title, false)
                    ToolTip.visible: hovered && navigation.narrow
                    ToolTip.text: category.modelData.title
                }
                Column {
                    id: categoryItems
                    width: parent.width
                    visible: category.expanded
                    Repeater {
                        model: category.modelData.items
                        ArchiveButton {
                            id: navButton
                            required property var modelData
                            objectName: "navigation-" + modelData.id
                            width: categoryItems.width
                            height: Math.max(32, Theme.bodySize + 16 * Theme.density)
                            text: navigation.narrow ? modelData.title.slice(0, 2).toLowerCase() : modelData.title.toLowerCase()
                            Accessible.name: modelData.title
                            onClicked: navigation.navigateTo(modelData.id)
                            onActiveFocusChanged: if (activeFocus) navigation.reveal(navButton)
                            function updateSelection() {
                                if (navigation.page === modelData.id && category.expanded) {
                                    navColumn.selectedItem = navButton;
                                    Qt.callLater(navColumn.placeSelection);
                                    const focusWhenScheduled = navigation.Window.activeFocusItem;
                                    Qt.callLater(() => { if (navigation.Window.activeFocusItem === focusWhenScheduled) navigation.reveal(navButton); });
                                }
                            }
                            Component.onCompleted: updateSelection()
                            Connections { target: navigation; function onPageChanged() { Qt.callLater(navButton.updateSelection); } }
                            Connections { target: category; function onExpandedChanged() { Qt.callLater(navButton.updateSelection); } }
                            contentItem: RowLayout {
                                spacing: 10
                                ArchiveIcon { symbol: ({home: "tidewm", presets: "appearance", fonts: "appLook", cursor: "input", layout: "windows", rules: "windows", workspaces: "windows", displays: "windows", keyboard: "input", mouse: "input", touchpad: "input", sound: "notifications", defaults: "autostart"})[navButton.modelData.id] || navButton.modelData.id; tint: navigation.page === navButton.modelData.id ? Theme.glow : Theme.subtext; Layout.preferredWidth: 15; Layout.preferredHeight: 15; Layout.leftMargin: navigation.narrow ? 4 : 10 }
                                Label { visible: !navigation.narrow; text: navButton.text; verticalAlignment: Text.AlignVCenter; color: navigation.page === navButton.modelData.id ? Theme.glow : navButton.hovered ? Theme.text : Theme.subtext; font.pixelSize: Theme.bodySize; font.bold: navigation.page === navButton.modelData.id; Layout.fillWidth: true; elide: Text.ElideRight }
                            }
                            background: Rectangle {
                                color: navButton.hovered ? Theme.glass : "transparent"
                                Rectangle { width: 1; height: parent.height; color: Theme.edge; visible: navigation.page !== navButton.modelData.id }
                            }
                            ToolTip.visible: hovered && navigation.narrow
                            ToolTip.text: navButton.modelData.title
                        }
                    }
                }
            }
        }
    }
}
