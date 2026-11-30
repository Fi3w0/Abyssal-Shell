import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: root
    property int revision: 0
    readonly property var connectedOutputs: Store.outputs()
    property string output: connectedOutputs.includes(Screen.name) ? Screen.name : connectedOutputs.find(name => monitors[name]) || connectedOutputs[0] || "*"
    objectName: "panelsPage"
    property int panelIndex: 0
    property bool widgetFocus: false
    property string activeColorKey: "" // "" | "bgColor" | "borderColor"
    onOutputChanged: { panelIndex = 0; activeColorKey = ""; }
    onPanelsChanged: panelIndex = Math.max(0, Math.min(panelIndex, panels.length - 1))
    property string selectedPreset: Store.panelPresets.length ? Store.panelPresets[0].id : ""
    readonly property var preset: Store.panelPresets.find(p => p.id === selectedPreset) || null
    readonly property var monitors: { revision; return Store.value("layout", "monitors", {}); }
    readonly property var panels: ((monitors[output] || monitors["*"] || {}).panels || [])
    readonly property var panel: panels[panelIndex] || {}
    readonly property var outputs: Array.from(new Set(connectedOutputs.concat(Object.keys(monitors)))).filter(v => v !== "*").map(v => ({value: v, label: v + (connectedOutputs.includes(v) ? "" : " · disconnected")})).concat([{value: "*", label: "Defaults for displays without their own layout"}])
    readonly property var freeEdges: ["top", "bottom", "left", "right"].filter(edge => !panels.some(p => (p.edge || "top") === edge))
    readonly property bool supported: { revision; return Store.value("layout", "version", 2) === 2; }
    Connections { target: Store; function onChanged() { root.revision++; } }

    function selectOutput(name) {
        output = name;
        panelIndex = 0;
        activeColorKey = "";
    }
    function change(key, value) {
        if (!panels[panelIndex]) return;
        const all = JSON.parse(JSON.stringify(monitors));
        const entry = JSON.parse(JSON.stringify(monitors[output] || monitors["*"] || {panels: []}));
        const optionalStyle = ["bgColor", "borderColor", "borderWidth", "opacity", "radius", "margin"];
        if (optionalStyle.includes(key) && (value === null || value === undefined || value === ""))
            delete entry.panels[panelIndex][key];
        else
            entry.panels[panelIndex][key] = value;
        all[output] = entry;
        Store.setValue("layout", "monitors", all);
        Store.setValue("layout", "version", 2);
    }
    function resetStyle() {
        if (!panels[panelIndex]) return;
        const all = JSON.parse(JSON.stringify(monitors));
        const entry = JSON.parse(JSON.stringify(monitors[output] || monitors["*"] || {panels: []}));
        for (const k of ["bgColor", "borderColor", "borderWidth", "opacity", "radius", "margin"])
            delete entry.panels[panelIndex][k];
        all[output] = entry;
        Store.beginEdit("Reset panel style");
        Store.setValue("layout", "monitors", all);
        Store.setValue("layout", "version", 2);
        Store.endEdit();
        activeColorKey = "";
    }
    function resolveColor(spec, fallback) {
        if (!spec || spec === "") return fallback;
        if (spec === "crust") return Theme.crust;
        if (spec === "base") return Theme.base;
        if (spec === "surface0") return Theme.surface0;
        if (spec === "surface1") return Theme.surface1;
        if (spec === "accent") return Theme.accent;
        if (spec === "cyan") return Theme.cyan;
        if (spec === "rose") return Theme.rose;
        if (spec === "hairline") return Theme.edge;
        return Qt.color(spec);
    }
    function colorChoiceValue(spec, tokens) {
        if (!spec || spec === "") return "";
        return tokens.includes(spec) ? spec : "custom";
    }
    function add() {
        if (!freeEdges.length) return;
        const all = JSON.parse(JSON.stringify(monitors));
        const entry = JSON.parse(JSON.stringify(monitors[output] || monitors["*"] || {panels: []}));
        entry.panels.push({edge: freeEdges[0], width: "fill", align: "center", length: 100, look: "glass", floating: true, size: 36, visibility: "always", items: ["workspaces", "spacer", "clock", "tray"]});
        all[output] = entry;
        Store.setValue("layout", "monitors", all);
        panelIndex = entry.panels.length - 1;
        Store.setValue("layout", "version", 2);
    }
    function focusSetting() {
        const row = Store.settingsIndex.find(r => r.id === Navigation.target);
        if (!row || row.output === undefined) return;
        output = row.output; panelIndex = row.panel;
        if (row.item !== undefined) Qt.callLater(() => widgets.selected = row.item);
    }
    Component.onCompleted: Qt.callLater(focusSetting)
    Connections { target: Navigation; function onTargetChanged() { Qt.callLater(root.focusSetting); } }
    spacing: 16

    SettingGroup {
        title: "Panel presets"
        PresetActions { kind: "panels"; Layout.fillWidth: true; onImported: presetId => root.selectedPreset = presetId }
        Label { text: "Save all displays, panels and widget options together. Loading replaces the current layout draft; Save changes applies it."; color: Theme.subtext; font.pixelSize: Theme.captionSize; wrapMode: Text.WordWrap; Layout.fillWidth: true; Layout.topMargin: 8 }
        RowLayout {
            visible: Store.panelPresets.length > 0
            Layout.fillWidth: true
            Layout.topMargin: 10
            ArchiveComboBox {
                objectName: "panelPresetChoice"
                Layout.fillWidth: true
                model: Store.panelPresets
                textRole: "name"; valueRole: "id"
                currentIndex: model.findIndex(p => p.id === root.selectedPreset)
                Accessible.name: "Saved panel preset"
                onActivated: root.selectedPreset = currentValue
            }
            ArchiveButton { objectName: "loadPanelPreset"; text: "Load preset"; enabled: !!root.preset; onClicked: { if (Store.loadPanelPreset(root.selectedPreset)) root.panelIndex = 0; } }
        }
    }

    SettingGroup {
        title: "Your panels"
        RowLayout {
            Layout.fillWidth: true
            ArchiveComboBox { Layout.fillWidth: true; model: root.outputs; textRole: "label"; valueRole: "value"; currentIndex: model.findIndex(v => v.value === root.output); Accessible.name: "Display for panel settings"; onActivated: root.selectOutput(currentValue) }
            ArchiveButton { objectName: "addPanel"; text: "Add panel"; enabled: root.supported && root.freeEdges.length > 0; onClicked: root.add() }
            ArchiveButton { text: "Live shell editor"; onClicked: Store.launch("panels") }
        }
        Label {
            Layout.fillWidth: true; Layout.topMargin: 8
            text: root.output === "*" ? "These defaults only affect displays without their own layout. Choose a display above to change its visible panels." : "Editing " + root.output + (root.monitors[root.output] ? " · this display’s layout." : " · starts from the shared defaults.") + " Save changes to apply."
            color: root.output === "*" ? Theme.warn : Theme.subtext; font.pixelSize: Theme.captionSize; wrapMode: Text.WordWrap
        }
        ArchiveComboBox {
            Layout.fillWidth: true
            Layout.topMargin: 10
            visible: root.panels.length > 0
            model: root.panels.map((p, i) => ({value: i, label: "Panel " + (i+1) + " · " + p.edge + " · " + (p.items || []).length + " widgets"}))
            textRole: "label"; valueRole: "value"; currentIndex: root.panelIndex
            Accessible.name: "Panel to edit"
            onActivated: root.panelIndex = currentValue
        }
        Label { visible: !root.supported; text: "Open Arrange widgets once to upgrade this older panel layout."; color: Theme.warn; font.pixelSize: Theme.captionSize; wrapMode: Text.WordWrap; Layout.fillWidth: true }
        Label { visible: root.panels.length === 0; text: "No panels on this display yet. Add one above."; color: Theme.subtext; font.pixelSize: Theme.captionSize; Layout.fillWidth: true }
    }

    WidgetEditor { id: widgets; visible: root.panels.length > 0; output: root.output; panelIndex: root.panelIndex; panel: root.panel }

    GridLayout {
        Layout.fillWidth: true
        columns: root.width >= 760 ? 2 : 1
        columnSpacing: 14; rowSpacing: 14

        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            spacing: 14

            SettingGroup {
                title: "Position & shape"
                visible: root.panels.length > 0
                enabled: root.supported
                Field { settingId: "panel:" + encodeURIComponent(root.output) + ":" + root.panelIndex + ":edge"; title: "Screen edge"; kind: "choice"; value: root.panel.edge || "top"; choices: [root.panel.edge || "top"].concat(root.freeEdges).map(v => ({value: v, label: v[0].toUpperCase()+v.slice(1)})); onEdited: next => root.change("edge", next) }
                Field {
                    settingId: "panel:" + encodeURIComponent(root.output) + ":" + root.panelIndex + ":width"
                    title: "Panel shape"
                    kind: "choice"
                    value: root.panel.width || "fill"
                    choices: [
                        {value: "fill", label: "Full-width strip"},
                        {value: "fit", label: "Pill around widgets"},
                        {value: "islands", label: "Separate islands"},
                        {value: "dock", label: "Dock shelf"},
                        {value: "capsules", label: "Individual capsules"},
                        {value: "custom", label: "Custom length"}
                    ]
                    onEdited: next => root.change("width", next)
                }
                Field { settingId: "panel:" + encodeURIComponent(root.output) + ":" + root.panelIndex + ":align"; title: "Alignment"; kind: "choice"; value: root.panel.align || "center"; choices: [{value:"start",label:"Start"},{value:"center",label:"Centre"},{value:"end",label:"End"}]; onEdited: next => root.change("align", next) }
                Field { settingId: "panel:" + encodeURIComponent(root.output) + ":" + root.panelIndex + ":length"; title: "Length"; visible: root.panel.width === "custom"; kind: "slider"; minimum: 10; maximum: 100; unit: "%"; value: root.panel.length || 100; onEdited: next => root.change("length", next) }
                Field { objectName: "panelThickness"; settingId: "panel:" + encodeURIComponent(root.output) + ":" + root.panelIndex + ":size"; title: "Thickness"; kind: "slider"; minimum: 24; maximum: 96; unit: " px"; value: root.panel.size || 36; onEdited: next => root.change("size", next) }
                Field { settingId: "panel:" + encodeURIComponent(root.output) + ":" + root.panelIndex + ":spacing"; title: "Widget spacing"; kind: "slider"; minimum: -16; maximum: 16; unit: " px"; value: root.panel.spacing !== undefined ? root.panel.spacing : 7; onEdited: next => root.change("spacing", Math.round(next)) }
                Field { settingId: "panel:" + encodeURIComponent(root.output) + ":" + root.panelIndex + ":floating"; title: "Float away from the screen edge"; kind: "bool"; value: root.panel.floating === true; onEdited: next => root.change("floating", next) }
                Field { objectName: "panelSurface"; settingId: "panel:" + encodeURIComponent(root.output) + ":" + root.panelIndex + ":look"; title: "Surface"; kind: "choice"; value: root.panel.look || "glass"; choices: [{value: "glass", label: "Glass"}, {value: "solid", label: "Solid"}]; onEdited: next => root.change("look", next) }
                Field { settingId: "panel:" + encodeURIComponent(root.output) + ":" + root.panelIndex + ":visibility"; title: "Visibility"; kind: "choice"; value: root.panel.visibility || "always"; choices: [{value: "always", label: "Always visible"}, {value: "autohide", label: "Hide automatically"}, {value: "below", label: "Let windows cover it"}]; onEdited: next => root.change("visibility", next) }
            }

            SettingGroup {
                title: "Panel appearance"
                visible: root.panels.length > 0
                enabled: root.supported
                headerAccessory: Component {
                    ArchiveButton {
                        objectName: "resetPanelStyle"
                        text: "Reset to theme"
                        onClicked: root.resetStyle()
                    }
                }

                // Surface tint (Theme role or custom HSV ColourEditor).
                Field {
                    title: "Surface colour"
                    hint: "Inherit theme or override this panel only."
                    kind: "choice"
                    value: root.colorChoiceValue(root.panel.bgColor || "", ["crust", "base", "surface0", "surface1", "accent"])
                    choices: [
                        {value: "", label: "Inherit theme"},
                        {value: "crust", label: "Crust"},
                        {value: "base", label: "Base"},
                        {value: "surface0", label: "Surface"},
                        {value: "accent", label: "Accent"},
                        {value: "custom", label: "Custom colour…"}
                    ]
                    onEdited: next => {
                        if (next === "custom") {
                            root.activeColorKey = "bgColor";
                            if (!root.panel.bgColor || !String(root.panel.bgColor).startsWith("#"))
                                root.change("bgColor", Theme.base.toString());
                        } else {
                            if (root.activeColorKey === "bgColor") root.activeColorKey = "";
                            root.change("bgColor", next);
                        }
                    }
                }

                // Border colour (Hairline, Theme role, or custom HSV ColourEditor).
                Field {
                    title: "Border colour"
                    kind: "choice"
                    value: root.colorChoiceValue(root.panel.borderColor || "", ["hairline", "accent", "cyan", "rose"])
                    choices: [
                        {value: "", label: "Theme hairline"},
                        {value: "accent", label: "Accent"},
                        {value: "cyan", label: "Cyan"},
                        {value: "rose", label: "Rose"},
                        {value: "custom", label: "Custom colour…"}
                    ]
                    onEdited: next => {
                        if (next === "custom") {
                            root.activeColorKey = "borderColor";
                            if (!root.panel.borderColor || !String(root.panel.borderColor).startsWith("#"))
                                root.change("borderColor", Theme.accent.toString());
                        } else {
                            if (root.activeColorKey === "borderColor") root.activeColorKey = "";
                            root.change("borderColor", next);
                        }
                    }
                }

                // Inline ColourEditor when editing custom surface or border colour.
                ColumnLayout {
                    visible: root.activeColorKey !== "" || String(root.panel.bgColor || "").startsWith("#") || String(root.panel.borderColor || "").startsWith("#")
                    Layout.fillWidth: true
                    Layout.topMargin: 8
                    spacing: 8
                    RowLayout {
                        Layout.fillWidth: true
                        ArchiveButton {
                            text: "Surface colour"
                            checked: (root.activeColorKey || (String(root.panel.bgColor || "").startsWith("#") ? "bgColor" : "borderColor")) === "bgColor"
                            onClicked: root.activeColorKey = "bgColor"
                        }
                        ArchiveButton {
                            text: "Border colour"
                            checked: (root.activeColorKey || (String(root.panel.bgColor || "").startsWith("#") ? "bgColor" : "borderColor")) === "borderColor"
                            onClicked: root.activeColorKey = "borderColor"
                        }
                        Item { Layout.fillWidth: true }
                    }
                    ColourEditor {
                        readonly property string targetKey: root.activeColorKey || (String(root.panel.bgColor || "").startsWith("#") ? "bgColor" : "borderColor")
                        Layout.fillWidth: true
                        valueColor: root.resolveColor(root.panel[targetKey] || "", targetKey === "borderColor" ? Theme.accent : Theme.base)
                        onEdited: next => root.change(targetKey, next.toString())
                    }
                }

                Field {
                    title: "Panel opacity"
                    kind: "slider"
                    minimum: 0; maximum: 100; unit: "%"
                    value: root.panel.opacity !== undefined && root.panel.opacity !== null
                        ? Math.round(Number(root.panel.opacity) * 100)
                        : (root.panel.look === "solid" ? 100 : Math.round(Store.value("theme:" + Theme.themeId, "glass", 0.72) * 100))
                    onEdited: next => root.change("opacity", Math.round(next) / 100)
                }
                Field {
                    title: "Corner rounding"
                    kind: "slider"
                    minimum: 0; maximum: 32; unit: " px"
                    value: root.panel.radius !== undefined && root.panel.radius !== null
                        ? Math.round(Number(root.panel.radius))
                        : (root.panel.floating || root.panel.width === "islands" || root.panel.width === "capsules" || root.panel.width === "dock" ? 14 : 0)
                    onEdited: next => root.change("radius", Math.round(next))
                }
                Field {
                    title: "Edge margin"
                    kind: "slider"
                    minimum: 0; maximum: 24; unit: " px"
                    value: root.panel.margin !== undefined && root.panel.margin !== null
                        ? Math.round(Number(root.panel.margin))
                        : (root.panel.floating ? 6 : 0)
                    onEdited: next => root.change("margin", Math.round(next))
                }
                Field {
                    title: "Border width"
                    kind: "slider"
                    minimum: 0; maximum: 4; unit: " px"
                    value: root.panel.borderWidth !== undefined && root.panel.borderWidth !== null
                        ? Math.round(Number(root.panel.borderWidth)) : 1
                    onEdited: next => root.change("borderWidth", Math.round(next))
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            spacing: 14
            PanelPreview {
                Layout.fillWidth: true
                panels: root.panels
                selectedIndex: root.panelIndex
                displayName: root.output === "*" ? "Shared defaults · current draft" : root.output + " · current draft"
                onPanelClicked: idx => root.panelIndex = idx
            }
            Label {
                text: "Current draft · " + root.panels.length + " panels · " + (root.panel.items || []).length + " widgets in the selected panel"
                color: Theme.subtext
                font.pixelSize: Theme.captionSize
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }
            SettingGroup {
                visible: !!root.preset
                title: "Saved preset preview"
                PanelPreview {
                    visible: !!root.preset
                    Layout.fillWidth: true
                    Layout.topMargin: 10
                    displayName: root.preset ? root.preset.name + " · saved layout" : ""
                    panels: root.preset ? ((root.preset.layout.monitors[root.output] || root.preset.layout.monitors["*"] || Object.values(root.preset.layout.monitors)[0] || {}).panels || []) : []
                }
            }
        }
    }
}
