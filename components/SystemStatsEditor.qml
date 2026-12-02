import QtQuick
import QtQuick.Layouts
import "../services"
import "SystemStat.js" as Stat

// Which stats the "system" widget shows, in what order, and how: shown ones
// first (in order, with up/down), then the hidden ones to switch back on.
ColumnLayout {
    id: root
    property var value
    signal changed(var stats)

    readonly property var shown: Stat.normalize(value)
    readonly property var rows: shown.map(s => ({ id: s.id, style: s.style, on: true }))
        .concat(Stat.ids.filter(id => !shown.some(s => s.id === id)).map(id => ({ id: id, style: "text", on: false })))
    spacing: 4

    function commit(list) { changed(list.map(s => ({ id: s.id, style: s.style }))) }
    function move(i, by) {
        const list = shown.slice()
        const j = i + by
        if (j < 0 || j >= list.length) return
        const item = list.splice(i, 1)[0]
        list.splice(j, 0, item)
        commit(list)
    }

    Repeater {
        model: root.rows
        delegate: RowLayout {
            id: line
            required property var modelData
            required property int index
            Layout.fillWidth: true
            spacing: 6
            opacity: modelData.on ? 1 : 0.55

            Switch {
                checked: line.modelData.on
                onToggled: root.commit(line.modelData.on ? root.shown.filter(s => s.id !== line.modelData.id)
                                                         : root.shown.concat([{ id: line.modelData.id, style: "text" }]))
            }
            Text {
                text: Stat.names[line.modelData.id]
                color: Theme.text
                font { family: Theme.font; pixelSize: 12 }
                Layout.preferredWidth: 70
            }
            OptionPicker {
                Layout.fillWidth: true
                enabled: line.modelData.on
                options: Stat.styles.map(s => ({ value: s[0], label: s[1] }))
                selectedValue: line.modelData.style
                onPicked: v => root.commit(root.shown.map(s => s.id === line.modelData.id ? { id: s.id, style: v } : s))
            }
            BarButton {
                icon: "arrow-up"; iconSize: 14; implicitWidth: 24; implicitHeight: 24
                enabled: line.modelData.on && line.index > 0
                opacity: enabled ? 1 : 0.3
                onClicked: root.move(line.index, -1)
            }
            BarButton {
                icon: "arrow-down"; iconSize: 14; implicitWidth: 24; implicitHeight: 24
                enabled: line.modelData.on && line.index < root.shown.length - 1
                opacity: enabled ? 1 : 0.3
                onClicked: root.move(line.index, 1)
            }
        }
    }
}
