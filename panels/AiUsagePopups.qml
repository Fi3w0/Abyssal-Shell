import QtQuick
import QtQuick.Layouts
import Quickshell
import "../components"
import "../services"

// Lazy-loaded Drowned Archive hover summary card for widgets/AiUsage.qml.
Item {
    id: root

    required property Item anchorItem
    required property var ctx
    property bool hoverOpen: false

    readonly property string edge: ctx && ctx.edge ? ctx.edge : "top"
    readonly property int anchorEdge: edge === "bottom" ? Edges.Top
        : edge === "left" ? Edges.Right
        : edge === "right" ? Edges.Left : Edges.Bottom

    function summaryLine(p) {
        if (!p) return ""
        if (p.error) return p.error
        const parts = []
        const cur = (AiUsage.prefs && AiUsage.prefs.currency) || "$"
        const wins = p.showBars && p.windows && p.windows.length ? p.windows : []
        for (let i = 0; i < Math.min(2, wins.length); i++)
            parts.push((wins[i].name || "Quota") + " " + Math.round(wins[i].used || 0) + "%")
        if (typeof p.spentUsd === "number" && Number.isFinite(p.spentUsd) && p.spentUsd > 0)
            parts.push(cur + p.spentUsd.toFixed(2) + " spent")
        else if (p.billing !== "api" && typeof p.estCostUsd === "number" && Number.isFinite(p.estCostUsd) && p.estCostUsd > 0)
            parts.push("≈" + cur + p.estCostUsd.toFixed(2))
        if (p.tokens && p.tokens.total > 0) {
            const t = p.tokens.total
            parts.push(t >= 1e6 ? (t / 1e6).toFixed(1) + "M tok" : t >= 1e3 ? (t / 1e3).toFixed(0) + "K tok" : t + " tok")
        }
        if (p.credits && p.credits.remaining !== undefined && p.credits.remaining !== null)
            parts.push((p.credits.unit || cur) + p.credits.remaining + " left")
        if (!parts.length && p.detail) parts.push(p.detail)
        if (!parts.length && p.status && p.status.description) parts.push(p.status.description)
        return parts.join(" · ")
    }

    PopupWindow {
        visible: root.hoverOpen
        anchor.item: root.anchorItem
        anchor.edges: root.anchorEdge
        anchor.gravity: root.anchorEdge
        anchor.margins { top: 8; bottom: 8; left: 8; right: 8 }
        color: "transparent"
        implicitWidth: Math.max(240, hoverCol.implicitWidth + 28)
        implicitHeight: hoverCol.implicitHeight + 24

        // Accept every button to avoid Qt 6.8+ context-menu teardown crash.
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

        ArchiveFrame {
            anchors.fill: parent
            ocean: true
            shaft: true
            corners: true
            cornerLength: 9

            ColumnLayout {
                id: hoverCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
                spacing: 7

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Text {
                        text: qsTr("AI USAGE")
                        color: Theme.accent
                        font { family: Theme.monoFont; pixelSize: 10; bold: true; letterSpacing: 1.2 }
                    }
                    Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }
                }

                Repeater {
                    model: AiUsage.shown
                    delegate: ColumnLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: 2

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Rectangle {
                                width: 6; height: 6; radius: 3
                                color: modelData.error ? Theme.danger
                                    : modelData.local ? Theme.cyan
                                    : modelData.status && modelData.status.indicator === "none" ? Theme.success
                                    : modelData.status && modelData.status.indicator === "minor" ? Theme.warn
                                    : Theme.overlay
                            }
                            Text {
                                text: modelData.name || modelData.id
                                color: Theme.text
                                font { family: Theme.monoFont; pixelSize: 11; bold: true }
                            }
                        }
                        Text {
                            Layout.leftMargin: 12
                            text: root.summaryLine(modelData)
                            color: Theme.subtext
                            font { family: Theme.monoFont; pixelSize: 10 }
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }

                Text {
                    text: qsTr("Click for tabs & custom providers · M-click refresh")
                    color: Theme.overlay
                    font { family: Theme.monoFont; pixelSize: 10 }
                }
            }
        }
    }
}
