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
    // First connected wired or Wi-Fi device, from NetworkManager through
    // Quickshell.Networking (event driven, no nmcli polling). Without
    // NetworkManager there are no devices and this reads as offline.
    readonly property var _netDevice: {
        const devs = Networking.devices.values
        return devs.find(d => d.type === DeviceType.Wired && d.connected)
            ?? devs.find(d => d.type === DeviceType.Wifi && d.connected) ?? null
    }
    readonly property string netType: !_netDevice ? "" : _netDevice.type === DeviceType.Wifi ? "wifi" : "ethernet"
    readonly property string netName: !_netDevice ? ""
        : _netDevice.type === DeviceType.Wifi ? (wifiNetwork?.name ?? "") : (_netDevice.network?.name ?? "")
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
    // hwmon for the CPU temperature. Every other tick ($1 = 1) it also reads
    // the battery and scans /proc/*/comm for idle daemons and recorders
    // (comm is cut to 15 characters, hence the truncated names). Keeps the
    // whole service at one spawn per 5 s.
    property bool _slowTick: true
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
[ -n "$t" ] && echo "temp:$t"
[ "$1" = 1 ] || exit 0
bat=""
for b in /sys/class/power_supply/BAT*; do
    [ -d "$b" ] || continue
    cap=""; st=""
    read -r cap < "$b/capacity" 2>/dev/null
    read -r st < "$b/status" 2>/dev/null
    bat="$cap $st"; break
done
echo "bat:$bat"
idle=0; rec=0
for c in /proc/[0-9]*/comm; do
    read -r n < "$c" 2>/dev/null || continue
    case "$n" in
        swayidle|hypridle|xidlehook|wayidle|sway-audio-idle|stasis) idle=1 ;;
        obs|wf-recorder|gpu-screen-reco|kooha|simplescreenrec) rec=1 ;;
    esac
done
echo "idle:$idle"; echo "rec:$rec"`, "sh", root._slowTick ? "1" : "0"]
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
        } else if (line.startsWith("bat:")) {
            const t = line.slice(4).trim()
            root.hasBattery = t !== ""
            if (!root.hasBattery) return
            const [pct, status] = t.split(" ")
            root.batteryPct = parseInt(pct) || 0
            root.charging = status === "Charging" || status === "Full"
        } else if (line.startsWith("idle:")) {
            root.idleDaemon = line === "idle:1"
        } else if (line.startsWith("rec:")) {
            root.recording = line === "rec:1"
        }
    }

    // Wi-Fi radio switch, for the quick settings toggle.
    readonly property bool wifiEnabled: Networking.wifiEnabled
    function setWifi(on) {
        Networking.wifiEnabled = on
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
    // while). Without one, Caffeine has nothing to hold off. Set by statsProc.
    property bool idleDaemon: false

    Process {
        id: backlightProc
        command: ["sh", "-c", "ls /sys/class/backlight 2>/dev/null | head -n1"]
        stdout: StdioCollector { onStreamFinished: root.hasBacklight = text.trim() !== "" }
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

    function refreshFast(slow) {
        if (statsProc.running) return
        root._slowTick = slow === true
        statsProc.running = true
    }

    function refresh() {
        refreshFast(true)
    }

    // 5 s, not 3: each tick starts one short-lived shell (CPU, memory and the
    // hwmon temperature walk). 3 s was a flat 1 spawn/s forever. Battery,
    // idle daemons and recorders ride along every second tick (10 s).
    Timer {
        property int tick: 0
        interval: 5000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: root.refreshFast(tick++ % 2 === 0)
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
