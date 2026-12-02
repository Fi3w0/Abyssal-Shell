import QtQuick
import QtQuick.Layouts
import "../services"
import "AiFormat.js" as Fmt

// Selected provider on the AI usage panel. Subscriptions lead with their
// 5h/weekly limits; API providers lead with balance and spend; every
// provider then shows tokens, API-equivalent cost and a 7-day activity strip.
ColumnLayout {
    id: root

    required property var provider
    property real now: Date.now() / 1000
    signal editRequested(var provider)

    readonly property var p: provider
    readonly property var prefs: AiUsage.prefs || ({})
    readonly property string currency: prefs.currency || "$"
    readonly property string windowLabel: Fmt.windowLabel(prefs.costWindow)
    readonly property var st: p.status || ({ indicator: "unknown", description: "" })
    readonly property var wins: Fmt.list(p.windows)
    readonly property bool barsOn: p.showBars && wins.length > 0 && prefs.showLimits !== false
    readonly property bool hasBalance: !!(p.credits && p.credits.remaining !== undefined && p.credits.remaining !== null)
    readonly property bool costOn: prefs.showCost !== false && p.showCost !== false
    readonly property bool tokensOn: prefs.showTokens !== false && p.showTokens !== false && !!(p.tokens && p.tokens.total > 0)
    readonly property bool spentOn: costOn && Fmt.isNum(p.spentUsd)
    readonly property bool equivOn: costOn && p.billing !== "api" && Fmt.isNum(p.estCostUsd) && p.estCostUsd > 0
    readonly property var daily: Fmt.list(p.daily)
    readonly property real dailyMax: Math.max(0, ...daily.map(Number))

    function statusColor(ind) {
        return ind === "none" ? Theme.success : ind === "minor" ? Theme.warn : ind === "unknown" ? Theme.overlay : Theme.danger
    }

    spacing: 12

    component Stat: ColumnLayout {
        property string label: ""
        property string value: ""
        property string sub: ""
        property color tint: Theme.text
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        spacing: 2
        Text { text: label; color: Theme.overlay; font { family: Theme.monoFont; pixelSize: 9; bold: true; letterSpacing: 0.8 } }
        Text { text: value; color: tint; font { family: Theme.monoFont; pixelSize: 16; bold: true } }
        Text { visible: sub !== ""; text: sub; color: Theme.overlay; font { family: Theme.monoFont; pixelSize: 9 } }
    }

    // ── Header ──────────────────────────────────────────────────────────
    RowLayout {
        Layout.fillWidth: true
        spacing: 10

        Rectangle {
            Layout.preferredWidth: 34
            Layout.preferredHeight: 34
            radius: Theme.archiveRadius
            color: Theme.alpha(Theme.accent, 0.12)
            border.width: 1
            border.color: Theme.alpha(Theme.accent, 0.3)
            Icon { anchors.centerIn: parent; name: root.p.icon || "gauge"; size: 20; color: Theme.accent }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: root.p.name
                color: Theme.text
                font { family: Theme.monoFont; pixelSize: 14; bold: true }
            }
            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: [Fmt.billingTag(root.p.billing), root.p.via ? qsTr("via %1").arg(root.p.via) : "", root.p.model].filter(s => s).join(" · ")
                color: Theme.overlay
                font { family: Theme.monoFont; pixelSize: 10 }
            }
        }

        Row {
            visible: root.st.indicator !== "unknown" || !!root.p.statusLink
            spacing: 5
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 7; height: 7; radius: 4
                color: root.statusColor(root.st.indicator)
            }
            Text {
                text: root.st.indicator === "none" ? qsTr("OK") : (root.st.description || qsTr("Status"))
                color: root.st.indicator === "none" ? Theme.subtext : root.statusColor(root.st.indicator)
                font { family: Theme.monoFont; pixelSize: 10; underline: statusArea.containsMouse }
                MouseArea {
                    id: statusArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: root.p.statusLink ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: if (root.p.statusLink) Qt.openUrlExternally(root.p.statusLink)
                }
            }
        }

        ArchiveActionButton {
            visible: !!root.p.custom
            icon: "pencil"
            iconSize: 11
            implicitWidth: 24
            implicitHeight: 24
            Accessible.name: qsTr("Edit provider")
            onClicked: root.editRequested(root.p)
        }
    }

    Text {
        visible: !!root.p.error
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: root.p.error || ""
        color: Theme.danger
        font { family: Theme.monoFont; pixelSize: 10 }
    }

    Text {
        visible: !root.p.available && !root.p.error
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: qsTr("Not set up. %1").arg(root.p.hint || "")
        color: Theme.overlay
        font { family: Theme.monoFont; pixelSize: 10 }
    }

    // ── Limits (subscriptions only) ─────────────────────────────────────
    Repeater {
        model: root.barsOn ? root.wins : []
        delegate: AiLimitBar {
            required property var modelData
            required property int index
            Layout.fillWidth: true
            win: modelData
            now: root.now
            showPace: root.prefs.showPace !== false
            calm: index === 0 ? Theme.accent : Theme.cyan
        }
    }

    Text {
        visible: root.wins.length === 0 && root.p.available && !!root.p.limitsNote
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: root.p.limitsNote || ""
        color: Theme.overlay
        font { family: Theme.monoFont; pixelSize: 10 }
    }

    Text {
        visible: root.barsOn && root.p.stale
        Layout.fillWidth: true
        text: qsTr("Last known limits, %1 old").arg(Fmt.span(root.now - (root.p.updated || root.now)))
        color: Theme.warn
        font { family: Theme.monoFont; pixelSize: 10 }
    }

    // ── Money and tokens ────────────────────────────────────────────────
    Rectangle {
        visible: root.hasBalance || root.spentOn || root.equivOn || root.tokensOn
        Layout.fillWidth: true
        implicitHeight: stats.implicitHeight + 20
        radius: Theme.archiveRadius
        color: Theme.archiveGlass
        border.width: 1
        border.color: Theme.hairline

        RowLayout {
            id: stats
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 12; rightMargin: 12 }
            spacing: 12

            Stat {
                visible: root.hasBalance
                label: qsTr("BALANCE")
                value: root.hasBalance ? (root.p.credits.unit || root.currency) + root.p.credits.remaining : ""
                tint: Theme.success
            }
            Stat {
                visible: root.spentOn
                label: qsTr("SPENT · %1").arg(root.windowLabel)
                value: Fmt.money(root.p.spentUsd, root.currency)
                tint: Theme.accent
            }
            Stat {
                visible: root.equivOn
                label: qsTr("API EQUIV · %1").arg(root.windowLabel)
                value: "≈" + Fmt.money(root.p.estCostUsd, root.currency)
                sub: root.p.billing === "subscription" || root.p.billing === "plan" ? qsTr("covered by plan") : ""
                tint: Theme.accent
            }
            Stat {
                visible: root.tokensOn
                label: qsTr("TOKENS · %1").arg(root.windowLabel)
                value: root.tokensOn ? Fmt.tokens(root.p.tokens.total) : ""
                sub: root.tokensOn ? qsTr("in %1 · out %2 · cache %3").arg(Fmt.tokens(root.p.tokens.input)).arg(Fmt.tokens(root.p.tokens.output)).arg(Fmt.tokens(root.p.tokens.cache)) : ""
            }
        }
    }

    // ── 7-day activity ──────────────────────────────────────────────────
    RowLayout {
        visible: root.prefs.showSparkline !== false && root.dailyMax > 0
        Layout.fillWidth: true
        spacing: 10
        Text {
            text: qsTr("LAST 7 DAYS")
            color: Theme.overlay
            font { family: Theme.monoFont; pixelSize: 9; bold: true; letterSpacing: 0.8 }
        }
        Row {
            Layout.fillWidth: true
            spacing: 3
            Repeater {
                model: root.daily
                delegate: Item {
                    required property var modelData
                    required property int index
                    width: 14
                    height: 22
                    Rectangle {
                        anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
                        height: Math.max(2, Math.round(Number(modelData) / Math.max(0.0001, root.dailyMax) * 22))
                        radius: 1
                        color: index === 6 ? Theme.accent : Theme.alpha(Theme.accent, 0.4)
                    }
                }
            }
        }
    }

    // ── Footer ──────────────────────────────────────────────────────────
    Text {
        visible: root.p.available
        Layout.fillWidth: true
        elide: Text.ElideRight
        text: [root.p.detail, root.p.sourceLabel, root.p.updated ? qsTr("updated %1 ago").arg(Fmt.span(root.now - root.p.updated)) : ""]
            .filter(s => s).join(" · ")
        color: Theme.overlay
        font { family: Theme.monoFont; pixelSize: 10 }
    }
}
