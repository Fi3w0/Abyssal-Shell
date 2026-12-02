import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import "../components"
import "../services"
import "../components/AiFormat.js" as Fmt

// AI usage panel: an icon switcher (Overview + one mark per provider, each
// with a tiny readout), then either the overview list or one provider's
// detail. Limit bars appear only for subscriptions with real quota windows.
ColumnLayout {
    id: root

    property bool showBack: false
    property bool active: false
    signal back()

    property string selectedTab: "overview" // overview | <provider id>

    onActiveChanged: if (active) AiUsage.refresh()
    property real now: Date.now() / 1000
    Timer { running: root.active; interval: 30000; repeat: true; triggeredOnStart: true; onTriggered: root.now = Date.now() / 1000 }

    readonly property var prefs: AiUsage.prefs || ({})
    readonly property string currency: prefs.currency || "$"
    readonly property var selected: selectedTab === "overview" ? null : (AiUsage.shown.find(p => p.id === selectedTab) || null)
    // Kept for callers and tests: what the current tab shows.
    readonly property var visibleProviders: selected ? [selected] : AiUsage.shown

    // A provider that disappears (disabled, hidden) drops back to Overview.
    onSelectedChanged: if (selectedTab !== "overview" && !selected && AiUsage.providers.length) selectedTab = "overview"

    spacing: 10

    component Total: ColumnLayout {
        property string label: ""
        property string value: ""
        property color tint: Theme.text
        spacing: 1
        Text { text: label; color: Theme.overlay; font { family: Theme.monoFont; pixelSize: 9; bold: true; letterSpacing: 0.8 } }
        Text { text: value; color: tint; font { family: Theme.monoFont; pixelSize: 15; bold: true } }
    }

    // ── Header ──────────────────────────────────────────────────────────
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

        Icon { name: "gauge"; size: 17; color: Theme.accent }

        Text {
            Layout.fillWidth: true
            text: qsTr("AI USAGE")
            color: Theme.text
            font { family: Theme.monoFont; pixelSize: 13; bold: true; letterSpacing: 1.4 }
        }

        Row {
            visible: root.prefs.showCost !== false || root.prefs.showTokens !== false
            spacing: 3
            Repeater {
                model: [{ id: "today", label: "24h" }, { id: "7d", label: "7d" }, { id: "30d", label: "30d" }]
                delegate: ArchiveActionButton {
                    required property var modelData
                    objectName: "windowBtn-" + modelData.id
                    text: modelData.label
                    checked: (root.prefs.costWindow || "7d") === modelData.id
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

    // ── Icon switcher ───────────────────────────────────────────────────
    ArchiveFrame {
        visible: AiUsage.shown.length > 0
        Layout.fillWidth: true
        implicitHeight: 58
        cornerLength: 8

        Flickable {
            anchors { fill: parent; margins: 6 }
            contentWidth: tabs.implicitWidth
            flickableDirection: Flickable.HorizontalFlick
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            Row {
                id: tabs
                spacing: 4

                AiProviderTab {
                    objectName: "tabOverview"
                    icon: "grid"
                    caption: qsTr("ALL")
                    selected: root.selectedTab === "overview"
                    onClicked: root.selectedTab = "overview"
                }

                Rectangle { width: 1; height: 30; anchors.verticalCenter: parent.verticalCenter; color: Theme.hairline }

                Repeater {
                    model: AiUsage.shown
                    delegate: AiProviderTab {
                        required property var modelData
                        objectName: "tabProvider-" + modelData.id
                        provider: modelData
                        selected: root.selectedTab === modelData.id
                        onClicked: root.selectedTab = modelData.id
                    }
                }
            }
        }
    }

    // ── Empty state ─────────────────────────────────────────────────────
    ArchiveFrame {
        visible: AiUsage.shown.length === 0
        Layout.fillWidth: true
        implicitHeight: 112
        cornerLength: 10

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 8
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: AiUsage.providers.length ? qsTr("No provider has data yet") : qsTr("No AI providers enabled")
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

    // ── Content ─────────────────────────────────────────────────────────
    Flickable {
        visible: AiUsage.shown.length > 0
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(content.implicitHeight, 460)
        contentHeight: content.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Controls.ScrollBar.vertical: Controls.ScrollBar { policy: Controls.ScrollBar.AsNeeded }

        ColumnLayout {
            id: content
            width: parent.width
            spacing: 8

            // Overview totals: plan value, money billed, tokens, highest limit.
            RowLayout {
                visible: !root.selected
                Layout.fillWidth: true
                Layout.bottomMargin: 4
                spacing: 16

                Total {
                    visible: root.prefs.showCost !== false && AiUsage.totalEstCost > 0
                    label: qsTr("API EQUIV · %1").arg(Fmt.windowLabel(root.prefs.costWindow))
                    value: "≈" + Fmt.money(AiUsage.totalEstCost, root.currency)
                    tint: Theme.accent
                }
                Total {
                    visible: root.prefs.showCost !== false && AiUsage.totalSpent > 0
                    label: qsTr("SPENT · %1").arg(Fmt.windowLabel(root.prefs.costWindow))
                    value: Fmt.money(AiUsage.totalSpent, root.currency)
                }
                Total {
                    visible: root.prefs.showTokens !== false && AiUsage.totalTokens > 0
                    label: qsTr("TOKENS")
                    value: Fmt.tokens(AiUsage.totalTokens)
                }
                Item { Layout.fillWidth: true }
                Total {
                    visible: AiUsage.peak >= 0
                    label: qsTr("PEAK 5H")
                    value: Math.round(AiUsage.peak) + "%"
                    tint: AiUsage.levelColor(AiUsage.peak, Theme.text)
                }
            }

            Repeater {
                model: root.selected ? [] : AiUsage.shown
                delegate: AiOverviewRow {
                    required property var modelData
                    Layout.fillWidth: true
                    provider: modelData
                    onClicked: root.selectedTab = modelData.id
                }
            }

            Loader {
                active: !!root.selected
                visible: active
                Layout.fillWidth: true
                sourceComponent: AiProviderDetail {
                    provider: root.selected
                    now: root.now
                    onEditRequested: p => {
                        AiUsage.pendingEdit = p
                        Shell.openPage("usage-settings")
                    }
                }
            }
        }
    }
}
