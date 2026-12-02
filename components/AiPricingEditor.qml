import QtQuick
import QtQuick.Layouts
import "../services"

// Edits prefs.rates: user prices (USD per 1M tokens) that win over the
// built-in table for any model whose name contains `match`.
ColumnLayout {
    id: root

    property var draft: []
    readonly property var saved: (AiUsage.prefs && AiUsage.prefs.rates) || []
    readonly property bool dirty: JSON.stringify(draft) !== JSON.stringify(saved)

    function reload() {
        draft = saved.map(r => Object.assign({}, r))
    }

    function edit(i, key, value) {
        const next = draft.slice()
        next[i] = Object.assign({}, next[i], { [key]: key === "match" ? value.trim().toLowerCase() : Number(value) || 0 })
        draft = next
    }

    Component.onCompleted: reload()
    onSavedChanged: if (!dirty) reload()

    spacing: 8

    Text {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: qsTr("Prices in USD per 1M tokens. A row applies to every model whose name contains its match text (e.g. \"glm\", \"opus-5-5\") and wins over the built-in prices. Cost estimates are approximate.")
        color: Theme.overlay
        font { family: Theme.monoFont; pixelSize: 10 }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 4
        Repeater {
            model: [qsTr("MODEL MATCH"), qsTr("INPUT"), qsTr("OUTPUT"), qsTr("CACHE RD"), qsTr("CACHE WR")]
            delegate: Text {
                required property string modelData
                required property int index
                Layout.fillWidth: index === 0
                Layout.preferredWidth: index === 0 ? 120 : 58
                text: modelData
                color: Theme.overlay
                font { family: Theme.monoFont; pixelSize: 9; bold: true; letterSpacing: 0.6 }
            }
        }
        Item { Layout.preferredWidth: 24 }
    }

    Repeater {
        model: root.draft
        delegate: RowLayout {
            id: row
            required property var modelData
            required property int index
            Layout.fillWidth: true
            spacing: 4

            Repeater {
                model: ["match", "input", "output", "cacheRead", "cacheWrite"]
                delegate: Rectangle {
                    required property string modelData
                    required property int index
                    Layout.fillWidth: index === 0
                    Layout.preferredWidth: index === 0 ? 120 : 58
                    implicitHeight: 26
                    radius: Theme.archiveRadius
                    color: Theme.archiveDeep
                    border.width: cell.activeFocus ? 2 : 1
                    border.color: cell.activeFocus ? Theme.accent : Theme.hairline
                    TextInput {
                        id: cell
                        objectName: "rate-" + row.index + "-" + parent.modelData
                        anchors { fill: parent; leftMargin: 6; rightMargin: 6 }
                        verticalAlignment: TextInput.AlignVCenter
                        text: String(row.modelData[parent.modelData] ?? "")
                        maximumLength: parent.index === 0 ? 64 : 10
                        validator: parent.index === 0 ? null : numbers
                        color: Theme.text
                        selectionColor: Theme.accentSoft
                        font { family: Theme.monoFont; pixelSize: 11 }
                        clip: true
                        onEditingFinished: root.edit(row.index, parent.modelData, text)
                    }
                }
            }

            ArchiveActionButton {
                icon: "trash"
                iconSize: 11
                implicitWidth: 24; implicitHeight: 24
                Accessible.name: qsTr("Remove price")
                onClicked: root.draft = root.draft.filter((_, i) => i !== row.index)
            }
        }
    }

    DoubleValidator { id: numbers; bottom: 0; top: 10000; decimals: 4; notation: DoubleValidator.StandardNotation }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        ArchiveActionButton {
            objectName: "addRate"
            text: qsTr("Add price")
            icon: "plus"
            iconSize: 11
            implicitHeight: 26
            horizontalPadding: 10
            onClicked: root.draft = root.draft.concat([{ match: "", input: 0, output: 0, cacheRead: 0, cacheWrite: 0 }])
        }
        Item { Layout.fillWidth: true }
        ArchiveActionButton {
            visible: root.dirty
            text: qsTr("Revert")
            implicitHeight: 26
            horizontalPadding: 10
            onClicked: root.reload()
        }
        ArchiveActionButton {
            objectName: "saveRates"
            enabled: root.dirty
            text: qsTr("Save prices")
            highlighted: root.dirty
            implicitHeight: 26
            horizontalPadding: 12
            onClicked: AiUsage.savePrefs({ rates: root.draft.filter(r => r.match) })
        }
    }
}
