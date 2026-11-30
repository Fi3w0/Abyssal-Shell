import QtQuick
import QtQuick.Layouts
import "../services"

// CodexBar-grade Drowned Archive provider card: crisp filled brand mark,
// KPI telemetry tiles (estimated API cost, token breakdown, peak/credits),
// 5h & weekly limit bars with elapsed-time pace marker, and 7-day sparkline.
// Every colour comes from Theme tokens; integer pixelSizes; centered icons.
Item {
    id: root

    required property var provider
    property real now: Date.now() / 1000
    property bool featured: false

    signal editRequested(var provider)
    signal deleteRequested(string id)

    readonly property var prefs: AiUsage.prefs || ({})
    readonly property string currency: prefs.currency || "$"
    readonly property string costWindow: prefs.costWindow || "7d"
    readonly property bool showCost: prefs.showCost !== false
    readonly property bool showTokens: prefs.showTokens !== false
    readonly property bool showLimits: prefs.showLimits !== false
    readonly property bool showPace: prefs.showPace !== false
    readonly property bool showSparkline: prefs.showSparkline !== false

    readonly property var st: provider.status || ({ indicator: "unknown", description: "Checking…" })
    readonly property var windows: Array.isArray(provider.windows) ? provider.windows : []
    readonly property var credits: provider.credits || null
    readonly property var tokens: provider.tokens || null
    readonly property var daily: Array.isArray(provider.daily) ? provider.daily : []
    readonly property real dailyMax: {
        let m = 0
        for (const v of daily) if (Number(v) > m) m = Number(v)
        return m
    }
    readonly property bool hasCost: typeof provider.estCostUsd === "number" && Number.isFinite(provider.estCostUsd)
    readonly property bool hasTokens: !!(tokens && typeof tokens.total === "number" && tokens.total > 0)
    readonly property real peak: typeof provider.primaryUsed === "number" && Number.isFinite(provider.primaryUsed) ? provider.primaryUsed : -1
    readonly property bool degraded: st.indicator === "minor" || st.indicator === "major" || st.indicator === "critical"

    readonly property bool hasKpis: (showCost && hasCost) || (showTokens && hasTokens)
        || (credits && credits.remaining !== undefined && credits.remaining !== null)

    readonly property color edgeAccent: {
        if (provider.error) return Theme.danger
        if (st.indicator === "major" || st.indicator === "critical") return Theme.danger
        if (peak >= 90) return Theme.rose
        if (peak >= 70 || st.indicator === "minor") return Theme.warn
        if (provider.local) return Theme.cyan
        if (credits && credits.remaining !== undefined && credits.remaining !== null) return Theme.success
        return Theme.accent
    }

    function fmtTokens(n) {
        n = Number(n || 0)
        if (n >= 1e9) return (n / 1e9).toFixed(2) + "B"
        if (n >= 1e6) return (n / 1e6).toFixed(2) + "M"
        if (n >= 1e3) return (n / 1e3).toFixed(1) + "K"
        return String(Math.round(n))
    }

    function fmtCost(usd) {
        const v = Number(usd || 0)
        return currency + (v >= 100 ? v.toFixed(0) : v.toFixed(2))
    }

    function span(sec) {
        sec = Math.max(0, Math.round(sec))
        const d = Math.floor(sec / 86400)
        const h = Math.floor((sec % 86400) / 3600)
        const m = Math.floor((sec % 3600) / 60)
        return d ? qsTr("%1d %2h").arg(d).arg(h) : h ? qsTr("%1h %2m").arg(h).arg(m) : qsTr("%1m").arg(m)
    }

    function levelColor(p) {
        return p >= 90 ? Theme.rose : p >= 70 ? Theme.warn : Theme.accent
    }

    function statusColor(ind) {
        return ind === "none" ? Theme.success : ind === "minor" ? Theme.warn : ind === "unknown" ? Theme.overlay : Theme.danger
    }

    function paceLabel(win) {
        if (typeof win.pace !== "number" || !Number.isFinite(win.pace)) return ""
        const diff = win.used - win.pace
        if (diff >= 15) return qsTr("pace: fast")
        if (diff <= -15) return qsTr("pace: light")
        return qsTr("pace: on track")
    }

    implicitHeight: col.implicitHeight + 22

    ArchiveFrame {
        anchors.fill: parent
        ocean: false
        corners: root.featured
        cornerLength: 9
        cornerColor: root.edgeAccent
        color: Theme.archiveDeep
        border.color: root.degraded || root.peak >= 90 ? Theme.alpha(root.edgeAccent, 0.36) : Theme.hairline
    }

    Rectangle {
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom; topMargin: 8; bottomMargin: 8 }
        width: root.featured || root.peak >= 90 ? 3 : 2
        radius: 1
        color: root.edgeAccent
    }

    ColumnLayout {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 13; rightMargin: 11; topMargin: 10 }
        spacing: 8

        // ── Card Header ─────────────────────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 7

            Rectangle {
                Layout.preferredWidth: 26
                Layout.preferredHeight: 26
                Layout.alignment: Qt.AlignVCenter
                radius: Theme.archiveRadius - 1
                color: Theme.alpha(root.edgeAccent, 0.12)
                border.width: 1
                border.color: Theme.alpha(root.edgeAccent, 0.28)
                Icon {
                    anchors.centerIn: parent
                    name: root.provider.icon || "gauge"
                    size: 16
                    color: root.edgeAccent
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Text {
                        text: root.provider.name || root.provider.id
                        color: Theme.text
                        font { family: Theme.monoFont; pixelSize: 12; bold: true }
                    }
                    Text {
                        visible: !!(root.provider.model && root.provider.model !== "")
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: root.provider.model || ""
                        color: Theme.overlay
                        font { family: Theme.monoFont; pixelSize: 10 }
                    }
                }
            }

            // Clickable status indicator.
            Row {
                spacing: 5
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 6; height: 6; radius: 3
                    color: root.statusColor(root.st.indicator)
                }
                Text {
                    text: root.st.description || qsTr("Checking…")
                    color: root.st.indicator === "none" ? Theme.subtext : root.statusColor(root.st.indicator)
                    font { family: Theme.monoFont; pixelSize: 10 }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: root.provider.statusLink ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: if (root.provider.statusLink) Qt.openUrlExternally(root.provider.statusLink)
                    }
                }
            }

            ArchiveActionButton {
                visible: !!root.provider.custom
                icon: "pencil"
                iconSize: 11
                implicitWidth: 22
                implicitHeight: 22
                Accessible.name: qsTr("Edit provider")
                onClicked: root.editRequested(root.provider)
            }
        }

        // ── KPI Telemetry Strip (Estimated API Price + Tokens + Credits) ─
        RowLayout {
            visible: root.hasKpis
            Layout.fillWidth: true
            spacing: 6

            // Estimated API Usage Price
            Rectangle {
                visible: root.showCost && root.hasCost
                Layout.fillWidth: true
                implicitHeight: 44
                radius: Theme.archiveRadius - 1
                color: Theme.alpha(Theme.text, 0.03)
                border.width: 1
                border.color: Theme.hairline
                Column {
                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 8; rightMargin: 8 }
                    spacing: 2
                    Text {
                        text: qsTr("EST. API (%1)").arg(root.costWindow.toUpperCase())
                        color: Theme.overlay
                        font { family: Theme.monoFont; pixelSize: 9; bold: true; letterSpacing: 0.8 }
                    }
                    Text {
                        text: root.hasCost ? root.fmtCost(root.provider.estCostUsd) : ""
                        color: Theme.accent
                        font { family: Theme.monoFont; pixelSize: 13; bold: true }
                    }
                }
            }

            // Token Counter + in/out/cache breakdown
            Rectangle {
                visible: root.showTokens && root.hasTokens
                Layout.fillWidth: true
                implicitHeight: 44
                radius: Theme.archiveRadius - 1
                color: Theme.alpha(Theme.text, 0.03)
                border.width: 1
                border.color: Theme.hairline
                Column {
                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 8; rightMargin: 8 }
                    spacing: 2
                    Text {
                        text: qsTr("TOKENS (%1)").arg(root.costWindow.toUpperCase())
                        color: Theme.overlay
                        font { family: Theme.monoFont; pixelSize: 9; bold: true; letterSpacing: 0.8 }
                    }
                    Row {
                        spacing: 5
                        Text {
                            text: root.hasTokens ? root.fmtTokens(root.tokens.total) : ""
                            color: Theme.text
                            font { family: Theme.monoFont; pixelSize: 13; bold: true }
                        }
                        Text {
                            anchors.baseline: parent.children[0].baseline
                            text: root.hasTokens ? qsTr("%1 in · %2 out").arg(root.fmtTokens(root.tokens.input)).arg(root.fmtTokens(root.tokens.output)) : ""
                            color: Theme.overlay
                            font { family: Theme.monoFont; pixelSize: 9 }
                        }
                    }
                }
            }

            // Credit balance (OpenRouter / DeepSeek / custom)
            Rectangle {
                visible: !!(root.credits && root.credits.remaining !== undefined && root.credits.remaining !== null)
                Layout.fillWidth: true
                implicitHeight: 44
                radius: Theme.archiveRadius - 1
                color: Theme.alpha(Theme.success, 0.06)
                border.width: 1
                border.color: Theme.alpha(Theme.success, 0.28)
                Column {
                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 8; rightMargin: 8 }
                    spacing: 2
                    Text {
                        text: qsTr("BALANCE")
                        color: Theme.overlay
                        font { family: Theme.monoFont; pixelSize: 9; bold: true; letterSpacing: 0.8 }
                    }
                    Text {
                        text: root.credits ? (root.credits.unit || root.currency) + root.credits.remaining + qsTr(" left") : ""
                        color: Theme.success
                        font { family: Theme.monoFont; pixelSize: 13; bold: true }
                    }
                }
            }
        }

        // ── Error or Setup Hint ─────────────────────────────────────────
        Text {
            visible: !!(root.provider.error && root.provider.error !== "")
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            maximumLineCount: 2
            elide: Text.ElideRight
            text: root.provider.error || ""
            color: Theme.danger
            font { family: Theme.monoFont; pixelSize: 10 }
        }

        Text {
            visible: !root.provider.available && !(root.provider.error && root.provider.error !== "") && !!(root.provider.hint)
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: root.provider.hint || ""
            color: Theme.overlay
            font { family: Theme.monoFont; pixelSize: 10 }
        }

        // ── 5-Hour & Weekly Visual Quota Bars (with Pace Tick) ──────────
        Repeater {
            model: root.showLimits ? root.windows : []
            delegate: ColumnLayout {
                id: win
                required property var modelData
                required property int index
                Layout.fillWidth: true
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Text {
                        text: (win.modelData.name || qsTr("Limit")).toUpperCase()
                        color: win.index === 0 ? Theme.text : Theme.subtext
                        font { family: Theme.monoFont; pixelSize: 10; bold: true; letterSpacing: 0.7 }
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: win.modelData.resets_at ? qsTr("resets in %1").arg(root.span(win.modelData.resets_at - root.now)) : qsTr("fresh window")
                        color: Theme.overlay
                        font { family: Theme.monoFont; pixelSize: 10 }
                    }
                    Text {
                        text: Math.round(win.modelData.used || 0) + "%"
                        color: root.levelColor(win.modelData.used || 0)
                        font { family: Theme.monoFont; pixelSize: 11; bold: true }
                        Layout.preferredWidth: 38
                        horizontalAlignment: Text.AlignRight
                    }
                }

                Item {
                    Layout.fillWidth: true
                    implicitHeight: 9

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: 7
                        radius: 3
                        color: Theme.alpha(Theme.text, 0.11)
                        border.width: 1
                        border.color: Theme.hairline

                        Rectangle {
                            width: (win.modelData.used || 0) > 0 ? Math.max(4, parent.width * Math.min(1, (win.modelData.used || 0) / 100)) : 0
                            height: parent.height
                            radius: 3
                            color: win.index === 1 && (win.modelData.used || 0) < 70 ? Theme.cyan : root.levelColor(win.modelData.used || 0)
                            Behavior on width { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                        }
                    }

                    Rectangle {
                        visible: root.showPace && typeof win.modelData.pace === "number" && Number.isFinite(win.modelData.pace)
                        x: Math.max(0, Math.min(parent.width - 2, parent.width * ((win.modelData.pace || 0) / 100)))
                        y: 0
                        width: 2
                        height: parent.height
                        radius: 1
                        color: Theme.cyan
                    }
                }
            }
        }

        // ── Local Rolling 5H & Weekly Usage Lines (for AGY / OpenCode) ──
        ColumnLayout {
            id: rollBox
            readonly property var roll: root.provider.rolling || null
            readonly property bool showRolling: root.showLimits && root.windows.length === 0 && !!roll && (roll.fiveHourTokens > 0 || roll.weekTokens > 0)
            readonly property real maxTok: roll ? Math.max(1, roll.weekTokens, roll.fiveHourTokens) : 1
            visible: showRolling
            Layout.fillWidth: true
            spacing: 6

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: qsTr("5 HOURS"); color: Theme.text; font { family: Theme.monoFont; pixelSize: 10; bold: true; letterSpacing: 0.7 } }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: rollBox.roll ? root.fmtTokens(rollBox.roll.fiveHourTokens) + " tok · " + root.fmtCost(rollBox.roll.fiveHourCost) : ""
                        color: Theme.accent
                        font { family: Theme.monoFont; pixelSize: 10; bold: true }
                    }
                }
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 6; radius: 3
                    color: Theme.alpha(Theme.text, 0.11); border.width: 1; border.color: Theme.hairline
                    Rectangle {
                        readonly property real r: rollBox.roll ? rollBox.roll.fiveHourTokens / rollBox.maxTok : 0
                        width: r > 0 ? Math.max(4, parent.width * Math.min(1, r)) : 0
                        height: parent.height; radius: 3; color: Theme.accent
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: qsTr("WEEKLY (7D)"); color: Theme.subtext; font { family: Theme.monoFont; pixelSize: 10; bold: true; letterSpacing: 0.7 } }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: rollBox.roll ? root.fmtTokens(rollBox.roll.weekTokens) + " tok · " + root.fmtCost(rollBox.roll.weekCost) : ""
                        color: Theme.cyan
                        font { family: Theme.monoFont; pixelSize: 10; bold: true }
                    }
                }
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 6; radius: 3
                    color: Theme.alpha(Theme.text, 0.11); border.width: 1; border.color: Theme.hairline
                    Rectangle {
                        readonly property real r: rollBox.roll && rollBox.roll.weekTokens > 0 ? 1 : 0
                        width: r > 0 ? parent.width : 0
                        height: parent.height; radius: 3; color: Theme.cyan
                    }
                }
            }
        }

        // ── 7-Day Daily Burn Sparkline + Detail Row ─────────────────────
        RowLayout {
            visible: (root.showSparkline && root.dailyMax > 0) || !!(root.provider.detail && root.provider.detail !== "")
            Layout.fillWidth: true
            spacing: 8

            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: root.provider.detail || (root.hasTokens && root.tokens.cache > 0 ? qsTr("cache %1").arg(root.fmtTokens(root.tokens.cache)) : "")
                color: Theme.subtext
                font { family: Theme.monoFont; pixelSize: 10 }
            }

            // 7-day mini sparkline bars (pure QML, theme-colored).
            Row {
                visible: root.showSparkline && root.dailyMax > 0
                Layout.alignment: Qt.AlignVCenter
                spacing: 2
                Repeater {
                    model: root.daily
                    delegate: Item {
                        required property var modelData
                        required property int index
                        width: 6
                        height: 16
                        Rectangle {
                            anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
                            height: Math.max(2, Math.round((Number(modelData) / Math.max(0.0001, root.dailyMax)) * 15))
                            radius: 1
                            color: index === 6 ? root.edgeAccent : Theme.alpha(root.edgeAccent, 0.45)
                        }
                    }
                }
            }
        }

        // ── Footer Metadata & Pace Status ───────────────────────────────
        RowLayout {
            visible: root.provider.available
            Layout.fillWidth: true
            spacing: 8
            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: [root.provider.sourceLabel || "", root.provider.updated ? qsTr("updated %1 ago").arg(root.span(root.now - root.provider.updated)) : ""]
                    .filter(s => s).join(" · ")
                color: Theme.overlay
                font { family: Theme.monoFont; pixelSize: 10 }
            }
            Text {
                readonly property string paceText: root.showPace && root.windows.length ? root.paceLabel(root.windows[0]) : ""
                visible: paceText !== ""
                text: paceText
                color: Theme.cyan
                font { family: Theme.monoFont; pixelSize: 10 }
            }
        }
    }
}
