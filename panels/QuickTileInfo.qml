import QtQuick
import Quickshell.Bluetooth
import Quickshell.Networking
import "../services"

// What each quick settings toggle tile shows and does, by item id.
QtObject {
    id: root

    required property var screen
    // A tile asks for its detail page ("wifi", "sound", ...).
    signal pageRequested(string page)

    function info(id) {
        switch (id) {
        case "wifi": {
            const on = Networking.wifiEnabled
            const net = SystemInfo.wifiNetwork
            return { icon: on ? "wifi" : "wifi-off", title: "Wi-Fi", on: on, accent: Theme.accent, page: "wifi",
                     detail: !on ? "Off" : net ? net.name : "Not connected",
                     action: () => Networking.wifiEnabled = !on }
        }
        case "bluetooth": {
            const a = Bluetooth.defaultAdapter
            const on = a !== null && a.enabled
            const n = a ? a.devices.values.filter(d => d.connected).length : 0
            return { icon: "bluetooth", title: "Bluetooth", on: on, accent: Theme.cyan, page: a ? "bluetooth" : "", available: a !== null,
                     detail: !a ? "No adapter" : !on ? "Off" : n ? n + " connected" : "On",
                     action: () => { if (a) a.enabled = !a.enabled } }
        }
        case "dnd":
            return { icon: Notifications.dnd ? "bell-off" : "bell", title: "Do not disturb", short: "Silence", on: Notifications.dnd,
                     accent: Theme.rose, detail: Notifications.dnd ? "Toasts hidden" : "Off",
                     action: () => Notifications.dnd = !Notifications.dnd }
        case "caffeine": {
            // Without anything that idles, the tile offers to set up
            // Abyssal's idle timer instead of doing nothing.
            const usable = Idle.configured || SystemInfo.idleDaemon
            return { icon: "coffee", title: "Caffeine", on: Shell.caffeine && usable, accent: Theme.warn,
                     available: usable, page: "idle", setup: !usable,
                     detail: !usable ? "Set up idle…" : Shell.caffeine ? "Staying awake" : "Off",
                     action: () => { if (usable) Shell.caffeine = !Shell.caffeine; else root.pageRequested("idle") } }
        }
        case "mic":
            return { icon: Audio.micMuted ? "mic-off" : "mic", title: "Microphone", short: "Mic", on: Audio.micMuted, accent: Theme.rose,
                     detail: Audio.micMuted ? "Muted" : "Live", action: () => Audio.toggleMicMute() }
        case "layout": {
            const k = Tide.keyboardLayout
            const i = k ? k.current_idx : 0
            return { glyph: k && k.codes ? String(k.codes[i]).toUpperCase() : "··", title: "Layout", on: false,
                     accent: Theme.accent, detail: k && k.names ? k.names[i] : "Keyboard",
                     action: () => Tide.cycleLayout(true) }
        }
        case "wallpaper":
            return { icon: "image", title: "Wallpaper", on: Appearance.fromWallpaper, accent: Theme.accent,
                     detail: Appearance.fromWallpaper ? "Theme follows it" : Themes.name(Themes.activeId),
                     action: () => Shell.toggleWallpaperPicker(root.screen.name) }
        case "usage": {
            const parts = (AiUsage.shown || []).slice(0, 3).map(p => {
                if (p.showBars && typeof p.primaryUsed === "number" && Number.isFinite(p.primaryUsed))
                    return (p.short || p.name) + " " + Math.round(p.primaryUsed) + "%"
                if (p.credits && p.credits.remaining !== undefined && p.credits.remaining !== null)
                    return (p.short || p.name) + " " + (p.credits.unit || "") + p.credits.remaining
                return ""
            }).filter(s => s)
            return { icon: "gauge", title: "AI usage", on: AiUsage.level(AiUsage.peak) > 0 || AiUsage.trouble, accent: AiUsage.level(AiUsage.peak) === 2 || AiUsage.trouble ? Theme.danger : Theme.warn,
                     page: "usage", available: AiUsage.activeCount > 0,
                     detail: parts.join(" · ") || (AiUsage.activeCount > 0 ? AiUsage.activeCount + " active" : "Add providers"),
                     action: () => root.pageRequested("usage") }
        }
        case "vpn": {
            const c = Vpn.preferred
            return { icon: Vpn.on ? "shield-check" : "shield", title: "VPN", on: Vpn.on, accent: Theme.success,
                     available: Vpn.available, page: "wifi",
                     detail: !Vpn.available ? "None set up" : Vpn.working ? "Switching…"
                           : Vpn.on ? Vpn.active.map(a => a.name).join(", ") : c ? c.name : "Off",
                     action: () => Vpn.toggleDefault() }
        }
        case "drives":
            return { icon: "usb", title: "Drives", on: Drives.count > 0, accent: Theme.accent, page: "drives",
                     available: Drives.count > 0,
                     detail: Drives.count ? (Drives.count === 1 ? Drives.drives[0].name : Drives.count + " connected") : "None connected",
                     action: () => root.pageRequested("drives") }
        case "updates":
            return { icon: "package", title: "Updates", on: Updates.count > 0, accent: Updates.important ? Theme.rose : Theme.accent,
                     page: "updates",
                     detail: Updates.checking ? "Checking…" : Updates.count ? Updates.count + " pending" : "Up to date",
                     action: () => root.pageRequested("updates") }
        case "output":
            return { icon: /head(set|phone)/i.test(Audio.sinkName) ? "headphones" : "speaker", title: "Output",
                     on: false, accent: Theme.accent, page: "sound",
                     detail: Audio.sink ? (Audio.sink.nickname || Audio.sinkName) : "None",
                     action: () => root.pageRequested("sound") }
        }
        return { icon: "square", title: id, detail: "", on: false, accent: Theme.accent }
    }
}
