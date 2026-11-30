import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root
    objectName: "windowRulesPage"
    signal editSource(string path)
    property var entries: []
    property var selected: ({})
    property int selectedIndex: 0
    property bool editing: false
    property string error: ""
    readonly property bool compact: width < 820
    readonly property var fields: Store.windowRuleFields
    readonly property var values: selected.values || ({})
    readonly property var locked: selected.locked || []
    readonly property bool editable: !!selected.token && !selected.readOnly && Store.desktopEditable
    function refresh() {
        entries = Store.windowRules;
        const index = entries.findIndex(v => v.document === selected.document && v.token === selected.token);
        selectedIndex = index >= 0 ? index : Math.max(0, Math.min(selectedIndex, entries.length - 1));
        selected = entries[selectedIndex] || {};
    }
    function choose(entry) { selected = entry; selectedIndex = entries.findIndex(v => v.document === entry.document && v.token === entry.token); editing = true; error = ""; }
    function change(key, value) {
        const next = Store.setWindowRule(selected.document, selected.token, key, value);
        if (next.token) { selected = next; error = ""; }
        else error = Store.message;
    }
    Component.onCompleted: refresh()
    Connections { target: Store; function onChanged() { Qt.callLater(root.refresh); } }
    RowLayout {
        anchors.fill: parent
        spacing: 16 * Theme.density
        ColumnLayout {
            visible: !root.compact || !root.editing
            Layout.fillHeight: true
            Layout.fillWidth: root.compact
            Layout.preferredWidth: root.compact ? root.width : 248
            Layout.minimumWidth: root.compact ? 0 : 220
            spacing: 10
            ArchiveButton { objectName: "addWindowRule"; Layout.fillWidth: true; text: "Add rule"; enabled: Store.desktopEditable; onClicked: { newCondition.text = ""; root.error = ""; addDialog.open(); } }
            ArchiveTextField { id: filter; objectName: "filterWindowRules"; Layout.fillWidth: true; placeholderText: "Find a rule…"; Accessible.name: "Find a window rule" }
            Label { Layout.fillWidth: true; text: "Rules in application order"; font.pixelSize: Theme.captionSize; color: Theme.subtext; wrapMode: Text.WordWrap }
            ListView {
                id: rulesList
                objectName: "windowRulesList"
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 6
                model: root.entries.filter(v => !filter.text || (v.title + " " + v.summary + " " + v.source).toLowerCase().includes(filter.text.toLowerCase()))
                ScrollBar.vertical: ScrollBar {}
                Keys.onReturnPressed: if (currentIndex >= 0 && currentIndex < count) root.choose(model[currentIndex])
                Keys.onEnterPressed: if (currentIndex >= 0 && currentIndex < count) root.choose(model[currentIndex])
                delegate: ItemDelegate {
                    id: ruleButton
                    required property var modelData
                    required property int index
                    width: rulesList.width
                    height: contentItem.implicitHeight + 20
                    padding: 10
                    highlighted: modelData.token === root.selected.token && modelData.document === root.selected.document
                    Accessible.name: modelData.title + ", " + modelData.summary
                    onClicked: { rulesList.currentIndex = index; root.choose(modelData); }
                    contentItem: ColumnLayout {
                        spacing: 5
                        Label { textFormat: Text.PlainText; text: ruleButton.modelData.title; Layout.fillWidth: true; font.pixelSize: Theme.bodySize; color: ruleButton.highlighted ? Theme.glow : Theme.text; elide: Text.ElideRight }
                        Label { textFormat: Text.PlainText; text: ruleButton.modelData.summary; Layout.fillWidth: true; font.pixelSize: Theme.captionSize; color: Theme.subtext; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight }
                        Label { text: ruleButton.modelData.order + ". " + ruleButton.modelData.source.split("/").pop() + ":" + ruleButton.modelData.line; Layout.fillWidth: true; font.pixelSize: Theme.captionSize; color: Theme.subtext; elide: Text.ElideMiddle }
                    }
                    background: Rectangle { color: ruleButton.highlighted ? Theme.glowSoft : ruleButton.hovered ? Theme.glass : Theme.deep; border.color: ruleButton.visualFocus ? Theme.glow : ruleButton.highlighted ? Theme.glowEdge : Theme.edge; radius: Theme.radius }
                }
                Label { anchors.centerIn: parent; width: parent.width - 20; visible: !rulesList.count; text: root.entries.length ? "No matching rules" : "No window rules yet.\nAdd a rule to start."; color: Theme.subtext; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter }
            }
        }
        ColumnLayout {
            visible: (!root.compact || root.editing) && !!root.selected.token
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: 0
            RowLayout {
                Layout.fillWidth: true
                ArchiveButton { visible: root.compact; objectName: "backToWindowRules"; text: "Back to rules"; onClicked: root.editing = false }
                Label { textFormat: Text.PlainText; text: root.selected.title || ""; color: Theme.text; font.pixelSize: Theme.bodySize; font.bold: true; Layout.fillWidth: true; elide: Text.ElideRight }
                ArchiveButton { text: "Remove"; enabled: root.editable; onClicked: removeDialog.open() }
            }
            Label { text: root.selected.source || ""; color: Theme.subtext; font.pixelSize: Theme.captionSize; Layout.fillWidth: true; elide: Text.ElideMiddle }
            Label { visible: !!root.error; text: root.error; color: Theme.danger; font.pixelSize: Theme.captionSize; wrapMode: Text.WordWrap; Layout.fillWidth: true }
            ScrollView {
                id: editorScroll
                objectName: "windowRuleEditorScroll"
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: availableWidth
                clip: true
                ColumnLayout {
                    width: editorScroll.availableWidth
                    spacing: 14 * Theme.density
                    Label { text: "Several rules can affect the same window. Properties not listed here stay unchanged."; color: Theme.subtext; font.pixelSize: Theme.captionSize; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                    Label { visible: !Store.desktopEditable; text: "Saving rules needs TideWM’s wavefmt validator."; color: Theme.warn; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                    Label { visible: !!root.selected.reason; text: root.selected.reason || ""; color: Theme.warn; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                    SettingGroup {
                        title: "For which windows"
                        Repeater {
                            model: root.fields.filter(f => f.criterion && !f.advanced)
                            RuleField { required property var modelData; definition: modelData }
                        }
                        ArchiveSwitch { id: advanced; objectName: "advancedRuleConditions"; text: "Advanced conditions" }
                        Repeater {
                            model: advanced.checked ? root.fields.filter(f => f.criterion && f.advanced && root.values[f.key] !== undefined) : []
                            RuleField { required property var modelData; definition: modelData }
                        }
                        PropertyPicker { visible: advanced.checked; groupName: "Match"; label: "Add condition…" }
                    }
                    Label { text: "What to change"; color: Theme.text; font.pixelSize: Theme.bodySize; font.bold: true; Layout.fillWidth: true }
                    Repeater {
                        model: ["Placement", "Appearance", "Behaviour"]
                        SettingGroup {
                            id: effectGroup
                            required property string modelData
                            title: modelData
                            Repeater {
                                model: root.fields.filter(f => f.group === modelData && root.values[f.key] !== undefined)
                                RuleField { required property var modelData; definition: modelData }
                            }
                            PropertyPicker { groupName: effectGroup.modelData; label: "Add property…" }
                        }
                    }
                    SettingGroup {
                        visible: root.locked.length > 0 || !!root.selected.reason
                        title: "Additional source settings"
                        Label { text: "This rule also has custom conditions, expressions or decoration settings. They are preserved when you edit the fields above."; color: Theme.subtext; font.pixelSize: Theme.captionSize; Layout.fillWidth: true; wrapMode: Text.WordWrap }
                        ArchiveButton { text: "Edit source in Expert"; onClicked: root.editSource(root.selected.source) }
                    }
                    Item { Layout.preferredHeight: 12 }
                }
            }
        }
    }
    component RuleField: ColumnLayout {
        id: ruleField
        required property var definition
        Layout.fillWidth: true
        spacing: 0
        Field {
            objectName: "rule-field-" + ruleField.definition.key
            title: ruleField.definition.title
            enabled: root.editable && !root.locked.includes(ruleField.definition.key)
            hint: root.locked.includes(ruleField.definition.key) ? "Custom value — edit in Expert" : (ruleField.definition.placement ? "At next opening" : "")
            kind: ruleField.definition.kind === "bool" ? "choice" : ruleField.definition.kind
            choices: ruleField.definition.kind === "bool" ? [{value: true, label: "On"}, {value: false, label: ["float", "tile", "pin", "maximize", "fullscreen", "no_focus", "pseudo_tile", "persistent_size", "block_capture", "swallow"].includes(ruleField.definition.key) ? "Do not enable" : "Off"}] : ruleField.definition.choices || []
            minimum: ruleField.definition.min || 0
            maximum: ruleField.definition.max || 100
            value: root.values[ruleField.definition.key] === undefined ? "" : root.values[ruleField.definition.key]
            onEdited: next => root.change(ruleField.definition.key, next === "" ? null : next)
        }
        ArchiveButton {
            visible: root.values[ruleField.definition.key] !== undefined
            enabled: root.editable && !root.locked.includes(ruleField.definition.key)
            objectName: "unset-rule-" + ruleField.definition.key
            text: "Do not change"
            Accessible.name: "Do not change " + ruleField.definition.title.toLowerCase()
            onClicked: root.change(ruleField.definition.key, null)
        }
    }
    component PropertyPicker: ArchiveComboBox {
        id: picker
        objectName: "rule-property-picker-" + groupName
        required property string groupName
        required property string label
        Layout.fillWidth: true
        enabled: root.editable
        readonly property var options: root.fields.filter(f => f.group === groupName && root.values[f.key] === undefined && !root.locked.includes(f.key) && (groupName !== "Match" || f.advanced) && !(root.values.on_workspace !== undefined && f.placement) && !(f.key === "on_workspace" && root.fields.some(p => p.placement && root.values[p.key] !== undefined)))
        model: [{key: "", title: label}].concat(options)
        textRole: "title"
        Accessible.name: groupName === "Match" ? "Add window condition" : "Add " + groupName.toLowerCase() + " property"
        onActivated: index => {
            if (index <= 0) return;
            const field = options[index - 1];
            if (["text", "number"].includes(field.kind)) {
                editProperty.definition = field;
                propertyValue.text = field.kind === "number" ? String(field.min || 0) : "";
                propertyDialog.open();
            } else root.change(field.key, field.default !== undefined ? field.default : true);
            currentIndex = 0;
        }
    }
    Dialog {
        id: addDialog
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(460, Overlay.overlay ? Overlay.overlay.width - 40 : root.width)
        modal: true
        title: "Add window rule"
        standardButtons: Dialog.Cancel
        contentItem: ColumnLayout {
            ArchiveComboBox { id: conditionKind; Layout.fillWidth: true; model: ["Application ID", "Title contains"]; Accessible.name: "Window condition" }
            ArchiveTextField { id: newCondition; objectName: "newRuleCondition"; Layout.fillWidth: true; placeholderText: conditionKind.currentIndex === 0 ? "Application ID, for example kitty" : "Part of the window title"; Accessible.name: "Condition value" }
            Label { visible: !!root.error; text: root.error; color: Theme.danger; wrapMode: Text.WordWrap; Layout.fillWidth: true }
            ArchiveButton { objectName: "confirmNewRule"; text: "Add to draft"; enabled: newCondition.text.trim().length > 0; onClicked: { const rule = Store.addWindowRule({[conditionKind.currentIndex === 0 ? "app_id" : "title"]: newCondition.text}); if (rule.token) { root.refresh(); root.choose(rule); addDialog.close(); } else root.error = Store.message; } }
        }
    }
    QtObject { id: editProperty; property var definition: ({}) }
    Dialog {
        id: propertyDialog
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(460, Overlay.overlay ? Overlay.overlay.width - 40 : root.width)
        modal: true
        title: editProperty.definition.title || "Rule property"
        standardButtons: Dialog.Cancel
        contentItem: ColumnLayout {
            ArchiveTextField { id: propertyValue; Layout.fillWidth: true; Accessible.name: editProperty.definition.title || "Rule value" }
            Label { visible: ["size", "position"].includes(editProperty.definition.key); text: editProperty.definition.key === "size" ? "Width × height in logical pixels, for example 800x600" : "X × Y in logical pixels, for example -10x20"; color: Theme.subtext; wrapMode: Text.WordWrap; Layout.fillWidth: true }
            Label { visible: !!root.error; text: root.error; color: Theme.danger; wrapMode: Text.WordWrap; Layout.fillWidth: true }
            ArchiveButton { text: "Add to draft"; onClicked: { root.change(editProperty.definition.key, editProperty.definition.kind === "number" ? Number(propertyValue.text) : propertyValue.text); if (!root.error) propertyDialog.close(); } }
        }
    }
    Dialog {
        id: removeDialog
        width: Math.min(460, Overlay.overlay ? Overlay.overlay.width - 40 : root.width)
        parent: Overlay.overlay
        anchors.centerIn: parent
        title: "Remove this rule?"
        modal: true
        standardButtons: Dialog.Ok | Dialog.Cancel
        onAccepted: { if (Store.removeWindowRule(root.selected.document, root.selected.token)) { root.refresh(); if (!root.entries.length) root.editing = false; } else root.error = Store.message; }
        Label { text: "The removal stays in the draft until you save. You can undo it."; width: 340; wrapMode: Text.WordWrap; color: Theme.text }
    }
}
