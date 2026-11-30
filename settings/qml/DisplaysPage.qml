import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
ColumnLayout {
    id: root
    property var displays: Store.displayState()
    property int selected: 0
    readonly property var current: displays[selected] || ({})
    readonly property var position: current.position || {x: 0, y: 0}
    readonly property real canvasScale: .075
    function change(key, value) { const list = JSON.parse(JSON.stringify(displays)); list[selected][key] = value; displays = list; }
    function place(index, x, y) { const list = JSON.parse(JSON.stringify(displays)); list[index].position = {x: Math.round(x), y: Math.round(y)}; displays = list; }
    spacing: 16
    SettingGroup {
        title: "Arrange connected displays"
        Label { text: "Drag a screen to arrange it, or enter exact coordinates below. Changes are tested live and revert after 15 seconds unless kept. Keeping adds the arrangement to your draft."; color: Theme.subtext; wrapMode: Text.WordWrap; Layout.fillWidth: true }
        Rectangle {
            Layout.fillWidth: true; Layout.preferredHeight: 280
            color: Theme.deep; radius: Theme.radius; clip: true
            Label { anchors.centerIn: parent; visible: !root.displays.length; text: "Display management is unavailable. Install wlr-randr and run Settings in TideWM."; color: Theme.subtext; width: parent.width - 40; wrapMode: Text.WordWrap }
            Item {
                x: 40; y: 55
                Repeater {
                    model: root.displays
                    Rectangle {
                        id: screenRect
                        required property var modelData
                        required property int index
                        readonly property var mode: (modelData.modes || []).find(m => m.current) || {width: 1280, height: 720}
                        readonly property bool rotated: ["90", "270", "flipped-90", "flipped-270"].includes(modelData.transform)
                        x: modelData.position.x * root.canvasScale
                        y: modelData.position.y * root.canvasScale
                        width: (rotated ? mode.height : mode.width) / modelData.scale * root.canvasScale
                        height: (rotated ? mode.width : mode.height) / modelData.scale * root.canvasScale
                        radius: 5; color: root.selected === index ? Theme.glowSoft : Theme.glass; border.color: root.selected === index ? Theme.glow : Theme.edge
                        Label { anchors.centerIn: parent; width: parent.width - 8; text: screenRect.modelData.name; elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter; color: Theme.text }
                        TapHandler { onTapped: root.selected = screenRect.index }
                        DragHandler {
                            enabled: !Store.displayCountdown
                            onActiveChanged: { if (active) root.selected = screenRect.index; else { root.place(screenRect.index, screenRect.x / root.canvasScale, screenRect.y / root.canvasScale); screenRect.x = Qt.binding(() => screenRect.modelData.position.x * root.canvasScale); screenRect.y = Qt.binding(() => screenRect.modelData.position.y * root.canvasScale); } }
                        }
                    }
                }
            }
        }
        ArchiveComboBox { Layout.fillWidth: true; model: root.displays; textRole: "name"; currentIndex: root.selected; onActivated: root.selected = currentIndex }
        Field { title: "Horizontal position"; kind: "number"; minimum: -32768; maximum: 32768; value: root.position.x; enabled: !!root.displays.length; onEdited: next => root.place(root.selected, next, root.position.y) }
        Field { title: "Vertical position"; kind: "number"; minimum: -32768; maximum: 32768; value: root.position.y; enabled: !!root.displays.length; onEdited: next => root.place(root.selected, root.position.x, next) }
        Field { title: "Scale"; kind: "choice"; choices: [.5, .75, 1, 1.25, 1.5, 1.75, 2, 2.5, 3, 4].map(v => ({value: v, label: Math.round(v * 100) + "%"})); value: root.current.scale; onEdited: next => root.change("scale", next) }
        Field { title: "Rotation"; kind: "choice"; choices: ["normal", "90", "180", "270", "flipped", "flipped-90", "flipped-180", "flipped-270"].map(v => ({value: v, label: v})); value: root.current.transform; onEdited: next => root.change("transform", next) }
        Label { text: "Current mode: " + ((root.current.modes || []).filter(v => v.current).map(v => v.width + " × " + v.height + " @ " + Number(v.refresh).toFixed(2) + " Hz").join(", ") || "Unavailable") + ". This TideWM version exposes the current mode; resolution changes and disabling an output need compositor support."; color: Theme.subtext; Layout.fillWidth: true; wrapMode: Text.WordWrap }
        RowLayout {
            ArchiveButton { text: "Refresh"; enabled: !Store.displayPreview; onClicked: root.displays = Store.displayState() }
            ArchiveButton { objectName: "testDisplays"; text: "Test arrangement"; enabled: !!root.displays.length && !Store.displayCountdown; onClicked: Store.testDisplays(root.displays) }
        }
    }
    Label { text: Store.message; color: Theme.subtext; wrapMode: Text.WordWrap; Layout.fillWidth: true }
}
