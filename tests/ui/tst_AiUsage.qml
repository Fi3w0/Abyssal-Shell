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
            AiUsage.prefs = { costWindow: "7d", showCost: true, showTokens: true, showLimits: true, showPace: true, showSparkline: true, currency: "$", refreshMinutes: 2,
                              hideUnavailable: true, warnAt: 70, critAt: 90, notify: false, widgetStyle: "individual", widgetSource: "auto", rates: [] }
            AiUsage.providers = [
                {
                    id: "claude", name: "Claude Code", short: "C", icon: "claude", custom: false,
                    available: true, error: "", model: "sonnet-4.6", detail: "", sourceLabel: "claude-statusline",
                    status: { indicator: "none", description: "Operational" }, statusLink: "https://status.claude.com",
                    windows: [{ name: "5 hours", used: 42, resets_at: 0, pace: 50 }, { name: "Week", used: 76, resets_at: 0, pace: 60 }],
                    tokens: { input: 200000, output: 50000, cache: 1200000, total: 1450000 },
                    estCostUsd: 4.85, daily: [0.5, 0.9, 1.2, 0.4, 0.7, 0.6, 0.55],
                    credits: null, primaryUsed: 42, secondaryUsed: 76, local: false,
                    billing: "subscription", showBars: true, showCost: true, showTokens: true, via: "", stale: false
                },
                {
                    id: "deepseek", name: "DeepSeek", short: "D", icon: "deepseek", custom: false,
                    available: true, error: "", model: "deepseek-flash", detail: "", sourceLabel: "api.deepseek.com",
                    status: { indicator: "none", description: "OK" }, statusLink: "",
                    windows: [],
                    tokens: { input: 300000, output: 90000, cache: 8000000, total: 8390000 },
                    spentUsd: 0.88, estCostUsd: null, daily: [0.1, 0.0, 0.2, 0.1, 0.1, 0.12, 0.1],
                    credits: { remaining: 1.63, unit: "$" }, primaryUsed: null, secondaryUsed: null, local: false,
                    billing: "api", showBars: false, showCost: true, showTokens: true, via: "OpenCode", stale: false
                },
                {
                    id: "codex", name: "Codex", short: "O", icon: "openai", available: false, error: "", windows: [],
                    billing: "subscription", showBars: false, status: { indicator: "unknown" }
                }
            ]
            AiUsage.catalog = [
                { id: "claude", name: "Claude Code", icon: "claude", enabled: true, builtin: true, hint: "Claude Code" },
                { id: "opencode", name: "OpenCode", icon: "opencode", enabled: true, builtin: true, hint: "OpenCode DB" },
                { id: "deepseek", name: "DeepSeek", icon: "deepseek", enabled: true, builtin: true, hint: "DeepSeek", override: {} },
                { id: "gemini", name: "Gemini", icon: "gemini", enabled: false, builtin: true, hint: "Gemini" }
            ]
            AiUsage.totalEstCost = 5.57
            AiUsage.totalTokens = 9840000
            AiUsage.peak = 42
            wait(20)
        }

        function countByName(item, name) {
            let n = item.objectName === name && item.visible ? 1 : 0
            for (const c of item.children) n += countByName(c, name)
            return n
        }

        function test_overviewTabsWindowAndSettingsNavigation() {
            seedProviders()
            // Codex is not installed: it stays out while "hide providers with no data" is on.
            compare(panel.visibleProviders.length, 2)
            verify(findChild(panel, "tabProvider-codex") === null)
            // Only Claude has quota windows: one meter pair in the row, one in the switcher.
            compare(countByName(panel, "rowMeters"), 1)
            compare(countByName(panel, "tabMeters"), 1)
            const tab = findChild(panel, "tabProvider-deepseek")
            verify(tab !== null)
            mouseClick(tab)
            wait(10)
            compare(panel.visibleProviders.length, 1)
            compare(panel.visibleProviders[0].id, "deepseek")
            // API provider: balance and spend, never limit bars.
            compare(countByName(panel, "limitFill"), 0)

            mouseClick(findChild(panel, "tabProvider-claude"))
            wait(10)
            compare(countByName(panel, "limitFill"), 2)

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
            const style = findChild(settingsPage, "widgetStyle-percent")
            const flick = findChild(settingsPage, "displayFlick")
            flick.contentY = flick.contentHeight - flick.height
            wait(10)
            mouseClick(style)
            wait(10)
            compare(AiUsage.prefs.widgetStyle, "percent")
        }

        function test_providerOverridesAndPricing() {
            seedProviders()
            mouseClick(findChild(settingsPage, "settingsTabProviders"))
            wait(10)
            const expand = findChild(settingsPage, "expandProvider-deepseek")
            verify(expand !== null)
            mouseClick(expand)
            wait(20)
            const plan = findChild(settingsPage, "billing-deepseek-plan")
            verify(plan !== null)
            mouseClick(plan)
            wait(10)
            const call = AiUsage.calls.find(c => c[0] === "override")
            verify(call !== undefined)
            compare(call[1], "deepseek")
            compare(call[2].billing, "plan")

            mouseClick(findChild(settingsPage, "settingsTabPricing"))
            wait(10)
            mouseClick(findChild(settingsPage, "addRate"))
            wait(10)
            const match = findChild(settingsPage, "rate-0-match")
            verify(match !== null)
            match.text = "glm"
            match.editingFinished()
            mouseClick(findChild(settingsPage, "saveRates"))
            wait(10)
            compare(AiUsage.prefs.rates.length, 1)
            compare(AiUsage.prefs.rates[0].match, "glm")
        }

        function test_widgetPercentStyleUsesRealLimitsOnly() {
            seedProviders()
            AiUsage.prefs = Object.assign({}, AiUsage.prefs, { widgetStyle: "percent" })
            wait(10)
            compare(individualWidget.mode, "individual") // a widget's own mode wins
            compare(mergedWidget.mode, "merged")
            // auto source shows only providers with readable limits.
            compare(individualWidget.providers.length, 1)
            compare(individualWidget.providers[0].id, "claude")
            // Real meters are drawn from modelData windows (Qt sequence, not a JS Array).
            compare(countByName(individualWidget, "widgetMeters"), 1)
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
