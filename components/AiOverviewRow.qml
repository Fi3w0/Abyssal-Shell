import QtQuick
import QtQuick.Layouts
import "../services"
import "AiFormat.js" as Fmt

// One compact line per provider on the Overview tab. Metered providers show
// their 5h and weekly meters; everything else shows money and tokens.
Rectangle {
    id: root

    required property var provider
    signal clicked()

    readonly property var p: provider
    readonly property string currency: (AiUsage.prefs && AiUsage.prefs.currency) || "$"
    readonly property var wins: p.showBars ? Fmt.list(p.windows).slice(0, 2) : []
    readonly property bool hasBalance: !!(p.credits && p.credits.remaining !== undefined && p.credits.remaining !== null)

    readonly property string summary: {
        if (p.error) return p.error
        if (!p.available) return qsTr("Not set up")
        const parts = []
        if (hasBalance) parts.push(qsTr("%1 left").arg((p.credits.unit || currency) + p.credits.remaining))
        if (p.showCost !== false && Fmt.isNum(p.spentUsd) && p.spentUsd > 0) parts.push(qsTr("%1 spent").arg(Fmt.money(p.spentUsd, currency)))
        if (p.showTokens !== false && p.tokens && p.tokens.total > 0) parts.push(Fmt.tokens(p.tokens.total) + " tok")
        if (p.showCost !== false && p.billing !== "api" && Fmt.isNum(p.estCostUsd) && p.estCostUsd > 0) parts.push("≈" + Fmt.money(p.estCostUsd, currency))
        return parts.join(" · ") || p.limitsNote || p.detail || ""
    }

    implicitHeight: 46
    opacity: p.available || p.error ? 1 : 0.55
    radius: Theme.archiveRadius
    color: area.containsMouse ? Theme.hover : Theme.archiveGlass
    border.width: 1
    border.color: Theme.hairline
    Accessible.role: Accessible.Button
    Accessible.name: p.name

    RowLayout {
        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
        spacing: 10

        Icon {
            Layout.alignment: Qt.AlignVCenter
            name: root.p.icon || "gauge"
            size: 18
            color: root.p.error ? Theme.danger : Theme.text
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 2
            RowLayout {
                spacing: 6
                Text {
                    text: root.p.name
                    color: Theme.text
                    font { family: Theme.monoFont; pixelSize: 12; bold: true }
                }
                Text {
                    text: Fmt.billingTag(root.p.billing) + (root.p.via ? " · " + qsTr("via %1").arg(root.p.via) : "")
                    color: Theme.overlay
                    font { family: Theme.monoFont; pixelSize: 9; bold: true; letterSpacing: 0.6 }
                }
            }
            Text {
                visible: root.wins.length === 0 || !!root.p.error
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: root.summary
                color: root.p.error ? Theme.danger : Theme.subtext
                font { family: Theme.monoFont; pixelSize: 10 }
            }
        }

        // 5h and weekly meters with their percentages.
        Column {
            objectName: "rowMeters"
            visible: root.wins.length > 0 && !root.p.error
            Layout.alignment: Qt.AlignVCenter
            spacing: 4
            Repeater {
                model: root.wins
                delegate: Row {
                    required property var modelData
                    required property int index
                    readonly property real v: Math.max(0, Math.min(100, Number(modelData.used || 0)))
                    spacing: 6
                    Text {
                        width: 18
                        anchors.verticalCenter: parent.verticalCenter
                        text: index === 0 ? "5h" : "wk"
                        color: Theme.overlay
                        font { family: Theme.monoFont; pixelSize: 9; bold: true }
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 96; height: 5; radius: Theme.square ? 1 : 2
                        color: Theme.alpha(Theme.text, 0.10)
                        Rectangle {
                            width: v > 0 ? Math.max(3, parent.width * v / 100) : 0
                            height: parent.height; radius: parent.radius
                            color: AiUsage.levelColor(v, index === 0 ? Theme.accent : Theme.cyan)
                        }
                    }
                    Text {
                        width: 32
                        anchors.verticalCenter: parent.verticalCenter
                        horizontalAlignment: Text.AlignRight
                        text: Math.round(v) + "%"
                        color: AiUsage.level(v) > 0 ? AiUsage.levelColor(v) : Theme.text
                        font { family: Theme.monoFont; pixelSize: 10; bold: true }
                    }
                }
            }
        }

        Icon {
            Layout.alignment: Qt.AlignVCenter
            name: "chevron-right"
            size: 12
            color: Theme.overlay
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
