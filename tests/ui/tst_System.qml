import QtQuick
import QtTest
import "../panels" as Panels
import "../widgets" as Widgets
import "../components"
import "../services"
import "../components/SystemStat.js" as Stat

Item {
    id: scene
    width: 900; height: 700

    Widgets.System {
        id: chip
        x: 20; y: 20
        width: implicitWidth; height: 28
        ctx: ({ output: "eDP-1", edge: "top", vertical: false, thickness: 36, options: {} })
    }

    Widgets.System {
        id: styled
        x: 20; y: 70
        width: implicitWidth; height: 28
        ctx: ({ output: "eDP-1", edge: "top", vertical: false, thickness: 36,
                options: { stats: [{ id: "cpu", style: "bar" }, { id: "battery", style: "icon" }], rightAction: "monitor", monitor: "htop" } })
    }

    Rectangle {
        x: 20; y: 120; width: 320; height: 520
        color: Theme.base
        Panels.SystemPanel { id: panel; anchors { fill: parent; margins: 14 } active: true }
    }

    Rectangle {
        x: 380; y: 120; width: 480; height: 300
        color: Theme.base
        SystemStatsEditor {
            id: editor
            anchors { fill: parent; margins: 10 }
            property var last
            onChanged: stats => { last = stats; value = stats }
        }
    }

    TestCase {
        name: "SystemStats"
        when: windowShown

        function test_defaultChipShowsFourValues() {
            compare(chip.stats.map(s => s.id), ["ram", "cpu", "gpu", "battery"])
            verify(chip.shown)
            // One merged chip must be narrower than the four old chips (~4 x 70 px).
            verify(chip.implicitWidth < 240, "chip width " + chip.implicitWidth)
        }

        function test_valueTickKeepsModel() {
            // Meters animate only if their delegates survive a stats tick.
            const before = chip.stats, rows = panel.rows
            SystemInfo.cpuPct = 64
            SystemInfo.ramUsedMb = 5000
            verify(chip.stats === before, "chip model rebuilt on a value change")
            verify(panel.rows === rows, "popup rows rebuilt on a value change")
            SystemInfo.hasBattery = false
            verify(chip.stats !== before, "model follows a stat appearing or going away")
            SystemInfo.hasBattery = true
            SystemInfo.cpuPct = 5
            SystemInfo.ramUsedMb = 3072
        }

        function test_stylesAndOrder() {
            compare(styled.stats.map(s => s.id + ":" + s.style), ["cpu:bar", "battery:icon"])
            verify(styled.implicitWidth < chip.implicitWidth)
        }

        function test_rightClickOpensConfiguredMonitor() {
            SystemInfo.calls = []
            mouseClick(styled, styled.width / 2, styled.height / 2, Qt.RightButton)
            compare(SystemInfo.calls.length, 1)
            compare(SystemInfo.calls[0][1], "htop")
        }

        function test_leftClickTogglesPopup() {
            Shell.calls = []
            mouseClick(chip, chip.width / 2, chip.height / 2)
            compare(Shell.calls[0], ["toggleDetail", "system"])
        }

        function test_hiddenWithoutAnyAvailableStat() {
            SystemInfo.hasBattery = false
            compare(styled.stats.map(s => s.id), ["cpu"])
            SystemInfo.hasBattery = true
        }

        function test_panelRowsAndProcessWatch() {
            compare(panel.rows.length, 6)
            verify(SystemInfo.processWatch, "popup asks for processes while open")
            panel.active = false
            verify(!SystemInfo.processWatch)
            panel.active = true
        }

        function test_editorToggleAndMove() {
            editor.value = undefined
            compare(editor.rows.length, 6)
            editor.move(0, 1)
            compare(editor.last.map(s => s.id), ["cpu", "ram", "gpu", "battery"])
            editor.commit(editor.shown.concat([{ id: "cpu-temp", style: "bar" }]))
            compare(editor.shown.length, 5)
            compare(editor.rows[4].style, "bar")
        }

        function test_normalizeDropsJunk() {
            compare(Stat.normalize([{ id: "cpu", style: "weird" }, "ram", { id: "cpu" }, { id: "nope" }]),
                    [{ id: "cpu", style: "text" }, { id: "ram", style: "text" }])
            compare(Stat.normalize(null).length, 4)
        }

        function test_procSnapshotDeltas() {
            const a = Stat.parseSnapshot("total 1000\npage 4096\n10 (kitty) S 1 1 1 0 -1 0 0 0 0 0 100 50 0 0 20 0 1 0 5 0 2560\n11 (Web Content (x)) R 1 1 1 0 -1 0 0 0 0 0 10 0 0 0 20 0 1 0 5 0 256\n")
            compare(Object.keys(a.procs).length, 2)
            compare(a.procs["11"].name, "Web Content (x)")
            compare(a.procs["10"].ticks, 150)
            const b = Stat.parseSnapshot("total 1200\npage 4096\n10 (kitty) S 1 1 1 0 -1 0 0 0 0 0 110 50 0 0 20 0 1 0 5 0 2560\n11 (Web Content (x)) R 1 1 1 0 -1 0 0 0 0 0 60 0 0 0 20 0 1 0 5 0 256\n")
            const top = Stat.topProcesses(a, b, 5)
            compare(top[0].name, "Web Content (x)")
            fuzzyCompare(top[0].cpu, 25, 0.01)
            fuzzyCompare(top[1].rssMb, 10, 0.01)
        }

        function test_monitorCommand() {
            compare(Stat.monitorCommand("/t", "htop", true), ["/t", "sh", "-c", "htop"])
            compare(Stat.monitorCommand("/t", "gnome-system-monitor", false), ["sh", "-c", "gnome-system-monitor"])
            compare(Stat.monitorCommand("/t", "  ", true)[0], "/t")
        }
    }
}
