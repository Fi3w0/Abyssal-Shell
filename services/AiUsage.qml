pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Universal CodexBar-style AI usage service backed by scripts/ai-usage and
// ~/.config/abyssal/ai-providers.json. Supports built-in local detectors plus
// arbitrary user-defined http_json, command, json_file and status_only providers.
Singleton {
    id: root

    property var data: ({
        providers: [], catalog: [], claude: null, codex: null, status: {},
        prefs: { costWindow: "7d", showCost: true, showTokens: true, showLimits: true, showPace: true, showSparkline: true, currency: "$", refreshMinutes: 2, hideUnavailable: true, warnAt: 70, critAt: 90, notify: false, widgetStyle: "individual", widgetSource: "auto", rates: [] }
    })
    readonly property var providers: Array.isArray(data.providers) ? data.providers : []
    readonly property var catalog: Array.isArray(data.catalog) ? data.catalog : []
    readonly property var prefs: data.prefs || ({ costWindow: "7d", showCost: true, showTokens: true, showLimits: true, showPace: true, showSparkline: true, currency: "$", refreshMinutes: 2, hideUnavailable: true, warnAt: 70, critAt: 90, notify: false, widgetStyle: "individual", widgetSource: "auto", rates: [] })
    readonly property var claude: data.claude
    readonly property var codex: data.codex
    readonly property var status: data.status || ({})

    readonly property bool refreshing: runner.running
    readonly property bool saving: mutator.running
    readonly property bool testing: tester.running
    property var testResult: null
    property string testError: ""
    property string error: ""
    property var pendingEdit: null

    readonly property int warnAt: Number(prefs.warnAt || 70)
    readonly property int critAt: Number(prefs.critAt || 90)

    // What the panel and widget show: unavailable providers drop out unless the
    // user wants them, and "hide when idle" providers drop out with no activity.
    readonly property var shown: providers.filter(p => {
        if (!p.available && !p.error && prefs.hideUnavailable !== false) return false
        if (p.hideIdle && !hasActivity(p)) return false
        return true
    })
    readonly property var metered: shown.filter(p => p.showBars && !!p.windows && p.windows.length > 0)

    readonly property int activeCount: shown.length
    // API list-price value of usage that a plan or subscription already covers.
    readonly property real totalEstCost: {
        let sum = 0
        for (const p of shown)
            if (p.billing !== "api" && p.showCost !== false && typeof p.estCostUsd === "number" && Number.isFinite(p.estCostUsd)) sum += p.estCostUsd
        return Math.round(sum * 100) / 100
    }
    // Money actually billed per token (API providers).
    readonly property real totalSpent: {
        let sum = 0
        for (const p of shown)
            if (p.showCost !== false && typeof p.spentUsd === "number" && Number.isFinite(p.spentUsd)) sum += p.spentUsd
        return Math.round(sum * 100) / 100
    }
    readonly property real totalTokens: {
        let sum = 0
        for (const p of shown)
            if (p.tokens && typeof p.tokens.total === "number" && Number.isFinite(p.tokens.total)) sum += p.tokens.total
        return sum
    }
    readonly property real peak: {
        let best = -1
        for (const p of metered)
            if (typeof p.primaryUsed === "number" && p.primaryUsed > best) best = p.primaryUsed
        return best
    }
    readonly property real weekPeak: {
        let best = -1
        for (const p of metered)
            if (typeof p.secondaryUsed === "number" && p.secondaryUsed > best) best = p.secondaryUsed
        return best
    }
    readonly property var peakProvider: {
        let pick = null
        for (const p of metered)
            if (!pick || p.primaryUsed > pick.primaryUsed) pick = p
        return pick || (shown.length ? shown[0] : null)
    }
    readonly property bool trouble: shown.some(p => p.status && ["major", "critical"].includes(p.status.indicator))
    readonly property bool minorTrouble: shown.some(p => p.status && p.status.indicator === "minor")

    function hasActivity(p) {
        return (p.tokens && p.tokens.total > 0) || (p.windows && p.windows.some(w => w.used > 0))
            || (typeof p.spentUsd === "number" && p.spentUsd > 0)
    }

    // 0 normal, 1 warning, 2 critical, from the user's thresholds.
    function level(pct) {
        return pct >= critAt ? 2 : pct >= warnAt ? 1 : 0
    }

    function levelColor(pct, calm) {
        const l = level(pct)
        return l === 2 ? Theme.rose : l === 1 ? Theme.warn : (calm || Theme.accent)
    }

    function used(src, name) {
        const w = src && src.windows ? src.windows.find(x => x.name === name) : null
        return w ? w.used : -1
    }

    function refresh() {
        if (!runner.running) runner.running = true
    }

    function toggleProvider(id, enabled) {
        if (!id || mutator.running) return
        root.error = ""
        mutator.command = [Quickshell.shellPath("scripts/ai-usage"), "toggle", String(id), enabled ? "true" : "false"]
        mutator.running = true
    }

    function saveProvider(spec) {
        if (!spec || mutator.running) return
        root.error = ""
        mutator.command = [Quickshell.shellPath("scripts/ai-usage"), "save", JSON.stringify(spec)]
        mutator.running = true
    }

    function deleteProvider(id) {
        if (!id || mutator.running) return
        root.error = ""
        mutator.command = [Quickshell.shellPath("scripts/ai-usage"), "delete", String(id)]
        mutator.running = true
    }

    function override(id, changes) {
        if (!id || !changes || mutator.running) return
        root.error = ""
        mutator.command = [Quickshell.shellPath("scripts/ai-usage"), "override", String(id), JSON.stringify(changes)]
        mutator.running = true
    }

    function savePrefs(changes) {
        if (!changes || mutator.running) return
        root.error = ""
        data = Object.assign({}, data, { prefs: Object.assign({}, prefs, changes) })
        mutator.command = [Quickshell.shellPath("scripts/ai-usage"), "prefs", JSON.stringify(changes)]
        mutator.running = true
    }

    function saveApiKey(id, key) {
        if (!id || keyWriter.running) return
        root.error = ""
        keyWriter.pendingKey = String(key || "")
        keyWriter.command = [Quickshell.shellPath("scripts/ai-usage"), "set-key", String(id)]
        keyWriter.running = true
    }

    function testProvider(spec) {
        if (!spec || tester.running) return
        root.testResult = null
        root.testError = ""
        tester.command = [Quickshell.shellPath("scripts/ai-usage"), "test", JSON.stringify(spec)]
        tester.running = true
    }

    function clearTest() {
        root.testResult = null
        root.testError = ""
    }

    // Last seen level per provider window ("id|name|resets_at" -> 0..2). The first
    // reading only records levels, so restarting the shell never re-alerts.
    property var seenLevels: ({})
    property bool primed: false

    function checkThresholds() {
        const next = {}
        for (const p of metered) {
            for (const w of p.windows) {
                const key = p.id + "|" + w.name + "|" + (w.resets_at || "")
                const lvl = level(w.used || 0)
                next[key] = lvl
                if (primed && prefs.notify && lvl > (seenLevels[key] || 0))
                    Notifications.push("AI usage", qsTr("%1 %2 at %3%").arg(p.name).arg(w.name).arg(Math.round(w.used)),
                                       lvl === 2 ? qsTr("Critical: past %1%.").arg(critAt) : qsTr("Past the %1% warning.").arg(warnAt), "", null)
            }
        }
        seenLevels = next
        primed = true
    }

    Process {
        id: runner
        command: [Quickshell.shellPath("scripts/ai-usage")]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const parsed = JSON.parse(text)
                    if (parsed && typeof parsed === "object") {
                        root.data = parsed
                        root.checkThresholds()
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: mutator
        stderr: StdioCollector {
            onStreamFinished: if (text.trim()) root.error = text.trim().split("\n").slice(-1)[0]
        }
        onExited: code => {
            if (code === 0) {
                root.error = ""
                root.refresh()
            } else if (!root.error) {
                root.error = "Could not update AI providers"
            }
        }
    }

    Process {
        id: keyWriter
        property string pendingKey: ""
        stdinEnabled: true
        onStarted: {
            write(pendingKey + "\n")
            stdinEnabled = false
            pendingKey = ""
        }
        stderr: StdioCollector {
            onStreamFinished: if (text.trim()) root.error = text.trim().split("\n").slice(-1)[0]
        }
        onExited: code => {
            stdinEnabled = true
            if (code === 0) {
                root.error = ""
                root.refresh()
            } else if (!root.error) {
                root.error = "Could not save API key"
            }
        }
    }

    Process {
        id: tester
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.testResult = JSON.parse(text) } catch (e) {}
            }
        }
        stderr: StdioCollector {
            onStreamFinished: if (text.trim()) root.testError = text.trim().split("\n").slice(-1)[0]
        }
    }

    Timer { running: true; repeat: true; interval: Math.max(1, Number(root.prefs.refreshMinutes || 2)) * 60000; triggeredOnStart: true; onTriggered: root.refresh() }

    FileView {
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/abyssal/claude-usage.json"
        watchChanges: true
        printErrors: false
        onFileChanged: settle.restart()
    }

    FileView {
        path: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/abyssal/ai-providers.json"
        watchChanges: true
        printErrors: false
        onFileChanged: settle.restart()
    }

    Timer { id: settle; interval: 800; onTriggered: root.refresh() }

    // qs -c abyssal ipc call aiusage refresh | count
    IpcHandler {
        target: "aiusage"
        function refresh(): void { root.refresh() }
        function count(): int { return root.activeCount }
    }
}
