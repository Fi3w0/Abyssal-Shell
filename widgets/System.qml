import QtQuick
import "../components"
import "../services"
import "../components/SystemStat.js" as Stat

// One chip for the machine's stats (memory, CPU, GPU, temperatures, battery)
// instead of a chip each. Every stat is shown as a value, a small meter or
// just its icon, in the order the user set. Clicks open the details popup,
// a system monitor, or nothing, per mouse button.
Item {
    id: root
    property var ctx
    readonly property var opts: ctx && ctx.options ? ctx.options : ({})
    readonly property bool vertical: ctx ? ctx.vertical : false
    readonly property var gpu: GpuStats.device(opts.gpu || "auto")
    readonly property var stats: Stat.normalize(opts.stats).map(s => Object.assign({ info: Stat.info(s.id, SystemInfo, root.gpu, root.opts) }, s))
                                                     .filter(s => s.info.available)
    readonly property bool shown: stats.length > 0
    readonly property bool open: Shell.detail !== null && Shell.detail.page === "system" && Shell.detail.output === (ctx ? ctx.output : "")

    implicitHeight: vertical ? col.implicitHeight + 12 : 28
    implicitWidth: vertical ? 32 : row.implicitWidth + 18
    readonly property real minimumContentWidth: vertical ? col.implicitWidth + 2 : row.implicitWidth + 2
    readonly property real minimumContentHeight: vertical ? col.implicitHeight + 2 : row.implicitHeight + 2

    function tint(level) {
        return level === "warn" ? Theme.warn : level === "danger" ? Theme.danger : level === "ok" ? Theme.success : Theme.subtext
    }

    function runAction(action) {
        if (action === "panel") {
            if (!ctx) return
            const p = root.mapToItem(null, root.width / 2, root.height / 2)
            Shell.toggleDetail(ctx.output, ctx.edge, "system", ctx.vertical ? p.y : p.x, ctx.thickness)
        } else if (action === "monitor") {
            SystemInfo.openMonitor(opts.monitor, opts.monitorTerminal)
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: root.vertical ? 9 : height / 2
        color: root.open ? Theme.accentSoft : area.containsMouse ? Theme.hover : "transparent"
        Behavior on color { ColorAnimation { duration: Theme.anim } }
    }

    component Meter: Rectangle {
        property real frac: 0
        property color fill: Theme.subtext
        radius: height / 2
        color: Theme.alpha(Theme.text, 0.12)
        Rectangle {
            width: parent.width * Math.max(0, Math.min(1, parent.frac))
            height: parent.height
            radius: parent.radius
            color: parent.fill
            Behavior on width { NumberAnimation { duration: Theme.anim } }
        }
    }

    Row {
        id: row
        visible: !root.vertical
        anchors.centerIn: parent
        spacing: opts.gap ?? 9
        Repeater {
            model: root.vertical ? [] : root.stats
            delegate: Row {
                required property var modelData
                spacing: 4
                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: modelData.info.icon; size: 15
                    color: root.tint(modelData.info.level)
                }
                Text {
                    visible: modelData.style === "text"
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.info.value
                    color: modelData.info.level === "warn" ? Theme.warn : Theme.text
                    font { family: Theme.font; pixelSize: 11; bold: true }
                }
                Meter {
                    visible: modelData.style === "bar"
                    anchors.verticalCenter: parent.verticalCenter
                    width: 18; height: 4
                    frac: modelData.info.frac
                    fill: modelData.info.level === "" ? Theme.text : root.tint(modelData.info.level)
                }
            }
        }
    }

    Column {
        id: col
        visible: root.vertical
        anchors.centerIn: parent
        spacing: 6
        Repeater {
            model: root.vertical ? root.stats : []
            delegate: Column {
                required property var modelData
                spacing: 2
                Icon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: modelData.info.icon; size: 15
                    color: root.tint(modelData.info.level)
                }
                Text {
                    visible: modelData.style === "text"
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: modelData.info.value
                    color: modelData.info.level === "warn" ? Theme.warn : Theme.text
                    font { family: Theme.font; pixelSize: 9; bold: true }
                }
                Meter {
                    visible: modelData.style === "bar"
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 16; height: 3
                    frac: modelData.info.frac
                    fill: modelData.info.level === "" ? Theme.text : root.tint(modelData.info.level)
                }
            }
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        onClicked: mouse => root.runAction(mouse.button === Qt.MiddleButton ? (root.opts.middleAction || "none")
                                         : mouse.button === Qt.RightButton ? (root.opts.rightAction || "monitor")
                                         : (root.opts.leftAction || "panel"))
    }
}
