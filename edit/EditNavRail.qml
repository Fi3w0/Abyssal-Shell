import QtQuick
import QtQuick.Layouts
import "../components"
import "../services"

// Workbench left rail: tab buttons, selected-widget card, add spacer and
// the remove widget / delete panel action.
Rectangle {
    id: rail
    required property string tab
    required property var widgetSelection
    required property string output
    required property string edge
    signal tabPicked(string tab)
    signal flash(string text)

    radius: Theme.archiveRadius
    color: Theme.archiveDeep
    border.width: 1
    border.color: Theme.hairline

    ColumnLayout {
        anchors { fill: parent; margins: 8 }
        spacing: 4

        Text {
            Layout.leftMargin: 6
            Layout.topMargin: 2
            Layout.bottomMargin: 2
            text: "EDIT PANEL"
            color: Theme.overlay
            font { family: Theme.monoFont; pixelSize: 9; bold: true; letterSpacing: 1.1 }
        }

        NavButton {
            label: "Layout & size"
            iconName: "layout"
            active: rail.tab === "layout"
            onClicked: rail.tabPicked("layout")
        }
        NavButton {
            label: "Style & colours"
            iconName: "palette"
            active: rail.tab === "style"
            onClicked: rail.tabPicked("style")
        }
        NavButton {
            label: "Add widgets"
            iconName: "grid"
            badge: String(Object.keys(Widgets.registry).length)
            active: rail.tab === "widgets"
            onClicked: rail.tabPicked("widgets")
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.topMargin: 6
            Layout.bottomMargin: 4
            height: 1
            color: Theme.hairline
        }

        Text {
            Layout.leftMargin: 6
            text: "SELECTED WIDGET"
            color: Theme.overlay
            font { family: Theme.monoFont; pixelSize: 9; bold: true; letterSpacing: 1.1 }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 46
            radius: Theme.archiveRadius - 1
            color: rail.tab === "widget" ? Theme.accentSoft : selArea.containsMouse && rail.widgetSelection ? Theme.hover : Theme.alpha(Theme.text, 0.03)
            border.width: 1
            border.color: rail.tab === "widget" ? Theme.archiveGlowEdge : Theme.hairline
            opacity: rail.widgetSelection ? 1 : 0.6

            Rectangle {
                visible: rail.tab === "widget"
                anchors { left: parent.left; top: parent.top; bottom: parent.bottom; topMargin: 6; bottomMargin: 6 }
                width: 2; radius: 1; color: Theme.accent
            }

            Column {
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 10; rightMargin: 8 }
                spacing: 2
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: rail.widgetSelection ? Widgets.name(rail.widgetSelection.id) : "None selected"
                    color: rail.widgetSelection ? Theme.text : Theme.overlay
                    font { family: Theme.monoFont; pixelSize: 11; bold: !!rail.widgetSelection }
                }
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: rail.widgetSelection ? "Click to configure" : "Click a widget on bar"
                    color: Theme.subtext
                    font { family: Theme.monoFont; pixelSize: 9 }
                }
            }

            MouseArea {
                id: selArea
                anchors.fill: parent
                hoverEnabled: true
                enabled: !!rail.widgetSelection
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: rail.tabPicked("widget")
            }
        }

        Item { Layout.fillHeight: true }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }

        ArchiveActionButton {
            Layout.fillWidth: true
            Layout.topMargin: 4
            icon: "spacer"
            iconSize: 12
            text: "Add spacer"
            implicitHeight: 28
            onClicked: {
                Shell.addWidget("spacer")
                rail.flash("+ Spacer")
            }
        }

        ArchiveActionButton {
            Layout.fillWidth: true
            icon: "trash"
            iconSize: 12
            text: rail.tab === "widget" && rail.widgetSelection ? "Remove widget" : "Delete panel"
            edgeColor: Theme.danger
            implicitHeight: 28
            onClicked: {
                if (rail.tab === "widget" && rail.widgetSelection)
                    PanelLayout.removeItem(rail.output, rail.edge, rail.widgetSelection.index)
                else Shell.removeTarget()
            }
        }
    }
}
