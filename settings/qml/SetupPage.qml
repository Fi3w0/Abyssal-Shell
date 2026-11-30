import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
ColumnLayout {
    id: root
    property string selected: Store.setupPresets.length ? Store.setupPresets[0].id : ""
    property int revision: 0
    readonly property var plan: { revision; return selected ? Store.setupPresetChanges(selected) : []; }
    Connections { target: Store; function onChanged() { root.revision++; } }
    spacing: 16
    FileDialog { id: importer; nameFilters: ["Abyssal setup (*.json)"]; onAccepted: { const id = Store.importSetupPreset(selectedFile); if (id) root.selected = id; } }
    FileDialog { id: exporter; fileMode: FileDialog.SaveFile; defaultSuffix: "json"; nameFilters: ["Abyssal setup (*.json)"]; onAccepted: Store.exportSetupPreset(root.selected, selectedFile) }
    SettingGroup {
        title: "Whole-desktop presets"
        Label { text: "Combine your theme, settings appearance, panel layouts, wallpaper, animations and desktop preferences. Loading stages a draft so you can review and undo it before saving."; color: Theme.subtext; wrapMode: Text.WordWrap; Layout.fillWidth: true }
        RowLayout {
            Layout.fillWidth: true
            ArchiveTextField { id: name; Layout.fillWidth: true; placeholderText: "Name this setup…"; maximumLength: 80 }
            ArchiveButton { text: "Save current draft as preset"; enabled: !!name.text.trim(); onClicked: { const id = Store.saveSetupPreset(name.text); if (id) { root.selected = id; name.clear(); } } }
        }
        RowLayout {
            Layout.fillWidth: true
            ArchiveComboBox { Layout.fillWidth: true; model: Store.setupPresets; textRole: "name"; valueRole: "id"; currentIndex: model.findIndex(v => v.id === root.selected); onActivated: root.selected = currentValue }
            ArchiveButton { text: "Import…"; onClicked: importer.open() }
            ArchiveButton { text: "Export…"; enabled: !!root.selected; onClicked: exporter.open() }
        }
        Label { visible: !!root.selected; text: root.plan.length + " changes in this preset"; color: Theme.glow }
        Repeater { model: root.plan; Label { required property var modelData; text: modelData.title || modelData.label || modelData.key || modelData.id; color: Theme.subtext; Layout.fillWidth: true; elide: Text.ElideRight } }
        ArchiveButton { text: "Load into draft"; enabled: !!root.selected; onClicked: Store.loadSetupPreset(root.selected) }
        Label { text: Store.message; color: Theme.subtext; wrapMode: Text.WordWrap; Layout.fillWidth: true }
    }
}
