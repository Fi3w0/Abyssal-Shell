.pragma library

// Shared readings for the merged "system" widget and its popup. Services are
// passed in (a .pragma library cannot import QML singletons), which also lets
// tests feed plain objects.

var ids = ["ram", "cpu", "gpu", "cpu-temp", "gpu-temp", "battery"]
var names = { "ram": "Memory", "cpu": "CPU", "gpu": "GPU", "cpu-temp": "CPU temp", "gpu-temp": "GPU temp", "battery": "Battery" }
var styles = [["text", "Value"], ["bar", "Meter"], ["icon", "Icon"]]
var defaultStats = [{ id: "ram", style: "text" }, { id: "cpu", style: "text" }, { id: "gpu", style: "text" }, { id: "battery", style: "text" }]

// The saved list, cleaned: known ids only, no duplicates, a valid style.
function normalize(list) {
    if (!Array.isArray(list)) return defaultStats.slice()
    var seen = {}, out = []
    for (var i = 0; i < list.length; i++) {
        var s = list[i]
        var id = typeof s === "string" ? s : s && s.id
        if (ids.indexOf(id) < 0 || seen[id]) continue
        seen[id] = true
        var style = s && s.style
        out.push({ id: id, style: style === "bar" || style === "icon" ? style : "text" })
    }
    return out
}

function temp(c, unit) {
    return Math.round(unit === "f" ? c * 9 / 5 + 32 : c) + (unit === "f" ? "°F" : "°C")
}

// { available, icon, value, detail, frac (0..1), level: "" | "warn" | "danger" | "ok" }
function info(id, sys, gpu, opts) {
    opts = opts || {}
    var n = function (v) { return typeof v === "number" && isFinite(v) }
    if (id === "ram") {
        var total = sys.ramTotalMb || 1, used = sys.ramUsedMb || 0
        var f = used / total
        var gib = function (mb) { return (mb / 1024).toFixed(1) }
        return { available: total > 1, icon: "memory", frac: f, level: f >= 0.9 ? "warn" : "",
                 value: opts.ramFormat === "percent" ? Math.round(f * 100) + "%"
                      : gib(used) + (opts.ramFormat === "total" ? "/" + gib(total) : "") + "G",
                 detail: gib(used) + " / " + gib(total) + " GiB" }
    }
    if (id === "cpu") {
        var p = sys.cpuPct || 0
        return { available: true, icon: "cpu", frac: p / 100, level: p >= 90 ? "warn" : "", value: p + "%", detail: p + "%" }
    }
    if (id === "cpu-temp") {
        var t = sys.cpuTemp || 0
        return { available: t > 0, icon: "thermometer", frac: Math.min(1, t / 100), level: t >= 80 ? "warn" : "",
                 value: temp(t, opts.unit), detail: temp(t, opts.unit) }
    }
    if (id === "gpu" || id === "gpu-temp") {
        var isTemp = id === "gpu-temp"
        var r = gpu ? (isTemp ? gpu.temperature : gpu.usage) : null
        var ok = n(r)
        var v = !ok ? "—" : isTemp ? temp(r, opts.unit) : Math.round(r) + "%"
        return { available: !!gpu, icon: isTemp ? "thermometer" : "gpu", frac: ok ? Math.min(1, r / 100) : 0,
                 level: ok && r >= (isTemp ? 80 : 90) ? "warn" : "", value: v,
                 detail: gpu && !isTemp ? v + "  " + (gpu.name || "") : v }
    }
    if (id === "battery") {
        var b = sys.batteryPct || 0
        return { available: !!sys.hasBattery, frac: b / 100,
                 icon: sys.charging ? "battery-charging" : b <= 20 ? "battery-low" : "battery",
                 level: sys.charging ? "ok" : b <= 20 ? "danger" : "", value: b + "%",
                 detail: b + "%" + (sys.charging ? " charging" : "") }
    }
    return { available: false, icon: "square", frac: 0, level: "", value: "", detail: "" }
}

// The system monitor to open, as argv. Empty command: first one installed.
function monitorCommand(terminalScript, command, inTerminal) {
    var cmd = (command || "").trim()
    if (cmd === "")
        return [terminalScript, "sh", "-c", "for m in btop htop btm gtop top; do command -v \"$m\" >/dev/null 2>&1 && exec \"$m\"; done; echo 'No system monitor found'; read _"]
    return inTerminal === false ? ["sh", "-c", cmd] : [terminalScript, "sh", "-c", cmd]
}

// Busiest processes from two /proc snapshots. A snapshot is
// { total: <all-CPU jiffies>, page: <bytes>, procs: { pid: { name, ticks, rss } } }.
function topProcesses(prev, cur, count) {
    if (!cur) return []
    var dt = prev ? cur.total - prev.total : 0
    var out = []
    for (var pid in cur.procs) {
        var p = cur.procs[pid]
        var before = prev && prev.procs[pid]
        var cpu = dt > 0 && before ? Math.max(0, (p.ticks - before.ticks) / dt * 100) : 0
        out.push({ pid: Number(pid), name: p.name, cpu: cpu, rssMb: p.rss * cur.page / 1048576 })
    }
    out.sort(function (a, b) { return b.cpu - a.cpu || b.rssMb - a.rssMb })
    return out.slice(0, count || 5)
}

// Parses the poll script output: "total N", "page N", then raw /proc/PID/stat lines.
function parseSnapshot(text) {
    var snap = { total: 0, page: 4096, procs: {} }
    var lines = text.split("\n")
    for (var i = 0; i < lines.length; i++) {
        var l = lines[i]
        if (l.indexOf("total ") === 0) { snap.total = Number(l.slice(6)) || 0; continue }
        if (l.indexOf("page ") === 0) { snap.page = Number(l.slice(5)) || 4096; continue }
        // pid (comm) state ...: comm may hold spaces and parentheses.
        var open = l.indexOf("("), close = l.lastIndexOf(")")
        if (open < 0 || close < open) continue
        var f = l.slice(close + 2).split(" ")
        // f[0] is field 3 (state): utime 14, stime 15, rss 24.
        var ticks = Number(f[11]) + Number(f[12]), rss = Number(f[21])
        if (!isFinite(ticks) || !isFinite(rss)) continue
        snap.procs[l.slice(0, open).trim()] = { name: l.slice(open + 1, close), ticks: ticks, rss: rss }
    }
    return snap
}
