import QtQuick
import QtQuick.Layouts
import "../services"

// One quota window (5-hour session or weekly): label, used %, reset countdown,
// a bar coloured by the user's thresholds and a tick where even pacing would be.
ColumnLayout {
    id: root

    required property var win
    property real now: Date.now() / 1000
    property bool showPace: true
    property color calm: Theme.accent

    readonly property real used: Math.max(0, Math.min(100, Number(win.used || 0)))
    readonly property bool hasPace: typeof win.pace === "number" && Number.isFinite(win.pace)
    readonly property real ahead: hasPace ? used - win.pace : 0
    readonly property color tint: AiUsage.levelColor(used, calm)

    function title(name) {
        return name === "5 hours" ? qsTr("SESSION · 5H") : name === "Week" ? qsTr("WEEKLY") : String(name || qsTr("LIMIT")).toUpperCase()
    }

    function span(sec) {
        sec = Math.max(0, Math.round(sec))
        const d = Math.floor(sec / 86400), h = Math.floor((sec % 86400) / 3600), m = Math.floor((sec % 3600) / 60)
        return d ? qsTr("%1d %2h").arg(d).arg(h) : h ? qsTr("%1h %2m").arg(h).arg(m) : qsTr("%1m").arg(m)
    }

    // "Ahead" means burning faster than an even spread over the window.
    readonly property string paceText: !hasPace ? ""
        : ahead >= 5 ? qsTr("%1% ahead of pace").arg(Math.round(ahead))
        : ahead <= -5 ? qsTr("%1% in reserve").arg(Math.round(-ahead))
        : qsTr("on pace")

    spacing: 5

    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Text {
            text: root.title(root.win.name)
            color: Theme.subtext
            font { family: Theme.monoFont; pixelSize: 10; bold: true; letterSpacing: 0.8 }
        }
        Item { Layout.fillWidth: true }
        Text {
            text: root.win.resets_at ? qsTr("resets in %1").arg(root.span(root.win.resets_at - root.now)) : qsTr("not started")
            color: Theme.overlay
            font { family: Theme.monoFont; pixelSize: 10 }
        }
        Text {
            objectName: "limitPercent"
            text: Math.round(root.used) + "%"
            color: AiUsage.level(root.used) > 0 ? root.tint : Theme.text
            font { family: Theme.monoFont; pixelSize: 13; bold: true }
        }
    }

    Item {
        Layout.fillWidth: true
        implicitHeight: 10

        Rectangle {
            id: track
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
            height: 8
            radius: Theme.square ? 1 : 4
            color: Theme.alpha(Theme.text, 0.08)
            border.width: 1
            border.color: Theme.hairline

            Rectangle {
                objectName: "limitFill"
                width: root.used > 0 ? Math.max(height, parent.width * root.used / 100) : 0
                height: parent.height
                radius: parent.radius
                color: root.tint
                Behavior on width { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
            }
        }

        // Even-pace tick: where usage would sit if spread evenly across the window.
        Rectangle {
            visible: root.showPace && root.hasPace
            x: Math.max(0, Math.min(track.width - width, track.width * root.win.pace / 100 - 1))
            anchors.verticalCenter: parent.verticalCenter
            width: 2
            height: 12
            radius: 1
            color: Theme.text
            opacity: 0.7
        }
    }

    Text {
        visible: root.showPace && root.paceText !== ""
        text: root.paceText
        color: root.ahead >= 5 ? Theme.warn : Theme.overlay
        font { family: Theme.monoFont; pixelSize: 10 }
    }
}
