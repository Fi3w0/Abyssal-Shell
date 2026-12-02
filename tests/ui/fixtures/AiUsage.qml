pragma Singleton
import QtQuick
QtObject {
    property var providers: []
    property var catalog: []
    property var prefs: ({ costWindow: "7d", showCost: true, showTokens: true, showLimits: true, showPace: true, showSparkline: true, currency: "$", refreshMinutes: 2, hideUnavailable: true, warnAt: 70, critAt: 90, notify: false, widgetStyle: "individual", widgetSource: "auto", rates: [] })
    property var shown: providers.filter(p => p.available || p.error)
    property var metered: shown.filter(p => p.showBars && p.windows && p.windows.length > 0)
    property int activeCount: shown.length
    property real totalSpent: 0
    property real totalEstCost: 0
    property real totalTokens: 0
    property real peak: -1
    property real weekPeak: -1
    property var peakProvider: providers.length ? providers[0] : null
    property bool trouble: false
    property bool minorTrouble: false
    property bool refreshing: false
    property bool saving: false
    property bool testing: false
    property var testResult: null
    property string testError: ""
    property string error: ""
    property var pendingEdit: null
    property var calls: []
    function level(pct) { return pct >= prefs.critAt ? 2 : pct >= prefs.warnAt ? 1 : 0 }
    function levelColor(pct, calm) { const l = level(pct); return l === 2 ? "#ff5577" : l === 1 ? "#ffaa33" : (calm || "#8877ff") }
    function override(id, changes) { calls = calls.concat([["override", id, changes]]) }
    function refresh() { calls = calls.concat([["refresh"]]) }
    function toggleProvider(id, enabled) { calls = calls.concat([["toggle", id, !!enabled]]) }
    function saveProvider(spec) { calls = calls.concat([["save", spec]]) }
    function deleteProvider(id) { calls = calls.concat([["delete", id]]) }
    function savePrefs(changes) { prefs = Object.assign({}, prefs, changes); calls = calls.concat([["prefs", changes]]) }
    function saveApiKey(id, key) { calls = calls.concat([["saveApiKey", id, key ? "***" : ""]]) }
    function testProvider(spec) { calls = calls.concat([["test", spec]]) }
    function clearTest() { testResult = null; testError = "" }
}
