import QtQuick
import QtTest
import "../panels" as Panels
import "../widgets" as Widgets
import "../components"
import "../services"

Item {
    id: scene
    width: 1100; height: 740

    Rectangle {
        x: 20; y: 20; width: 500; height: 640
        color: Theme.base
        Panels.AiUsagePanel {
            id: panel
            anchors { fill: parent; margins: 14 }
            active: true
        }
    }

    Rectangle {
        x: 540; y: 140; width: 520; height: 560
        color: Theme.base
        Panels.AiUsageSettingsPage {
            id: settingsPage
            anchors { fill: parent; margins: 14 }
            active: true
        }
    }

    Widgets.AiUsage {
        id: mergedWidget
        x: 540; y: 30
        width: implicitWidth; height: 28
        ctx: ({ output: "DP-1", edge: "top", vertical: false, thickness: 36,
                options: { mode: "merged", hoverCard: false } })
    }

    Widgets.AiUsage {
        id: individualWidget
        x: 540; y: 80
        width: implicitWidth; height: 28
        ctx: ({ output: "DP-1", edge: "top", vertical: false, thickness: 36,
                options: { mode: "individual", weekly: true, hoverCard: false } })
    }

    TestCase {
        name: "CodexBarAiTracker"
        when: windowShown

        function seedProviders() {
            AiUsage.calls = []
            Shell.calls = []
            panel.selectedTab = "overview"
            settingsPage.section = "providers"
            AiUsage.prefs = { costWindow: "7d", showCost: true, showTokens: true, showLimits: true, showPace: true, showSparkline: true, currency: "$", refreshMinutes: 2 }
            AiUsage.providers = [
                {
                    id: "claude", name: "Claude Code", short: "C", icon: "claude", custom: false,
                    available: true, error: "", model: "sonnet-4.6", detail: "", sourceLabel: "claude-statusline",
                    status: { indicator: "none", description: "Operational" }, statusLink: "https://status.claude.com",
                    windows: [{ name: "5 hours", used: 42, resets_at: 0, pace: 50 }, { name: "Week", used: 76, resets_at: 0, pace: 60 }],
                    tokens: { input: 200000, output: 50000, cache: 1200000, total: 1450000 },
                    estCostUsd: 4.85, daily: [0.5, 0.9, 1.2, 0.4, 0.7, 0.6, 0.55],
                    credits: null, primaryUsed: 42, secondaryUsed: 76, local: false
                },
                {
                    id: "opencode", name: "OpenCode", short: "OC", icon: "opencode", custom: false,
                    available: true, error: "", model: "deepseek/deepseek-flash", detail: "4 session(s) in window", sourceLabel: "opencode.db",
                    status: { indicator: "none", description: "Local" }, statusLink: "",
                    windows: [],
                    tokens: { input: 300000, output: 90000, cache: 8000000, total: 8390000 },
                    estCostUsd: 0.72, daily: [0.1, 0.0, 0.2, 0.1, 0.1, 0.12, 0.1],
                    credits: null, primaryUsed: null, secondaryUsed: null, local: false
                }
            ]
            AiUsage.catalog = [
                { id: "claude", name: "Claude Code", icon: "claude", enabled: true, builtin: true, hint: "Claude Code" },
                { id: "opencode", name: "OpenCode", icon: "opencode", enabled: true, builtin: true, hint: "OpenCode DB" },
                { id: "gemini", name: "Gemini", icon: "gemini", enabled: false, builtin: true, hint: "Gemini" }
            ]
            AiUsage.totalEstCost = 5.57
            AiUsage.totalTokens = 9840000
            AiUsage.peak = 42
            wait(20)
        }

        function test_overviewTabsWindowAndSettingsNavigation() {
            seedProviders()
            compare(panel.visibleProviders.length, 2)
            const tab = findChild(panel, "tabProvider-opencode")
            verify(tab !== null)
            mouseClick(tab)
            wait(10)
            compare(panel.visibleProviders.length, 1)
            compare(panel.visibleProviders[0].id, "opencode")

            const win30 = findChild(panel, "windowBtn-30d")
            verify(win30 !== null)
            mouseClick(win30)
            wait(10)
            compare(AiUsage.prefs.costWindow, "30d")

            const settingsBtn = findChild(panel, "openAiSettings")
            verify(settingsBtn !== null)
            mouseClick(settingsBtn)
            wait(10)
            compare(Shell.calls[0][0], "openPage")
            compare(Shell.calls[0][1], "usage-settings")
        }

        function test_settingsPageSavesCustomEndpointAndDisplayPrefs() {
            seedProviders()
            const epTab = findChild(settingsPage, "settingsTabEndpoints")
            verify(epTab !== null)
            mouseClick(epTab)
            wait(10)
            compare(settingsPage.section, "endpoints")

            const nameBox = findChild(settingsPage, "endpointName")
            const urlBox = findChild(settingsPage, "endpointUrl")
            const saveBtn = findChild(settingsPage, "saveEndpointBtn")
            verify(nameBox !== null && urlBox !== null && saveBtn !== null)
            nameBox.text = "LiteLLM Local"
            urlBox.text = "http://127.0.0.1:4000/v1"
            wait(10)
            mouseClick(saveBtn)
            wait(10)
            const saveCall = AiUsage.calls.find(c => c[0] === "save")
            verify(saveCall !== undefined)
            compare(saveCall[1].name, "LiteLLM Local")
            compare(saveCall[1].kind, "openai_compat")

            const dispTab = findChild(settingsPage, "settingsTabDisplay")
            mouseClick(dispTab)
            wait(10)
            compare(settingsPage.section, "display")
        }

        function test_barWidgetMergedAndIndividualClicks() {
            seedProviders()
            verify(mergedWidget.shown)
            verify(individualWidget.shown)
            mouseClick(mergedWidget, mergedWidget.width / 2, mergedWidget.height / 2, Qt.LeftButton)
            mouseClick(mergedWidget, mergedWidget.width / 2, mergedWidget.height / 2, Qt.MiddleButton)
            wait(10)
            compare(Shell.calls.length, 1)
            compare(Shell.calls[0][1], "usage")
            compare(AiUsage.calls.length, 1)
            compare(AiUsage.calls[0][0], "refresh")
        }
    }
}
