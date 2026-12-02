.pragma library

// Shared number formatting for the AI usage views.

function tokens(n) {
    n = Number(n || 0)
    if (n >= 1e9) return (n / 1e9).toFixed(2) + "B"
    if (n >= 1e6) return (n / 1e6).toFixed(n >= 1e8 ? 0 : 1) + "M"
    if (n >= 1e3) return (n / 1e3).toFixed(n >= 1e5 ? 0 : 1) + "K"
    return String(Math.round(n))
}

function money(usd, currency) {
    const v = Number(usd || 0)
    return (currency || "$") + (v >= 100 ? v.toFixed(0) : v.toFixed(2))
}

function span(sec) {
    sec = Math.max(0, Math.round(sec))
    const d = Math.floor(sec / 86400), h = Math.floor((sec % 86400) / 3600), m = Math.floor((sec % 3600) / 60)
    return d ? d + "d " + h + "h" : h ? h + "h " + m + "m" : m + "m"
}

function windowLabel(id) {
    return id === "today" ? "24h" : id === "30d" ? "30d" : "7d"
}

// Short tag shown next to a provider's name.
function billingTag(billing) {
    return { subscription: "SUB", plan: "PLAN", api: "API", local: "LOCAL", status: "STATUS" }[billing] || ""
}

function isNum(v) {
    return typeof v === "number" && isFinite(v)
}

// A provider's list field as an array. Lists reaching a delegate through
// modelData are Qt sequence wrappers, which fail Array.isArray, so test length.
function list(v) {
    return v && typeof v !== "string" && typeof v.length === "number" ? Array.prototype.slice.call(v) : []
}
