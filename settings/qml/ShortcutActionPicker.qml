import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Dialog {
    id: root
    objectName: "shortcutActionPicker"
    parent: Overlay.overlay
    anchors.centerIn: parent
    width: Math.min(650, parent ? parent.width - 32 : 650)
    height: Math.min(560, parent ? parent.height - 32 : 560)
    padding: 16
    modal: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    property var actions: []
    property string mode: "desktop"
    property string chord: ""
    property string pendingAction: ""
    readonly property var filtered: actions.filter(a => a.category === mode &&
        (!search.text || (a.label + " " + (a.words || "")).toLowerCase().includes(search.text.toLowerCase())))
    readonly property string selectedAction: mode === "bash" ? Store.shellShortcutAction(command.text) :
        mode === "raw" ? raw.text.trim() : actions.some(a => a.category === mode && a.value === pendingAction) ? pendingAction : ""
    signal chosen(string action)

    function edit(action, keys) {
        const shell = Store.shortcutShellCommand(action);
        const known = actions.find(a => a.value === action);
        chord = keys;
        command.text = shell;
        raw.text = action;
        pendingAction = action;
        mode = shell ? "bash" : known ? known.category : action ? "raw" : "desktop";
        search.text = "";
        open();
        Qt.callLater(() => {
            if (mode === "bash") command.forceActiveFocus();
            else if (mode === "raw") raw.forceActiveFocus();
            else search.forceActiveFocus();
        });
    }
    function commit() {
        if (!selectedAction.length) return;
        chosen(selectedAction);
        close();
    }
    background: Rectangle { color: Theme.base; radius: Theme.groupRadius; border.color: Theme.glowEdge }
    Overlay.modal: Rectangle { color: Theme.alpha(Theme.crust, .65) }
    contentItem: ColumnLayout {
        objectName: "shortcutActionPickerBody"
        spacing: 12
        Label { text: "Choose shortcut action"; color: Theme.text; font.pixelSize: 20 * Theme.textScale; font.bold: true; Layout.fillWidth: true }
        Label { text: root.chord ? "For " + root.chord : "Pick an action, launch an app, or write your own command."; textFormat: Text.PlainText; color: Theme.subtext; font.pixelSize: Theme.captionSize; wrapMode: Text.WordWrap; Layout.fillWidth: true }
        RowLayout {
            Layout.fillWidth: true
            spacing: 5
            Repeater {
                model: [{id: "desktop", name: "Desktop"}, {id: "apps", name: "Applications"}, {id: "bash", name: "Bash command"}, {id: "raw", name: "TideWM action"}]
                ArchiveButton {
                    required property var modelData
                    objectName: "shortcutType-" + modelData.id
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: modelData.name
                    checked: root.mode === modelData.id
                    onClicked: { root.mode = modelData.id; search.text = ""; }
                }
            }
        }
        ArchiveTextField {
            id: search
            objectName: "shortcutActionSearch"
            visible: root.mode === "desktop" || root.mode === "apps"
            Layout.fillWidth: true
            placeholderText: root.mode === "apps" ? "Search installed applications…" : "Search desktop actions…"
            Accessible.name: placeholderText
            onAccepted: if (root.filtered.length) { root.pendingAction = root.filtered[0].value; root.commit(); }
            Keys.onDownPressed: { list.forceActiveFocus(); list.currentIndex = 0; }
        }
        ListView {
            id: list
            objectName: "shortcutActionList"
            visible: search.visible
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 0
            clip: true
            spacing: 3
            model: root.filtered
            ScrollBar.vertical: ScrollBar { active: size < 1; policy: ScrollBar.AsNeeded }
            onCurrentIndexChanged: if (activeFocus && currentIndex >= 0 && currentIndex < root.filtered.length) root.pendingAction = root.filtered[currentIndex].value
            Keys.onReturnPressed: if (currentIndex >= 0 && currentIndex < root.filtered.length) { root.pendingAction = root.filtered[currentIndex].value; root.commit(); }
            delegate: ArchiveButton {
                id: choice
                required property var modelData
                required property int index
                objectName: "shortcutActionChoice-" + index
                width: list.width
                height: 42
                checked: root.pendingAction === modelData.value
                Accessible.name: modelData.label
                onClicked: { root.pendingAction = modelData.value; list.currentIndex = index; }
                onDoubleClicked: root.commit()
                contentItem: RowLayout {
                    spacing: 10
                    ArchiveIcon { symbol: root.mode === "apps" ? "autostart" : "windows"; tint: choice.checked ? Theme.glow : Theme.subtext }
                    Label { text: choice.modelData.label; textFormat: Text.PlainText; color: choice.checked ? Theme.glow : Theme.text; font.pixelSize: Theme.bodySize; Layout.fillWidth: true; elide: Text.ElideRight }
                    Label { text: choice.checked ? "✓" : ""; color: Theme.glow }
                }
                background: Rectangle { radius: Theme.radius; color: choice.checked ? Theme.glowSoft : choice.hovered || (list.activeFocus && list.currentIndex === choice.index) ? Theme.glass : "transparent"; border.color: choice.visualFocus ? Theme.glow : "transparent" }
            }
            Label { anchors.centerIn: parent; width: parent.width - 24; visible: !list.count; text: root.mode === "apps" ? "No matching installed applications." : "No matching actions. Try another word, or enter a custom TideWM action."; color: Theme.subtext; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter }
        }
        ColumnLayout {
            visible: root.mode === "bash"
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 8
            Label { text: "Command or script"; color: Theme.text; font.pixelSize: Theme.bodySize }
            ScrollView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 60
                clip: true
                TextArea {
                    id: command
                    objectName: "shortcutBashCommand"
                    placeholderText: "notify-send 'Hello from Abyssal'\nprintf '%s\\n' \"$HOME\" | wl-copy"
                    Accessible.name: "Bash command or script"
                    textFormat: TextEdit.PlainText
                    wrapMode: TextEdit.Wrap
                    selectByMouse: true
                    color: Theme.text; placeholderTextColor: Theme.subtext
                    selectionColor: Theme.glowSoft; selectedTextColor: Theme.text
                    font.family: "monospace"; font.pixelSize: Theme.bodySize
                    padding: 12
                    background: Rectangle { color: Theme.deep; radius: Theme.radius; border.color: command.activeFocus ? Theme.glowEdge : Theme.edge }
                }
            }
            Label { text: "Runs in Bash when you press the shortcut. Pipes, variables, redirection and multiple lines work."; color: Theme.subtext; font.pixelSize: Theme.captionSize; wrapMode: Text.WordWrap; Layout.fillWidth: true }
        }
        ColumnLayout {
            visible: root.mode === "raw"
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 10
            Label { text: "Custom TideWM action"; color: Theme.text; font.pixelSize: Theme.bodySize }
            ArchiveTextField { id: raw; objectName: "shortcutRawAction"; Layout.fillWidth: true; placeholderText: "workspace:7"; Accessible.name: "Custom TideWM action" }
            Label { text: "Enter an action with its arguments. Existing custom actions are kept exactly as written."; color: Theme.subtext; font.pixelSize: Theme.captionSize; wrapMode: Text.WordWrap; Layout.fillWidth: true }
            Item { Layout.fillHeight: true }
        }
    }
    footer: Item {
        implicitHeight: 60
        RowLayout {
            anchors.fill: parent; anchors.margins: 14
            Item { Layout.fillWidth: true }
            ArchiveButton { objectName: "shortcutActionCancel"; text: "Cancel"; onClicked: root.close() }
            ArchiveButton { objectName: "shortcutActionAccept"; text: root.mode === "bash" ? "Use command" : "Use action"; highlighted: true; enabled: root.selectedAction.length > 0; onClicked: root.commit() }
        }
    }
}
