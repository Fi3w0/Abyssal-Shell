pragma Singleton
import QtQuick
QtObject {
    property var result: ({ sources: [], updates: [], news: 0, unchecked: false })
    property var updates: []
    property var sources: []
    property var ignored: []
    property int count: 1
    property int important: 0
    property int news: 0
    property bool checking: false
    property bool upgrading: false
    property bool canSync: true
    property string busy: ""
    property string errors: ""
    property real synced: 0
    property var calls: []
    function check(scheduled) { calls = calls.concat([["check", !!scheduled]]) }
    function upgrade(ids) { calls = calls.concat([["upgrade", ids || []]]) }
    function upgradePackage(src, pkgId, repo) { calls = calls.concat([["upgradePackage", src, pkgId, repo || ""]]) }
    function ignorePackage(name) { calls = calls.concat([["ignorePackage", name]]); ignored = ignored.concat([name]) }
    function unignorePackage(name) { calls = calls.concat([["unignorePackage", name]]); ignored = ignored.filter(x => x !== name) }
    function sync() { calls = calls.concat([["sync"]]) }
    function manage() { calls = calls.concat([["manage"]]) }
    function openNews() { calls = calls.concat([["openNews"]]) }
}
