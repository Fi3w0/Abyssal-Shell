import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Control {
    id: root
    property string settingId: ""
    property int revision: 0
    readonly property bool modified: { revision; return !!settingId && Store.settingModified(settingId); }
    Connections { target: Store; function onChanged() { root.revision++; } }
    function reveal() { if (settingId && Navigation.target === settingId) { root.forceActiveFocus(); Navigation.reveal(root); } }
    Component.onCompleted: Qt.callLater(reveal)
    Connections { target: Navigation; function onTargetChanged() { Qt.callLater(root.reveal); } }
    property string title
    property string hint: ""
    property string kind: "text"
    property var value
    property var choices: []
    property real minimum: 0
    property real maximum: 100
    property real step: 1
    property string unit: ""
    signal edited(var next)
    implicitWidth: 380
    implicitHeight: contentItem.implicitHeight + topPadding + bottomPadding
    padding: 0
    topPadding: 12 * Theme.density
    bottomPadding: 12 * Theme.density
    Layout.fillWidth: true
    contentItem: GridLayout {
        columns: ["engine", "layouts", "presets"].includes(root.kind) || (root.width < 480 && ["choice", "text"].includes(root.kind)) ? 1 : 2
        columnSpacing: 20 * Theme.density
        rowSpacing: 8 * Theme.density
        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: root.width * 0.45
            spacing: 4
            Label { text: root.title; color: Theme.text; font.pixelSize: Theme.bodySize; font.weight: Font.Medium; wrapMode: Text.WordWrap; Layout.fillWidth: true }
            ArchiveButton { objectName: "revertSetting"; visible: root.modified; text: "Revert this change"; onClicked: Store.revertSetting(root.settingId) }
            Label { visible: root.hint !== ""; text: root.hint; color: Theme.subtext; font.pixelSize: Theme.captionSize; wrapMode: Text.WordWrap; Layout.fillWidth: true }
        }
        Loader {
            Layout.fillWidth: parent.columns === 1
            Layout.preferredWidth: root.kind === "bool" ? 44 : root.kind === "number" ? 158 : ["engine", "layouts", "presets"].includes(root.kind) ? root.width : 220
            Layout.maximumWidth: root.availableWidth
            Layout.alignment: Qt.AlignRight
            sourceComponent: ({bool: toggle, number: number, choice: choice, real: realNumber, slider: slider, engine: enginePicker, presets: presets, layouts: layouts})[root.kind] || input
        }
    }
    background: Rectangle { color: root.settingId && Navigation.target === root.settingId ? Theme.glowSoft : "transparent"; border.color: root.settingId && Navigation.target === root.settingId ? Theme.glowEdge : "transparent"; radius: Theme.radius; Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.edge } }
    Component { id: toggle; ArchiveSwitch { objectName: "switch"; Accessible.name: root.title; Accessible.description: root.hint; checked: !!root.value; onToggled: root.edited(checked) } }
    Component { id: number; ArchiveSpinBox { objectName: "stepper"; from: root.minimum; to: root.maximum; value: Number(root.value) || 0; editable: true; Accessible.name: root.title; Accessible.description: root.hint; onValueModified: root.edited(value) } }
    Component {
        id: choice
        ArchiveComboBox {
            objectName: "choice"
            model: root.choices; textRole: "label"; valueRole: "value"
            currentIndex: root.choices.findIndex(v => v.value === root.value)
            Accessible.name: root.title; Accessible.description: root.hint
            onActivated: root.edited(currentValue)
        }
    }
    Component { id: input; ArchiveTextField { text: String(root.value === undefined ? "" : root.value); Accessible.name: root.title; Accessible.description: root.hint; onEditingFinished: if (text !== String(root.value)) root.edited(text) } }
    Component {
        id: realNumber
        ArchiveTextField {
            objectName: "realValue"
            text: String(root.value); Accessible.name: root.title; Accessible.description: root.hint
            validator: DoubleValidator { bottom: root.minimum; top: root.maximum; notation: DoubleValidator.StandardNotation; locale: "C" }
            onEditingFinished: if (acceptableInput) root.edited(Number(text))
        }
    }
    Component {
        id: slider
        RowLayout {
            spacing: 10
            ArchiveSlider { id: range; objectName: "slider"; Layout.fillWidth: true; from: root.minimum; to: root.maximum; stepSize: root.step; value: Number(root.value) || 0; Accessible.name: root.title; Accessible.description: root.hint; onMoved: root.edited(value) }
            ArchiveTextField {
                Layout.preferredWidth: 72
                text: String(Number(range.value.toFixed(root.step < 1 ? 2 : 0)))
                objectName: "numericValue"
                Accessible.name: root.title + " numeric value"
                validator: DoubleValidator { bottom: root.minimum; top: root.maximum; notation: DoubleValidator.StandardNotation; locale: "C" }
                onEditingFinished: if (acceptableInput) root.edited(Number(text))
                ToolTip.visible: activeFocus && !acceptableInput
                ToolTip.text: "Enter a value from " + root.minimum + " to " + root.maximum
            }
            Label { text: root.unit; color: Theme.subtext; visible: !!text }
        }
    }
    Component { id: enginePicker; EnginePicker { value: root.value; onSelected: next => root.edited(next) } }
    Component { id: presets; WidthPresets { value: root.value; onEdited: next => root.edited(next) } }
    Component { id: layouts; KeyboardLayouts { value: root.value; onEdited: next => root.edited(next) } }
}
