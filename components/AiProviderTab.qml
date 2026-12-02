import QtQuick
import "../services"
import "AiFormat.js" as Fmt

// Icon switcher entry: a provider mark with a tiny readout underneath.
// Metered providers get two hairline meters (5h over weekly); API providers
// show their balance or spend; plans show tokens. An overview tab passes
// provider: null and a custom icon.
Item {
    id: root

    property var provider: null
    property string icon: provider ? (provider.icon || "gauge") : "grid"
    property string caption: ""
    property bool selected: false
    signal clicked()

    readonly property var p: provider || ({})
    readonly property var wins: p.showBars ? Fmt.list(p.windows) : []
    readonly property string currency: (AiUsage.prefs && AiUsage.prefs.currency) || "$"
    readonly property string incident: p.error ? "error" : p.status ? p.status.indicator : "none"
    readonly property string readout: caption !== "" ? caption
        : wins.length ? ""
        : p.credits && Fmt.isNum(Number(p.credits.remaining)) ? (p.credits.unit || currency) + Number(p.credits.remaining).toFixed(Number(p.credits.remaining) >= 100 ? 0 : 2)
        : Fmt.isNum(p.spentUsd) && p.spentUsd > 0 ? Fmt.money(p.spentUsd, currency)
        : p.tokens && p.tokens.total > 0 ? Fmt.tokens(p.tokens.total)
        : !p.available && !p.error ? qsTr("off")
        : "–"

    opacity: !provider || p.available || p.error ? 1 : 0.45
    implicitWidth: 48
    implicitHeight: 46
    Accessible.role: Accessible.PageTab
    Accessible.name: provider ? provider.name : qsTr("Overview")

    Rectangle {
        anchors.fill: parent
        radius: Theme.archiveRadius
        color: root.selected ? Theme.accentSoft : area.containsMouse ? Theme.hover : "transparent"
        border.width: 1
        border.color: root.selected ? Theme.archiveGlowEdge : "transparent"
        Behavior on color { ColorAnimation { duration: Theme.anim } }
    }

    Icon {
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 7 }
        name: root.icon
        size: 18
        color: root.selected ? Theme.accent : Theme.text
    }

    // Two meters: 5h on top, weekly under it.
    Column {
        objectName: "tabMeters"
        visible: root.wins.length > 0
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 8 }
        spacing: 2
        Repeater {
            model: root.wins.slice(0, 2)
            delegate: Rectangle {
                required property var modelData
                required property int index
                width: 28
                height: index === 0 ? 3 : 2
                radius: 1
                color: Theme.alpha(Theme.text, 0.16)
                Rectangle {
                    readonly property real v: Math.max(0, Math.min(100, Number(modelData.used || 0)))
                    width: v > 0 ? Math.max(2, parent.width * v / 100) : 0
                    height: parent.height
                    radius: 1
                    color: AiUsage.levelColor(v, index === 0 ? Theme.accent : Theme.cyan)
                }
            }
        }
    }

    Text {
        visible: root.wins.length === 0
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 5 }
        width: parent.width - 4
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        text: root.readout
        color: Theme.overlay
        font { family: Theme.monoFont; pixelSize: 9; bold: true }
    }

    Rectangle {
        visible: root.incident === "error" || root.incident === "minor" || root.incident === "major" || root.incident === "critical"
        anchors { right: parent.right; top: parent.top; margins: 5 }
        width: 6; height: 6; radius: 3
        color: root.incident === "minor" ? Theme.warn : Theme.danger
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
