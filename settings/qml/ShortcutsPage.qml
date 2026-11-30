import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: root
    property bool recording: false
    property string query: ""
    property string shortcutError: ""
    readonly property var installed: Store.applications()
    property var editingShortcut: null
    function choose(editor) { editingShortcut = editor; picker.edit(editor.action, editor.chord); }
    function describe(action) {
        if (!action) return "Choose an action…";
        const shell = Store.shortcutShellCommand(action);
        if (shell) return "Bash · " + shell.split("\n")[0];
        const known = actions.find(a => a.value === action);
        if (known) return known.label;
        if (action.startsWith("spawn:")) {
            const command = action.slice(6).trim().split(/\s+/)[0].split("/").pop();
            const app = installed.find(a => (a.command || "").split(/\s+/)[0].split("/").pop() === command);
            if (app) return "Open " + app.label;
        }
        return action;
    }
    readonly property var modeShortcuts: {
        const modes = [
            ["Mode: Scroll", "tidectl batch engine:scroll"],
            ["Mode: Ocean", "tidectl batch engine:ocean"],
            ["Mode: Classic tiling", "tidectl batch engine:classic layout:bsp"],
            ["Mode: Classic floating", "tidectl batch engine:classic layout:floating"]
        ]
        return modes.map(mode => {
            const action = Store.shellShortcutAction(mode[1])
            return action ? {value: action, label: mode[0], category: "desktop", words: "layout mode engine scroll ocean classic tiling floating"} : null
        }).filter(Boolean)
    }
    readonly property var actions: [
        {value: "close-window", label: "Close window"}, {value: "toggle-floating", label: "Toggle floating window"},
        {value: "toggle-fullscreen", label: "Toggle fullscreen"}, {value: "toggle-overview", label: "Show overview"},
        {value: "focus-left", label: "Focus left"}, {value: "focus-right", label: "Focus right"},
        {value: "focus-up", label: "Focus above"}, {value: "focus-down", label: "Focus below"},
        {value: "workspace:1", label: "Workspace 1"}, {value: "workspace:2", label: "Workspace 2"},
        {value: "workspace:3", label: "Workspace 3"}, {value: "workspace:4", label: "Workspace 4"},
        {value: "workspace:5", label: "Workspace 5"}, {value: "switch-preset-width", label: "Cycle column widths"},
        {value: "center-column", label: "Centre column"}, {value: "maximize-column", label: "Maximize column"},
        {value: "engine:scroll", label: "Use Scroll engine"}, {value: "engine:ocean", label: "Use Ocean engine"},
        {value: "engine:classic", label: "Use Classic engine"},
        {value: "layout:bsp", label: "Classic: Balanced tiles"}, {value: "layout:master", label: "Classic: Main window & stack"},
        {value: "layout:cascade", label: "Classic: Cascade"}, {value: "layout:floating", label: "Classic: Floating windows"}
    ].map(v => ({value: v.value, label: v.label, category: "desktop"})).concat(root.modeShortcuts).concat(installed.map(v => ({value: v.value, label: "Open " + v.label, category: "apps", words: v.command})))
    ShortcutActionPicker {
        id: picker
        actions: root.actions
        onChosen: action => { if (root.editingShortcut) root.editingShortcut.action = action; }
        onClosed: root.editingShortcut = null
    }
    spacing: 16
    SettingGroup {
        title: "New shortcut"
        Label { text: "Record the keys, then choose a desktop action, an app or your own Bash command."; color: Theme.subtext; font.pixelSize: Theme.captionSize; wrapMode: Text.WordWrap; Layout.fillWidth: true }
        ShortcutEditor {
            id: add
            objectName: "newShortcutEditor"
            Layout.topMargin: 12
            actionLabel: root.describe(action)
            onChooseAction: root.choose(add)
            buttonText: "Add shortcut"
            onRecordingChanged: root.recording = recording
            onSaved: (chord, action) => {
                if (Store.addShortcut(chord, action)) { add.chord = ""; root.shortcutError = ""; }
                else root.shortcutError = Store.message;
            }
        }
    }
    Label { visible: !!root.shortcutError; text: root.shortcutError; color: Theme.danger; font.pixelSize: Theme.captionSize; wrapMode: Text.WordWrap; Layout.fillWidth: true }
    SettingGroup {
        title: "Your shortcuts"
        Repeater {
            model: Store.bindings
            ShortcutEditor {
                id: existing
                required property var modelData
                Layout.topMargin: 8
                Layout.bottomMargin: 8
                visible: !root.query || (modelData.chord + " " + root.describe(modelData.action) + " " + (Store.shortcutShellCommand(modelData.action) || modelData.action)).toLowerCase().includes(root.query)
                sourceId: modelData.id
                sourceLine: modelData.line
                sourceLabel: modelData.file
                scope: modelData.scope || ""
                chord: modelData.chord
                action: modelData.action
                actionLabel: root.describe(action)
                onChooseAction: root.choose(existing)
                enabled: !modelData.readOnly
                onRecordingChanged: root.recording = recording
                onSaved: (chord, action) => { root.shortcutError = Store.setBinding(modelData.id, modelData.line, chord, action) ? "" : Store.message; }
            }
        }
        Label { visible: Store.bindings.length === 0; text: "No shortcuts yet. Add one above."; color: Theme.subtext; font.pixelSize: Theme.captionSize }
    }
    Item { Layout.preferredHeight: 12 }
}
