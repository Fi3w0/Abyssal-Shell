import QtQuick
import QtQuick.Layouts
import "../components"
import "../services"
import "../components/SystemStat.js" as Stat

// Details for the "system" widget: a meter per stat, the CPU history and the
// busiest processes (polled by SystemInfo only while the popup is open).
ColumnLayout {
    id: root

    property bool showBack: false
    property bool active: false
    signal back()

    // The opening widget's options (stats, units, GPU, sections).
    readonly property var opts: {
        const d = Shell.detail
        const panel = d ? PanelLayout.panelsFor(d.output).find(p => p.edge === d.edge) : null
        const item = panel ? (panel.items || []).find(i => i && i.id === "system") : null
        return item || ({})
    }
    readonly property var gpu: GpuStats.device(opts.gpu || "auto")
    // Ids only, as a string: the rows (and their meter animations) survive
    // each stats tick; values update inside the delegates.
    readonly property string rowsKey: JSON.stringify(Stat.ids.filter(id => Stat.info(id, SystemInfo, gpu, opts).available))
    readonly property var rows: JSON.parse(rowsKey)
    readonly property bool showGraph: opts.graph !== false
    readonly property bool showProcesses: opts.processes !== false
    readonly property int processCount: opts.processCount ?? 5

    readonly property var processes: SystemInfo.processes

    Binding { target: SystemInfo; property: "processWatch"; value: root.active && root.showProcesses }
    Binding { target: SystemInfo; property: "processCount"; value: root.processCount }

    spacing: 8
    implicitWidth: 300

    onActiveChanged: if (active) SystemInfo.refreshFast()

    PageHeader {
        icon: "gauge"
        title: "System"
        showBack: root.showBack
        onBack: root.back()
    }

    Repeater {
        model: root.rows
        delegate: ColumnLayout {
            required property var modelData
            readonly property var info: Stat.info(modelData, SystemInfo, root.gpu, root.opts)
            Layout.fillWidth: true
            spacing: 4
            RowLayout {
                Layout.fillWidth: true
                Icon { name: info.icon; size: 14; color: Theme.subtext }
                Text { text: Stat.names[modelData]; color: Theme.subtext; font { family: Theme.font; pixelSize: 11 } }
                Item { Layout.fillWidth: true }
                Text {
                    text: info.detail
                    color: info.level === "warn" ? Theme.warn : info.level === "danger" ? Theme.danger : Theme.text
                    font { family: Theme.monoFont; pixelSize: 11; bold: true }
                    elide: Text.ElideRight
                    Layout.maximumWidth: 200
                }
            }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 4
                radius: 2
                color: Theme.alpha(Theme.text, 0.1)
                Rectangle {
                    width: parent.width * Math.max(0, Math.min(1, info.frac))
                    height: parent.height; radius: 2
                    color: info.level === "warn" ? Theme.warn : info.level === "danger" ? Theme.danger : Theme.accent
                    Behavior on width { NumberAnimation { duration: Theme.anim } }
                }
            }
        }
    }

    // CPU history, one sample every 5 s (SystemInfo keeps the last 40).
    Canvas {
        id: graph
        visible: root.showGraph && SystemInfo.cpuHistory.length > 1
        Layout.fillWidth: true
        Layout.topMargin: 4
        implicitHeight: 40
        readonly property var points: SystemInfo.cpuHistory
        Rectangle { anchors.fill: parent; z: -1; radius: 4; color: Theme.alpha(Theme.text, 0.04) }
        onPointsChanged: requestPaint()
        onWidthChanged: requestPaint()
        onPaint: {
            const g = getContext("2d")
            g.reset()
            const p = points, n = p.length
            if (n < 2) return
            const step = width / 39
            const x0 = width - (n - 1) * step
            g.beginPath()
            g.moveTo(x0, height)
            for (let i = 0; i < n; i++) g.lineTo(x0 + i * step, height - p[i] / 100 * (height - 2))
            g.lineTo(width, height)
            g.closePath()
            g.fillStyle = Theme.alpha(Theme.accent, 0.18)
            g.fill()
            g.beginPath()
            for (let i = 0; i < n; i++) g.lineTo(x0 + i * step, height - p[i] / 100 * (height - 2))
            g.strokeStyle = Theme.accent
            g.lineWidth = 1.5
            g.stroke()
        }
    }

    ColumnLayout {
        visible: root.showProcesses && root.processes.length > 0
        Layout.fillWidth: true
        Layout.topMargin: 4
        spacing: 3
        SectionLabel { text: "Processes" }
        Repeater {
            model: root.processes
            delegate: RowLayout {
                required property var modelData
                Layout.fillWidth: true
                Text {
                    text: modelData.name
                    color: Theme.text
                    font { family: Theme.font; pixelSize: 11 }
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
                Text {
                    text: modelData.cpu.toFixed(1) + "%"
                    color: Theme.subtext
                    font { family: Theme.monoFont; pixelSize: 10 }
                    horizontalAlignment: Text.AlignRight
                    Layout.preferredWidth: 46
                }
                Text {
                    text: modelData.rssMb >= 1024 ? (modelData.rssMb / 1024).toFixed(1) + "G" : Math.round(modelData.rssMb) + "M"
                    color: Theme.subtext
                    font { family: Theme.monoFont; pixelSize: 10 }
                    horizontalAlignment: Text.AlignRight
                    Layout.preferredWidth: 46
                }
            }
        }
    }

    TextButton {
        Layout.alignment: Qt.AlignRight
        text: "Open system monitor"
        onClicked: {
            Shell.detail = null
            SystemInfo.openMonitor(root.opts.monitor, root.opts.monitorTerminal)
        }
    }
}
