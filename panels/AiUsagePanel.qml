import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import "../components"
import "../services"

// CodexBar-style universal AI usage dashboard in Drowned Archive style:
// Overview total cost/token KPI strip, quick 24h/7d/30d window switcher,
// provider tabs with filled brand icons and status edges, visual 5h/weekly
// gauges + pace ticks + sparklines, and a dedicated Settings button.
// Pure QtQuick, zero hardcoded colours, centered icons.
ColumnLayout {
    id: root

    property bool showBack: false
    property bool active: false
    signal back()

    spacing: 10

    property string selectedTab: "overview" // overview | <provider id>

    onActiveChanged: if (active) AiUsage.refresh()
    property real now: Date.now() / 1000
    Timer { running: root.active; interval: 30000; repeat: true; triggeredOnStart: true; onTriggered: root.now = Date.now() / 1000 }

    readonly property var prefs: AiUsage.prefs || ({})
    readonly property string currency: prefs.currency || "$"
    readonly property string costWindow: prefs.costWindow || "7d"
    readonly property bool showCost: prefs.showCost !== false
    readonly property bool showTokens: prefs.showTokens !== false

    readonly property var visibleProviders: {
        if (selectedTab === "overview") return AiUsage.providers
        const found = AiUsage.providers.filter(p => p.id === selectedTab)
        return found.length ? found : AiUsage.providers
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

    function statusDotColor(p) {
        const ind = p && p.status ? p.status.indicator : "unknown"
        if (p && p.error) return Theme.danger
        if (p && p.local) return Theme.cyan
        return ind === "none" ? Theme.success : ind === "minor" ? Theme.warn : ind === "unknown" ? Theme.overlay : Theme.danger
    }

    // ── Header Bar ──────────────────────────────────────────────────────
    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        ArchiveActionButton {
            visible: root.showBack
            icon: "chevron-left"
            iconSize: 14
            implicitWidth: 28
            implicitHeight: 26
            onClicked: root.back()
        }

        Item {
            Layout.preferredWidth: 20
            Layout.preferredHeight: 20
            Layout.alignment: Qt.AlignVCenter
            Icon { anchors.centerIn: parent; name: "gauge"; size: 17; color: Theme.accent }
        }

        Text {
            text: qsTr("AI USAGE")
            color: Theme.text
            font { family: Theme.monoFont; pixelSize: 13; bold: true; letterSpacing: 1.4 }
        }

        Rectangle {
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: Math.max(58, activeBadge.implicitWidth + 12)
            implicitHeight: 20
            radius: 5
            color: AiUsage.trouble ? Theme.alpha(Theme.danger, 0.16) : Theme.alpha(Theme.success, 0.14)
            border.width: 1
            border.color: AiUsage.trouble ? Theme.alpha(Theme.danger, 0.4) : Theme.alpha(Theme.success, 0.36)
            Text {
                id: activeBadge
                anchors.centerIn: parent
                text: qsTr("%1 ACTIVE").arg(AiUsage.activeCount)
                color: AiUsage.trouble ? Theme.danger : Theme.success
                font { family: Theme.monoFont; pixelSize: 10; bold: true }
            }
        }

        Item { Layout.fillWidth: true }

        // Quick window switcher (24h / 7d / 30d).
        Row {
            visible: root.showCost || root.showTokens
            spacing: 3
            Repeater {
                model: [{ id: "today", label: "24h" }, { id: "7d", label: "7d" }, { id: "30d", label: "30d" }]
                delegate: ArchiveActionButton {
                    required property var modelData
                    objectName: "windowBtn-" + modelData.id
                    text: modelData.label
                    checked: root.costWindow === modelData.id
                    implicitHeight: 24
                    horizontalPadding: 7
                    onClicked: AiUsage.savePrefs({ costWindow: modelData.id })
                }
            }
        }

        ArchiveActionButton {
            objectName: "refreshAiUsage"
            icon: "refresh"
            iconSize: 14
            spinning: AiUsage.refreshing
            implicitWidth: 28
            implicitHeight: 26
            Accessible.name: qsTr("Refresh AI usage")
            onClicked: AiUsage.refresh()
        }

        ArchiveActionButton {
            objectName: "openAiSettings"
            icon: "sliders"
            iconSize: 14
            implicitWidth: 28
            implicitHeight: 26
            Accessible.name: qsTr("AI usage settings")
            onClicked: {
                AiUsage.pendingEdit = null
                Shell.openPage("usage-settings")
            }
        }
    }

    Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }

    // ── Combined Telemetry Summary Strip (Overview) ─────────────────────
    ArchiveFrame {
        visible: root.selectedTab === "overview" && AiUsage.providers.length > 0 && ((root.showCost && AiUsage.totalEstCost > 0) || (root.showTokens && AiUsage.totalTokens > 0))
        Layout.fillWidth: true
        implicitHeight: 48
        cornerLength: 8

        RowLayout {
            anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
            spacing: 12

            Column {
                visible: root.showCost
                spacing: 1
                Text {
                    text: qsTr("TOTAL EST. API (%1)").arg(root.costWindow.toUpperCase())
                    color: Theme.overlay
                    font { family: Theme.monoFont; pixelSize: 9; bold: true; letterSpacing: 0.9 }
                }
                Text {
                    text: root.fmtCost(AiUsage.totalEstCost)
                    color: Theme.accent
                    font { family: Theme.monoFont; pixelSize: 14; bold: true }
                }
            }

            Rectangle { visible: root.showCost && root.showTokens; width: 1; Layout.fillHeight: true; Layout.topMargin: 8; Layout.bottomMargin: 8; color: Theme.hairline }

            Column {
                visible: root.showTokens
                spacing: 1
                Text {
                    text: qsTr("TOTAL TOKENS")
                    color: Theme.overlay
                    font { family: Theme.monoFont; pixelSize: 9; bold: true; letterSpacing: 0.9 }
                }
                Text {
                    text: root.fmtTokens(AiUsage.totalTokens)
                    color: Theme.text
                    font { family: Theme.monoFont; pixelSize: 14; bold: true }
                }
            }

            Item { Layout.fillWidth: true }

            Column {
                visible: AiUsage.peak >= 0
                spacing: 1
                Text {
                    anchors.right: parent.right
                    text: qsTr("PEAK LIMIT")
                    color: Theme.overlay
                    font { family: Theme.monoFont; pixelSize: 9; bold: true; letterSpacing: 0.9 }
                }
                Text {
                    anchors.right: parent.right
                    text: Math.round(AiUsage.peak) + "%"
                    color: AiUsage.peak >= 90 ? Theme.rose : AiUsage.peak >= 70 ? Theme.warn : Theme.cyan
                    font { family: Theme.monoFont; pixelSize: 14; bold: true }
                }
            }
        }
    }

    // ── Provider Switcher Tabs (with filled brand icons) ────────────────
    Flow {
        visible: AiUsage.providers.length > 0
        Layout.fillWidth: true
        spacing: 6

        ArchiveActionButton {
            objectName: "tabOverview"
            text: qsTr("Overview")
            checked: root.selectedTab === "overview"
            implicitHeight: 26
            horizontalPadding: 9
            onClicked: root.selectedTab = "overview"
        }

        Repeater {
            model: AiUsage.providers
            delegate: ArchiveActionButton {
                required property var modelData
                objectName: "tabProvider-" + modelData.id
                icon: modelData.icon || "gauge"
                iconSize: 14
                text: modelData.name
                checked: root.selectedTab === modelData.id
                edgeColor: root.statusDotColor(modelData)
                implicitHeight: 26
                horizontalPadding: 9
                onClicked: root.selectedTab = modelData.id
            }
        }
    }

    // ── Empty State ─────────────────────────────────────────────────────
    ArchiveFrame {
        visible: AiUsage.providers.length === 0
        Layout.fillWidth: true
        implicitHeight: 112
        cornerLength: 10

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 8
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: qsTr("No AI providers enabled")
                color: Theme.subtext
                font { family: Theme.monoFont; pixelSize: 12 }
            }
            ArchiveActionButton {
                Layout.alignment: Qt.AlignHCenter
                text: qsTr("Open AI usage settings")
                icon: "sliders"
                iconSize: 13
                highlighted: true
                implicitHeight: 28
                horizontalPadding: 12
                onClicked: Shell.openPage("usage-settings")
            }
        }
    }

    // ── Provider Cards List ─────────────────────────────────────────────
    Flickable {
        visible: root.visibleProviders.length > 0
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(cardsCol.implicitHeight, 480)
        contentHeight: cardsCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Controls.ScrollBar.vertical: Controls.ScrollBar { policy: Controls.ScrollBar.AsNeeded }

        ColumnLayout {
            id: cardsCol
            width: parent.width
            spacing: 8

            Repeater {
                model: root.visibleProviders
                delegate: AiProviderCard {
                    required property var modelData
                    required property int index
                    Layout.fillWidth: true
                    provider: modelData
                    now: root.now
                    featured: root.selectedTab !== "overview" || index === 0
                    onEditRequested: p => {
                        AiUsage.pendingEdit = p
                        Shell.openPage("usage-settings")
                    }
                    onDeleteRequested: id => {
                        if (root.selectedTab === id) root.selectedTab = "overview"
                        AiUsage.deleteProvider(id)
                    }
                }
            }
        }
    }
}
