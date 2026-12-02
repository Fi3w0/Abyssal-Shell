import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
SettingGroup {
    id: root
    title: "Widgets in this panel"
    objectName: "widgetEditor"
    readonly property var gpuChoices: ["gpu", "gpu-temp", "system"].includes(widgetId) ? Store.gpuChoices() : []
    readonly property var imageOption: definition.options.find(o => o.type === "icon")
    FileDialog { id: imagePicker; nameFilters: ["Images (*.png *.jpg *.jpeg *.webp *.svg)"]; onAccepted: root.option(root.imageOption.key, decodeURIComponent(selectedFile.toString().replace(/^file:\/\//, ""))) }
    property string output: "*"
    property int panelIndex: 0
    property var panel: ({})
    property int selected: -1
    property string query: ""
    readonly property var catalog: Store.widgetCatalog()
    readonly property var items: panel.items || []
    readonly property var item: items[selected]
    readonly property string widgetId: typeof item === "string" ? item : (item || {}).id || ""
    readonly property var definition: catalog.find(v => v.id === widgetId) || {options: []}
    function save(next) { Store.editPanelItems(output, panelIndex, next); }
    function move(from, to) { if (to < 0 || to >= items.length) return; const list = items.slice(); const moved = list.splice(from, 1)[0]; list.splice(to, 0, moved); save(list); selected = to; }
    function option(key, value) { const list = items.slice(); list[selected] = typeof item === "string" ? {id: item} : Object.assign({}, item); list[selected][key] = value; save(list); }
    onItemsChanged: selected = Math.min(selected, items.length - 1)
    Flow {
        Layout.fillWidth: true
        spacing: 6
        Repeater {
            model: root.items
            ArchiveButton {
                required property var modelData
                required property int index
                readonly property string wid: typeof modelData === "string" ? modelData : modelData.id
                text: (root.catalog.find(v => v.id === wid) || {}).name || wid
                checked: root.selected === index
                onClicked: root.selected = index
                Accessible.name: text + " widget " + (index + 1)
                Keys.onLeftPressed: root.move(index, index - 1)
                Keys.onRightPressed: root.move(index, index + 1)
            }
        }
    }
    RowLayout {
        visible: root.selected >= 0
        Label { text: root.definition.name || root.widgetId; color: Theme.glow; Layout.fillWidth: true }
        ArchiveButton { text: "←"; Accessible.name: "Move widget earlier"; enabled: root.selected > 0; onClicked: root.move(root.selected, root.selected - 1) }
        ArchiveButton { text: "→"; Accessible.name: "Move widget later"; enabled: root.selected < root.items.length - 1; onClicked: root.move(root.selected, root.selected + 1) }
        ArchiveButton { text: "Remove"; onClicked: { const list = root.items.slice(); list.splice(root.selected, 1); root.save(list); } }
    }
    Repeater {
        model: root.selected < 0 ? [] : root.definition.options
        Field {
            required property var modelData
            settingId: "widget:" + encodeURIComponent(root.output) + ":" + root.panelIndex + ":" + root.selected + ":" + modelData.key
            title: modelData.label
            kind: modelData.type === "number" ? "number" : modelData.type === "gpu" || modelData.values ? "choice" : "text"
            minimum: modelData.minimum || 0; maximum: modelData.maximum || 10000
            choices: { const list = modelData.type === "gpu" ? root.gpuChoices.slice() : (modelData.values || []).map(v => ({value: v[0], label: v[1]})); if ((modelData.type === "gpu" || modelData.type === "icon") && value !== undefined && !list.some(v => v.value === value)) list.push({value: value, label: String(value)}); return list; }
            value: typeof root.item === "object" && root.item[modelData.key] !== undefined ? root.item[modelData.key] : modelData.default
            hint: modelData.type === "gpu" ? "Devices are detected with the same probe as the shell widget." : modelData.type === "icon" ? "Choose a built-in icon, or pick your own image below." : ""
            onEdited: next => root.option(modelData.key, next)
        }
    }
    ArchiveButton { visible: root.selected >= 0 && !!root.imageOption; text: "Choose widget image…"; onClicked: imagePicker.open() }
    RowLayout {
        Layout.fillWidth: true
        ArchiveComboBox { id: catalogPicker; Layout.fillWidth: true; model: root.catalog; textRole: "name"; valueRole: "id"; Accessible.name: "Widget to add" }
        ArchiveButton { text: "Add widget"; enabled: catalogPicker.currentIndex >= 0; onClicked: { const list = root.items.slice(); list.push(catalogPicker.currentValue); root.save(list); root.selected = list.length - 1; } }
    }
}
