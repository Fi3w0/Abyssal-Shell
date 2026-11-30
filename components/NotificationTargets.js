.pragma library

function resolve(hints, desktopEntry, windows) {
    hints = hints || {}
    const id = String(hints["x-tidewm-window-id"] || "")
    if (/^[1-9][0-9]{0,19}$/.test(id)) return ["focus-window", id]
    const app = hints["x-tidewm-app-id"]
    if (typeof app === "string" && app.length > 0 && app.length <= 4096)
        return ["focus-app", app]
    const entry = String(desktopEntry || "").replace(/\.desktop$/, "")
    if (entry && (windows || []).some(w => w.app_id === entry))
        return ["focus-app", entry]
    return null
}
