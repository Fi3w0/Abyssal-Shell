import QtQuick
import "../services"

// The quick settings grid's contents: which items exist, which are shown,
// where each one packs, and the edits (move, resize, add, remove) that
// save back to PanelLayout.quickMenu.
QtObject {
    id: root

    required property QuickTileInfo tiles
    property bool editing: false

    readonly property var catalog: ({
        header:    { label: "Header",          icon: "user",        sizes: [[4, 1]] },
        wifi:      { label: "Wi-Fi",           icon: "wifi",        sizes: [[2, 1], [1, 1]] },
        bluetooth: { label: "Bluetooth",       icon: "bluetooth",   sizes: [[2, 1], [1, 1]] },
        dnd:       { label: "Do not disturb",  icon: "bell-off",    sizes: [[1, 1], [2, 1]] },
        caffeine:  { label: "Caffeine",        icon: "coffee",      sizes: [[1, 1], [2, 1]] },
        mic:       { label: "Mic mute",        icon: "mic",         sizes: [[1, 1], [2, 1]] },
        layout:    { label: "Keyboard layout", icon: "keyboard",    sizes: [[1, 1], [2, 1]] },
        output:    { label: "Output device",   icon: "speaker",     sizes: [[2, 1], [1, 1]] },
        volume:    { label: "Volume",          icon: "volume-high", sizes: [[4, 1], [2, 1]] },
        micvolume: { label: "Mic volume",      icon: "mic",         sizes: [[4, 1], [2, 1]] },
        media:     { label: "Media player",    icon: "play",        sizes: [[4, 2], [2, 2]] },
        wallpaper: { label: "Wallpaper",       icon: "image",       sizes: [[2, 1], [1, 1]] },
        updates:   { label: "Updates",         icon: "package",     sizes: [[2, 1], [1, 1]] },
        drives:    { label: "Drives",          icon: "usb",         sizes: [[2, 1], [1, 1]] },
        vpn:       { label: "VPN",             icon: "shield",      sizes: [[2, 1], [1, 1]] },
        usage:     { label: "AI usage",        icon: "gauge",       sizes: [[2, 1], [1, 1]] }
    })
    // Ids this version doesn't know (an older or newer file) are skipped;
    // unavailable tiles too when hidden (never while editing).
    readonly property var allItems: PanelLayout.quickMenu.filter(i => catalog[i.id])
    readonly property var items: editing || !PanelLayout.quickMenuHideUnavailable ? allItems
        : allItems.filter(i => root.tiles.info(i.id).available !== false)
    readonly property var unused: Object.keys(catalog).filter(id => !allItems.some(i => i.id === id))

    // ── Editing ─────────────────────────────────────────────────────────
    function removeAt(i) {
        const list = items.slice()
        list.splice(i, 1)
        PanelLayout.setQuickMenu(list)
    }
    function cycleSize(i) {
        const list = items.map(x => Object.assign({}, x))
        const sizes = catalog[list[i].id].sizes
        const k = sizes.findIndex(s => s[0] === list[i].w && s[1] === list[i].h)
        const next = sizes[(k + 1) % sizes.length]
        list[i].w = next[0]
        list[i].h = next[1]
        PanelLayout.setQuickMenu(list)
    }
    function add(id) {
        const s = catalog[id].sizes[0]
        PanelLayout.setQuickMenu(items.concat([{ id: id, w: s[0], h: s[1] }]))
    }
    function moveItem(from, to) {
        if (from < 0 || to < 0 || from === to) return
        const list = items.slice()
        const moved = list.splice(from, 1)[0]
        list.splice(to, 0, moved)
        PanelLayout.setQuickMenu(list)
    }

    // While dragging, the other items reflow as if the dragged one were
    // already at `dragTo` (its index once removed and reinserted).
    property int dragFrom: -1
    property int dragTo: -1
    readonly property var order: {
        const o = items.map((_, i) => i)
        if (dragFrom < 0 || dragTo < 0) return o
        o.splice(dragFrom, 1)
        o.splice(dragTo, 0, dragFrom)
        return o
    }
    // Dense packing: each item takes the first free spot that fits it.
    readonly property var packed: {
        const taken = []
        const pos = []
        let rows = 0
        const fits = (r, c, w, h) => {
            if (c + w > 4) return false
            for (let y = r; y < r + h; y++)
                for (let x = c; x < c + w; x++)
                    if (taken[y] && taken[y][x]) return false
            return true
        }
        for (const i of order) {
            const w = Math.min(4, items[i].w), h = items[i].h
            let done = false
            for (let r = 0; !done; r++) {
                for (let c = 0; c <= 4 - w && !done; c++) {
                    if (!fits(r, c, w, h)) continue
                    for (let y = r; y < r + h; y++) {
                        taken[y] = taken[y] || []
                        for (let x = c; x < c + w; x++) taken[y][x] = true
                    }
                    pos[i] = { c: c, r: r, w: w, h: h }
                    rows = Math.max(rows, r + h)
                    done = true
                }
            }
        }
        return { pos: pos, rows: rows }
    }
}
