import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
Dialog {
    id: root
    anchors.centerIn: parent
    width: Math.min(900, parent.width - 40)
    height: Math.min(650, parent.height - 40)
    title: "Review unsaved changes"
    modal: true
    standardButtons: Dialog.Close
    property int selected: 0
    readonly property var changes: Store.pendingChanges
    contentItem: ColumnLayout {
        ArchiveComboBox { Layout.fillWidth: true; model: root.changes; textRole: "label"; currentIndex: root.selected; onActivated: root.selected = currentIndex }
        Label { text: (root.changes[root.selected] || {}).path || "No pending changes"; color: Theme.subtext; Layout.fillWidth: true; elide: Text.ElideMiddle }
        RowLayout {
            Layout.fillWidth: true; Layout.fillHeight: true
            Repeater {
                model: ["before", "after"]
                ColumnLayout {
                    required property string modelData
                    Layout.fillWidth: true; Layout.fillHeight: true
                    Label { text: modelData === "before" ? "Saved" : "Draft"; color: Theme.glow }
                    ScrollView {
                        Layout.fillWidth: true; Layout.fillHeight: true; clip: true
                        TextArea { text: (root.changes[root.selected] || {})[modelData] || ""; readOnly: true; selectByMouse: true; wrapMode: TextEdit.NoWrap; color: Theme.text; font.family: Theme.monoFont; font.pixelSize: Theme.captionSize; background: Rectangle { color: Theme.deep } }
                    }
                }
            }
        }
    }
}
