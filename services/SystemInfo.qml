pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import "../components/SystemStat.js" as Stat

// Machine-wide stats, polled once for every bar on every monitor.
Singleton {
    id: root

    property int    cpuPct: 0
    property var    cpuHistory: []
    property int    ramUsedMb: 0
    property int    ramTotalMb: 1
    property int    _ramTotalKb: 0
    property real   cpuTemp: 0
    property string netType: ""        // "wifi" | "ethernet" | ""
    property string netName: ""
    // Signal of the connected Wi-Fi network, from NetworkManager (the
    // kernel's /proc/net/wireless is missing with newer drivers like mt7925).
    readonly property var wifiNetwork: {
        const dev = Networking.devices.values.find(d => d.type === DeviceType.Wifi)
        return dev ? dev.networks.values.find(n => n.connected) ?? null : null
    }
    readonly property int wifiSignal: wifiNetwork ? Math.round(wifiNetwork.signalStrength * 100) : 0
    property bool   recording: false
    property bool   hasBacklight: false

    // Laptop-only widgets hide themselves when this is false. Read straight
    // from sysfs (not UPower): upowerd isn't installed on every system this
    // runs on, and sysfs needs nothing running to answer.
    property bool hasBattery: false
    property int  batteryPct: 0
    property bool charging: false

    property var _prevCpu: []

    // One short-lived shell per tick for everything the bar polls: /proc is
    // read with shell builtins (no awk/cat forks), and the same process walks
    // hwmon for the CPU temperature. Keeps the 5 s cadence at one spawn.
    Process {
        id: statsProc
        command: ["sh", "-c", `read -r cpu < /proc/stat; echo "cpu:$cpu"
while read -r key value _; do
    case "$key" in
        MemTotal:|MemAvailable:) echo "$key $value" ;;
    esac
done < /proc/meminfo
t=""
for n in k10temp coretemp cpu_thermal soc_thermal thinkpad acpitz; do
    for h in /sys/class/hwmon/*; do
        read -r hn < "$h/name" 2>/dev/null || continue
        [ "$hn" = "$n" ] || continue
        read -r v < "$h/temp1_input" 2>/dev/null || continue
        [ -n "$v" ] && [ "$v" -gt 0 ] && { t=$((v/1000)); break 2; }
    done
done
if [ -z "$t" ]; then
    for z in /sys/class/thermal/thermal_zone*; do
        read -r ty < "$z/type" 2>/dev/null || continue
        case "$ty" in
            x86_pkg_temp|*cpu*|*CPU*|*pkg*|*soc*)
                read -r v < "$z/temp" 2>/dev/null || continue
                [ -n "$v" ] && [ "$v" -gt 0 ] && { t=$((v/1000)); break; } ;;
        esac
    done
fi
[ -n "$t" ] && echo "temp:$t"`]
        stdout: SplitParser { onRead: line => root.readStats(line) }
    }

    function readStats(line) {
        if (line.startsWith("cpu:")) {
            // user nice system idle iowait irq softirq
            const f = line.slice(4).trim().split(/\s+/).slice(1, 8).map(Number)
            if (f.length !== 7 || f.some(n => !Number.isFinite(n))) return
            if (root._prevCpu.length === 7) {
                const total = f.reduce((a, b) => a + b, 0)
                const pTotal = root._prevCpu.reduce((a, b) => a + b, 0)
                const dt = total - pTotal
                root.cpuPct = dt > 0 ? Math.round((1 - (f[3] - root._prevCpu[3]) / dt) * 100) : 0
                const hist = root.cpuHistory.slice()
                hist.push(root.cpuPct)
                if (hist.length > 40) hist.shift()
                root.cpuHistory = hist
            }
            root._prevCpu = f
        } else if (line.startsWith("MemTotal:")) {
            const total = parseInt(line.split(/\s+/)[1]) || 0
            root._ramTotalKb = total
            if (total > 0) root.ramTotalMb = Math.max(1, Math.floor(total / 1024))
        } else if (line.startsWith("MemAvailable:")) {
            const available = parseInt(line.split(/\s+/)[1]) || 0
            root.ramUsedMb = Math.max(0, Math.floor((root._ramTotalKb - available) / 1024))
        } else if (line.startsWith("temp:")) {
            const v = parseFloat(line.slice(5))
            if (v > 0) root.cpuTemp = v
        }
    }

    // First connected wifi/ethernet device and its connection name.
    Process {
        id: netProc
        command: ["nmcli", "-t", "-f", "TYPE,STATE,CONNECTION", "device"]
        stdout: StdioCollector {
            onStreamFinished: {
                let type = "", name = ""
                for (const line of text.split("\n")) {
                    const p = line.split(":")
                    if (p.length < 3 || p[1] !== "connected") continue
                    if (p[0] === "wifi" || p[0] === "ethernet") { type = p[0]; name = p.slice(2).join(":"); break }
                }
                root.netType = type
                root.netName = name
            }
        }
    }

    // Wi-Fi radio switch (nmcli), for the quick settings toggle.
    property bool wifiEnabled: true
    Process {
        id: radioProc
        command: ["nmcli", "radio", "wifi"]
        stdout: StdioCollector { onStreamFinished: root.wifiEnabled = text.trim() === "enabled" }
    }
    Process {
        id: radioSet
        onExited: { radioProc.running = true; netProc.running = true }
    }
    function setWifi(on) {
        wifiEnabled = on
        radioSet.command = ["nmcli", "radio", "wifi", on ? "on" : "off"]
        radioSet.running = true
    }

    property real uptimeSec: 0
    Process {
        id: uptimeProc
        command: ["cat", "/proc/uptime"]
        stdout: StdioCollector { onStreamFinished: root.uptimeSec = parseFloat(text) || 0 }
    }
    function refreshUptime() {
        uptimeProc.running = true
    }

    // Something that acts on idle (blanks, locks or suspends after a
    // while). Without one, Caffeine has nothing to hold off.
    property bool idleDaemon: false
    Process {
        id: idleProc
        command: ["sh", "-c", "pgrep -x 'swayidle|hypridle|xidlehook|wayidle|sway-audio-idle-inhibit|stasis' >/dev/null && echo 1 || echo 0"]
        stdout: SplitParser { onRead: data => root.idleDaemon = data.trim() === "1" }
    }

    Process {
        id: recProc
        command: ["sh", "-c", "pgrep -x 'obs|wf-recorder|gpu-screen-recorder|kooha|simplescreenrecorder' >/dev/null && echo 1 || echo 0"]
        stdout: SplitParser { onRead: data => root.recording = data.trim() === "1" }
    }

    Process {
        id: backlightProc
        command: ["sh", "-c", "ls /sys/class/backlight 2>/dev/null | head -n1"]
        stdout: StdioCollector { onStreamFinished: root.hasBacklight = text.trim() !== "" }
    }

    Process {
        id: batteryProc
        command: ["sh", "-c", 'b=$(ls -d /sys/class/power_supply/BAT* 2>/dev/null | head -n1); [ -n "$b" ] && echo "$(cat "$b/capacity" 2>/dev/null) $(cat "$b/status" 2>/dev/null)"']
        stdout: StdioCollector {
            onStreamFinished: {
                const t = text.trim()
                root.hasBattery = t !== ""
                if (!root.hasBattery) return
                const [pct, status] = t.split(" ")
                root.batteryPct = parseInt(pct) || 0
                root.charging = status === "Charging" || status === "Full"
            }
        }
    }

    // Busiest processes for the system popup. Polled only while something
    // sets processWatch (the popup, while open): two /proc snapshots 2 s
    // apart, read with shell builtins, so it needs no ps/top.
    property bool processWatch: false
    property int processCount: 5
    property var processes: []
    property var _procSnapshot: null
    onProcessWatchChanged: { _procSnapshot = null; processes = [] }
    Process {
        id: procPoll
        command: ["sh", "-c", `read -r _ a b c d e f g h _ < /proc/stat; echo "total $((a+b+c+d+e+f+g+h))"
echo "page $(getconf PAGESIZE 2>/dev/null || echo 4096)"
for p in /proc/[0-9]*; do read -r l < "$p/stat" 2>/dev/null && echo "$l"; done`]
        stdout: StdioCollector {
            onStreamFinished: {
                const next = Stat.parseSnapshot(text)
                root.processes = Stat.topProcesses(root._procSnapshot, next, root.processCount)
                root._procSnapshot = next
            }
        }
    }
    Timer {
        running: root.processWatch
        interval: 2000; repeat: true; triggeredOnStart: true
        onTriggered: if (!procPoll.running) procPoll.running = true
    }

    // The user's system monitor (empty command: first one installed).
    function openMonitor(command, inTerminal) {
        Quickshell.execDetached(Stat.monitorCommand(Quickshell.shellPath("scripts/terminal"), command, inTerminal))
    }

    function refreshFast() {
        if (!statsProc.running) statsProc.running = true
    }

    function refresh() {
        refreshFast()
        netProc.running = true
        recProc.running = true
    }

    // 5 s, not 3: each tick starts one short-lived shell (CPU, memory and the
    // hwmon temperature walk). 3 s was a flat 1 spawn/s forever.
    Timer { interval: 5000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.refreshFast() }
    Timer {
        interval: 10000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: { netProc.running = true; recProc.running = true; radioProc.running = true; idleProc.running = true; batteryProc.running = true }
    }

    // QML timers pause during suspend; a big wall-clock jump means we just
    // woke up, so refresh everything at once.
    Timer {
        property double last: Date.now()
        interval: 30000; running: true; repeat: true
        onTriggered: {
            const now = Date.now()
            if (now - last > interval * 3) root.refresh()
            last = now
        }
    }

    Component.onCompleted: backlightProc.running = true
}
