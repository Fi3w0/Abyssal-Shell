import QtQuick
import QtQuick.Layouts
import "../components"
import "../services"

// "Add widgets" tab: search, category chips and a 2-column grid of widget
// cards. Stays open for comfortable multi-add.
ColumnLayout {
    id: catalog
    signal flash(string text)

    property string widgetCategory: "all"
    property string widgetQuery: ""

    readonly property var shownWidgetIds: Object.keys(Widgets.registry).filter(id => {
        const w = Widgets.registry[id]
        if (widgetCategory !== "all" && w.cat !== widgetCategory) return false
        const q = widgetQuery.trim().toLowerCase()
        return q === "" || w.name.toLowerCase().includes(q) || w.desc.toLowerCase().includes(q)
    })

    spacing: 10

    // Search bar.
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 32
        radius: Theme.archiveRadius
        color: Theme.archiveDeep
        border.width: widgetSearch.activeFocus ? 2 : 1
        border.color: widgetSearch.activeFocus ? Theme.accent : Theme.hairline

        RowLayout {
            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
            spacing: 8
            Item {
                Layout.preferredWidth: 16; Layout.preferredHeight: 16
                Icon { anchors.centerIn: parent; name: "search"; size: 13; color: Theme.subtext }
            }
            TextInput {
                id: widgetSearch
                Layout.fillWidth: true
                color: Theme.text
                font { family: Theme.monoFont; pixelSize: 11 }
                clip: true
                onTextChanged: catalog.widgetQuery = text
                Text {
                    visible: widgetSearch.text === ""
                    text: "Search widgets to add…"
                    color: Theme.overlay
                    font: widgetSearch.font
                }
            }
            ArchiveActionButton {
                visible: widgetSearch.text !== ""
                icon: "x"
                iconSize: 11
                implicitWidth: 20
                implicitHeight: 20
                onClicked: widgetSearch.text = ""
            }
        }
    }

    // Category filter chips.
    Flow {
        Layout.fillWidth: true
        spacing: 5
        Repeater {
            model: Widgets.categories
            delegate: ArchiveActionButton {
                required property var modelData
                text: modelData[1]
                checked: catalog.widgetCategory === modelData[0]
                implicitHeight: 24
                horizontalPadding: 9
                onClicked: catalog.widgetCategory = modelData[0]
            }
        }
    }

    GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: 8
        rowSpacing: 8

        Repeater {
            model: catalog.shownWidgetIds
            delegate: WidgetCard {
                onAdded: name => catalog.flash("+ " + name)
            }
        }
    }
}
