import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
ColumnLayout {
    id: root
    property string chord: ""
    property string action: ""
    property string actionLabel: "Choose an action…"
    property bool recording: false
    property string buttonText: "Update"
    property string sourceId: ""
    property int sourceLine: -1
    property string sourceLabel: ""
    property string scope: ""
    property int revision: 0
    readonly property var conflict: { revision; return chord ? Store.shortcutConflict(chord, sourceId, sourceLine) : ({}); }
    signal saved(string chord, string action)
    signal chooseAction()
    Connections { target: Store; function onChanged() { root.revision++; } }
    Layout.fillWidth: true
    spacing: 5
    GridLayout {
        id: grid
        Layout.fillWidth: true
        columns: root.width < 650 ? 1 : 3
        columnSpacing: 12; rowSpacing: 8
        RowLayout {
            Layout.fillWidth: grid.columns === 1
            ShortcutRecorder { Layout.preferredWidth: 180; Layout.fillWidth: true; chord: root.chord; onRecorded: next => root.chord = next; onRecordingChanged: root.recording = recording }
            ArchiveButton { text: "Type…"; Accessible.name: "Enter shortcut manually"; onClicked: manual.open() }
        }
        ArchiveButton {
            objectName: "shortcutActionButton"
            Layout.fillWidth: true; Layout.minimumWidth: 0
            text: root.actionLabel
            Accessible.name: "Shortcut action"
            onClicked: root.chooseAction()
            ToolTip.visible: hovered
            ToolTip.text: Store.shortcutShellCommand(root.action) || root.action || "Choose a shortcut action"
        }
        RowLayout {
            ArchiveButton { objectName: "shortcutSubmit"; text: root.buttonText; enabled: !!root.chord && !!root.action && !root.conflict.reason; onClicked: root.saved(root.chord, root.action) }
            ArchiveButton { visible: !!root.sourceId; text: "Remove"; onClicked: Store.removeShortcut(root.sourceId, root.sourceLine) }
        }
    }
    Label { visible: !!root.sourceLabel; text: root.sourceLabel + ":" + (root.sourceLine + 1) + " · " + (root.scope ? "mode: " + root.scope : "base shortcuts"); color: Theme.subtext; font.pixelSize: Theme.captionSize; Layout.fillWidth: true; elide: Text.ElideMiddle }
    Label { visible: !!root.conflict.reason; text: root.conflict.reason || ""; color: Theme.warn; wrapMode: Text.WordWrap; Layout.fillWidth: true }
    Dialog {
        id: manual
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(520, parent.width - 40)
        modal: true
        title: "Enter a shortcut"
        standardButtons: Dialog.Ok | Dialog.Cancel
        property var modifiers: []
        readonly property string composed: Store.composeShortcut(modifiers, key.text)
        onOpened: { modifiers = []; key.text = ""; }
        onAccepted: if (composed) root.chord = composed
        onComposedChanged: if (standardButton(Dialog.Ok)) standardButton(Dialog.Ok).enabled = !!composed
        contentItem: ColumnLayout {
            Label { text: "Choose modifiers, then type one XKB key name. Useful for shortcuts the compositor intercepts while recording."; color: Theme.subtext; wrapMode: Text.WordWrap; Layout.fillWidth: true }
            Flow {
                Layout.fillWidth: true; spacing: 8
                Repeater {
                    model: ["Super", "Ctrl", "Alt", "Shift"]
                    ArchiveSwitch { required property string modelData; text: modelData; checked: manual.modifiers.includes(modelData); onToggled: manual.modifiers = checked ? manual.modifiers.concat([modelData]) : manual.modifiers.filter(v => v !== modelData) }
                }
            }
            ArchiveTextField { id: key; Layout.fillWidth: true; placeholderText: "e.g. Return, F12, XF86AudioMute"; Accessible.name: "Shortcut key name" }
            Label { text: manual.composed || "Enter a valid key name"; color: manual.composed ? Theme.glow : Theme.warn }
        }
    }
}
