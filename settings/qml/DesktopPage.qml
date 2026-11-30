import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: root
    property string pageId: "windows"
    property string query: ""
    property int revision: 0
    property bool advanced: false
    ArchiveSwitch { visible: root.pageId !== "windows"; text: "Show advanced settings"; checked: root.advanced; onToggled: root.advanced = checked }
    readonly property var definition: Store.desktopPages.find(v => v.id === pageId) || {groups: []}
    readonly property string engine: { revision; return Store.desktopValue("engine", "classic"); }
    readonly property string classicLayout: { revision; return Store.desktopValue("layout", "bsp"); }
    readonly property var layoutModes: [
        { id: "scroll", title: "Scroll", hint: "Horizontal columns in a scrolling strip", command: "tidectl batch engine:scroll" },
        { id: "ocean", title: "Ocean", hint: "Pan and zoom one continuous canvas", command: "tidectl batch engine:ocean" },
        { id: "classic-tiling", title: "Classic tiling", hint: "Split the workspace into balanced tiles", command: "tidectl batch engine:classic layout:bsp" },
        { id: "classic-floating", title: "Classic floating", hint: "New windows float above the workspace", command: "tidectl batch engine:classic layout:floating" }
    ]
    function classicLayoutLabel(value) {
        return ({ bsp: "Balanced tiles", master: "Main window & stack", cascade: "Cascade", floating: "Floating windows" })[value] || value
    }
    function modeActive(mode) {
        if (mode === "scroll") return root.engine === "scroll"
        if (mode === "ocean") return root.engine === "ocean"
        if (mode === "classic-tiling") return root.engine === "classic" && root.classicLayout !== "floating"
        if (mode === "classic-floating") return root.engine === "classic" && root.classicLayout === "floating"
        return false
    }
    function modeCommand(mode) {
        const entry = root.layoutModes.find(item => item.id === mode)
        return entry ? entry.command : ""
    }
    function modeShortcut(mode) {
        const action = Store.shellShortcutAction(root.modeCommand(mode))
        if (!action) return ""
        const binding = Store.bindings.find(item => item.action === action)
        return binding ? binding.chord : ""
    }
    function modeHint(mode) {
        const entry = root.layoutModes.find(item => item.id === mode)
        return entry ? entry.hint : ""
    }
    function setMode(mode) {
        if (mode === "classic-tiling") {
            Store.setDesktopValue("engine", "classic")
            Store.setDesktopValue("layout", "bsp")
        } else if (mode === "classic-floating") {
            Store.setDesktopValue("engine", "classic")
            Store.setDesktopValue("layout", "floating")
        } else {
            Store.setDesktopValue("engine", mode)
        }
    }
    Connections { target: Store; function onChanged() { root.revision++; } }
    spacing: 16 * Theme.density
    Label {
        visible: !Store.desktopEditable
        text: "Desktop controls need TideWM’s wavefmt validator. Install it with TideWM to enable saving."
        wrapMode: Text.WordWrap
        color: Theme.warn
        Layout.fillWidth: true
    }
    BehaviorPreview { pageId: root.pageId; visible: ["layout", "windows", "motion", "workspaces"].includes(root.pageId) }

    Repeater {
        model: root.definition.groups.filter(g => g.editor !== "depth")
        SettingGroup {
            required property var modelData
            title: modelData.title
            visible: (!modelData.advanced || root.advanced || modelData.rows.some(r => Navigation.target === "desktop." + r.key)) && (!modelData.engine || modelData.engine === root.engine || modelData.rows.some(r => Navigation.target === "desktop." + r.key)) && (!root.query || modelData.rows.some(r => (r.title + " " + (r.hint || "") + " " + r.key).toLowerCase().includes(root.query)))
            Layout.fillWidth: true
            enabled: Store.desktopEditable
            Label { visible: !!modelData.hint; text: modelData.hint || ""; color: Theme.subtext; font.pixelSize: Theme.captionSize; wrapMode: Text.WordWrap; Layout.fillWidth: true }
            ArchiveButton {
                visible: ["keyboard", "touchpad", "mouse"].includes(root.pageId) && modelData.rows.some(r => r.deviceDefault)
                text: "Restore existing device settings"
                onClicked: { for (const row of modelData.rows) if (row.deviceDefault) Store.setDesktopValue(row.key, "device-default"); }
            }
            Repeater {
                model: modelData.rows
                Field {
                    required property var modelData
                    objectName: modelData.key
                    settingId: "desktop." + modelData.key
                    visible: (!modelData.engine || modelData.engine === root.engine || Navigation.target === "desktop." + modelData.key) && (!root.query || (modelData.title + " " + (modelData.hint || "") + " " + modelData.key).toLowerCase().includes(root.query))
                    title: modelData.title
                    hint: modelData.hint || (modelData.deviceDefault && modelData.kind === "slider" ? "Moving this slider overrides the device’s existing speed." : "")
                    kind: modelData.deviceDefault && modelData.kind === "bool" ? "choice" : modelData.kind
                    choices: modelData.deviceDefault && modelData.kind !== "slider" ? [{value: "device-default", label: "Keep existing device setting"}].concat(modelData.kind === "bool" ? [{value: true, label: "On"}, {value: false, label: "Off"}] : modelData.choices || []) : modelData.choices || []
                    minimum: modelData.min === undefined ? 0 : modelData.min
                    maximum: modelData.max === undefined ? 100 : modelData.max
                    unit: modelData.unit || ""
                    value: {
                        root.revision;
                        const v = Store.desktopValue(modelData.key, modelData.default);
                        if (modelData.deviceDefault && (v === null || v === undefined)) return modelData.kind === "slider" ? 0 : "device-default";
                        return modelData.scale ? v * modelData.scale : v;
                    }
                    onEdited: next => Store.setDesktopValue(modelData.key, modelData.scale ? next/modelData.scale : next)
                }
            }
        }
    }
    SettingGroup {
        visible: root.pageId === "layout"
        enabled: Store.desktopEditable
        title: "Layout modes"
        Label {
            text: "Switch the whole desktop in one step. Changes are staged; use Save changes to apply them. Classic tiling uses the balanced BSP layout; choose Main window & stack or Cascade below if you prefer another tiling style."
            color: Theme.subtext
            font.pixelSize: Theme.captionSize
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }
        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: 8
            rowSpacing: 8
            Repeater {
                model: root.layoutModes
                LayoutModeCard {
                    required property var modelData
                    Layout.fillWidth: true
                    mode: modelData.id
                    title: modelData.title
                    hint: root.modeHint(modelData.id)
                    shortcut: root.modeShortcut(modelData.id)
                    active: root.modeActive(modelData.id)
                    onActivated: root.setMode(modelData.id)
                }
            }
        }
    }
    SettingGroup {
        visible: root.pageId === "keyboard"
        title: "Try your keyboard"
        ArchiveTextField { Layout.fillWidth: true; placeholderText: "Type here to test layouts and repeat speed…"; Accessible.name: "Keyboard test" }
    }
    DepthSettings {
        id: depthSettings
        visible: root.pageId === "windows" && matchesQuery
        enabled: Store.desktopEditable
        query: root.query
    }
    ArchiveSwitch { visible: root.pageId === "windows"; text: "Show advanced focus settings"; checked: root.advanced; onToggled: root.advanced = checked }
    Item { Layout.preferredHeight: 12 }
}
