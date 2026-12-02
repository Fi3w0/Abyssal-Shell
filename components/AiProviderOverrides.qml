import QtQuick
import QtQuick.Layouts
import "../services"

// Per-provider overrides shown when a provider row in AI usage settings is
// expanded: billing kind, what the card shows, idle hiding, name and order.
// Every change is saved at once through `ai-usage override`.
ColumnLayout {
    id: root

    required property var entry // catalog item: { id, name, override, ... }
    readonly property var o: entry.override || ({})
    readonly property var live: AiUsage.providers.find(p => p.id === entry.id) || ({})

    function set(changes) {
        AiUsage.override(entry.id, changes)
    }

    spacing: 8

    component Label: Text {
        Layout.preferredWidth: 96
        color: Theme.subtext
        font { family: Theme.monoFont; pixelSize: 10; bold: true }
    }

    component Check: RowLayout {
        property string label: ""
        property string key: ""
        property bool fallback: true
        readonly property bool value: root.o[key] !== undefined ? !!root.o[key] : fallback
        spacing: 6
        Switch {
            objectName: "override-" + root.entry.id + "-" + parent.key
            checked: parent.value
            onToggled: root.set({ [parent.key]: !parent.value })
        }
        Text { text: parent.label; color: Theme.text; font { family: Theme.monoFont; pixelSize: 10 } }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 4
        Label { text: qsTr("Billing") }
        Repeater {
            model: [{ id: "auto", label: qsTr("Auto") }, { id: "subscription", label: qsTr("Sub") },
                    { id: "plan", label: qsTr("Plan") }, { id: "api", label: qsTr("API") }]
            delegate: ArchiveActionButton {
                required property var modelData
                objectName: "billing-" + root.entry.id + "-" + modelData.id
                text: modelData.label
                checked: (root.o.billing || "auto") === modelData.id
                implicitHeight: 22
                horizontalPadding: 7
                onClicked: root.set({ billing: modelData.id === "auto" ? null : modelData.id })
            }
        }
    }

    Text {
        Layout.fillWidth: true
        Layout.leftMargin: 100
        wrapMode: Text.WordWrap
        text: qsTr("Sub draws 5h and weekly bars when limits are readable. Plan and API never draw bars.")
        color: Theme.overlay
        font { family: Theme.monoFont; pixelSize: 9 }
    }

    GridLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 100
        columns: 2
        columnSpacing: 14
        rowSpacing: 6
        Check { visible: root.live.billing === "subscription"; label: qsTr("Limit bars"); key: "showBars" }
        Check { label: qsTr("Cost"); key: "showCost" }
        Check { label: qsTr("Tokens"); key: "showTokens" }
        Check { label: qsTr("Hide when idle"); key: "hideIdle"; fallback: false }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        Label { text: qsTr("Display name") }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 26
            radius: Theme.archiveRadius
            color: Theme.archiveDeep
            border.width: nameInput.activeFocus ? 2 : 1
            border.color: nameInput.activeFocus ? Theme.accent : Theme.hairline
            TextInput {
                id: nameInput
                objectName: "overrideName-" + root.entry.id
                anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                verticalAlignment: TextInput.AlignVCenter
                text: root.o.name || ""
                maximumLength: 40
                color: Theme.text
                selectionColor: Theme.accentSoft
                font { family: Theme.monoFont; pixelSize: 11 }
                clip: true
                onEditingFinished: if (text.trim() !== (root.o.name || "")) root.set({ name: text.trim() || null })
                Text {
                    visible: nameInput.text === ""
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.entry.name
                    color: Theme.overlay
                    font: nameInput.font
                }
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        Label { text: qsTr("Order") }
        ArchiveActionButton {
            objectName: "orderUp-" + root.entry.id
            icon: "arrow-up"
            iconSize: 11
            implicitWidth: 24; implicitHeight: 22
            Accessible.name: qsTr("Move earlier")
            onClicked: root.set({ order: Math.max(-1000, (root.o.order || 0) - 1) })
        }
        ArchiveActionButton {
            icon: "arrow-down"
            iconSize: 11
            implicitWidth: 24; implicitHeight: 22
            Accessible.name: qsTr("Move later")
            onClicked: root.set({ order: Math.min(1000, (root.o.order || 0) + 1) })
        }
        Text {
            Layout.fillWidth: true
            text: qsTr("position %1 (lower shows first)").arg(root.o.order || 0)
            color: Theme.overlay
            font { family: Theme.monoFont; pixelSize: 10 }
        }
        ArchiveActionButton {
            visible: Object.keys(root.o).length > 0
            text: qsTr("Reset")
            implicitHeight: 22
            horizontalPadding: 8
            onClicked: root.set({ billing: null, showBars: null, showCost: null, showTokens: null, hideIdle: null, name: null, order: null })
        }
    }
}
