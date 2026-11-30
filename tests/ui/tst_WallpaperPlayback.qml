import QtQuick
import QtTest
import "../../components/WallpaperPlayback.js" as Playback

TestCase {
    name: "WallpaperPlayback"
    readonly property var screens: [
        {name: "left", x: -1000, y: 0, width: 1000, height: 800},
        {name: "right", x: 0, y: 0, width: 1200, height: 800}
    ]
    readonly property var workspaces: [
        {output: "left", workspace: 1, active: true},
        {output: "right", workspace: 2, active: true}
    ]
    function window(extra) {
        return Object.assign({output: "right", workspace: 2, fullscreen: true,
            geometry: {x: 0, y: 0, width: 1200, height: 800}}, extra)
    }
    function coverage(windows) {
        return Playback.coveredOutputs(windows, workspaces, screens).join(",")
    }
    function test_only_covered_monitor_pauses() {
        compare(coverage([window({})]), "right")
        compare(coverage([]), "")
    }
    function test_maximized_and_fullscreen_both_cover() {
        compare(coverage([window({fullscreen: false, maximized: true})]), "right")
        compare(coverage([window({fullscreen: false, maximized: false})]), "")
    }
    function test_hidden_workspace_or_unmapped_window_does_not_pause() {
        compare(coverage([window({workspace: 1})]), "")
        compare(coverage([window({geometry: null})]), "")
        compare(coverage([window({geometry: {x: 1500, y: 0, width: 1200, height: 800}})]), "")
    }
    function test_remaining_cover_keeps_pause_and_negative_output_positions_work() {
        const left = window({output: "left", workspace: 1,
            geometry: {x: -1000, y: 0, width: 1000, height: 800}})
        compare(coverage([window({}), left, window({})]), "left,right")
        compare(coverage([left]), "left")
    }
    function test_ocean_fullscreen_uses_owner_output() {
        compare(coverage([window({output: null, entry_output: "left", workspace: null,
            geometry: {x: 10000, y: 10000, width: 1000, height: 800}})]), "left")
    }
}
