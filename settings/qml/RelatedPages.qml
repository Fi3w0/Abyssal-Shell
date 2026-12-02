import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Shortcut buttons to pages related to the current one.
RowLayout {
    id: related
    property string page: ""
    property var sections: []
    signal navigateTo(string id)
    Label { text: "Related"; color: Theme.subtext }
    Repeater {
        model: ({layout: ["windows", "workspaces", "motion"], windows: ["layout", "rules", "motion"], rules: ["windows", "keybinds"], keyboard: ["touchpad", "keybinds"], touchpad: ["mouse", "keyboard"], panels: ["appearance", "presets"], appearance: ["wallpaper", "fonts", "panels"], motion: ["windows", "workspaces"]})[related.page] || []
        ArchiveButton { required property string modelData; text: (related.sections.find(s => s.id === modelData) || {}).title || modelData; onClicked: related.navigateTo(modelData) }
    }
    Item { Layout.fillWidth: true }
}
