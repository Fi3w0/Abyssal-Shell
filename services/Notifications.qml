pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import "../components/NotificationTargets.js" as NotificationTargets

// Notification daemon. Every notification goes into `history` (the
// notification centre) and, unless Do Not Disturb is on, out as a toast on
// the monitor you are working on. Real notifications stay tracked, so the
// centre can run their actions and dismissing one also closes it for the
// sending app; one the app withdraws leaves the history.
Singleton {
    id: root

    property bool dnd: false
    property int  toastDuration: 4200
    property int  maxToasts: 5
    property string osdPosition: "bottom"
    property var configuredDnd: undefined
    FileView {
        path: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/abyssal/notifications.json"
        blockLoading: true; watchChanges: true; printErrors: false
        onFileChanged: { reload(); text(); }
        Component.onCompleted: text()
        onLoaded: {
            try {
                const c = JSON.parse(text())
                root.osdPosition = ["top", "bottom", "left", "right"].includes(c.osdPosition) ? c.osdPosition : "bottom"
                if (typeof c.toastDuration === "number") root.toastDuration = Math.round(Math.max(1000, Math.min(30000, c.toastDuration)))
                if (typeof c.maxToasts === "number") root.maxToasts = Math.round(Math.max(1, Math.min(10, c.maxToasts)))
                if (typeof c.dnd === "boolean" && root.configuredDnd !== c.dnd) root.dnd = c.dnd
                root.configuredDnd = c.dnd
            } catch (e) {}
        }
    }
    property var  history: []
    // Arrived since the centre was last opened.
    property int  unread: 0

    signal toast(var item)

    // Keep attached files out of the icon-theme provider: it can return
    // a tiny icon pixmap when a large screenshot preview is requested.
    function imageFor(n) {
        if (!n) return ""
        const hints = n.hints || {}
        const path = hints["image-path"] || hints.image_path || ""
        if (typeof path === "string") {
            if (path.startsWith("file:")) return path
            if (path.startsWith("/")) return "file://" + path.split("/").map(encodeURIComponent).join("/")
        }
        return n.image ? String(n.image) : ""
    }

    // Explicit source hints are targets for a user click, never arrival-time focus.
    function targetFor(n) {
        return n ? NotificationTargets.resolve(n.hints, n.desktopEntry, Tide.windows) : null
    }

    function urgencyFor(n) {
        if (!n) return "normal"
        const u = n.urgency
        if (u === NotificationUrgency.Critical || u === 2 || u === "critical") return "critical"
        if (u === NotificationUrgency.Low || u === 0 || u === "low") return "low"
        return "normal"
    }

    // `quiet`: into the history only, no toast and no unread dot (the ones
    // the server hands back after a shell reload, like Plasma does).
    // `onClick`: for the shell's own notifications, run when it is clicked.
    function push(app, title, body, appIcon, notification, quiet, onClick) {
        const n = notification || null
        const item = {
            nid: Date.now() + Math.random(),
            app: app || "Abyssal",
            title: title || "",
            body: body || "",
            icon: appIcon || "",
            urgency: urgencyFor(n),
            ts: Date.now(),
            time: Qt.formatDateTime(new Date(), "hh:mm"),
            notification: n,
            onClick: onClick || null,
            target: root.targetFor(n),
            // A picture the app attached (screenshot, cover art), and the
            // server's id for the notification (survives a shell reload).
            image: imageFor(n),
            id: n ? n.id : 0,
            hasDefault: typeof onClick === "function" || root.targetFor(n) !== null || !!(n && n.actions.some(a => a.identifier === "default")),
            actions: n ? n.actions.filter(a => a.identifier !== "default").map(a => ({ id: a.identifier, text: a.text })) : []
        }
        // Back after a shell reload: take the place of the copy restored
        // from disk instead of showing it twice.
        const next = history.filter(i => !(i.restored && n && i.id === n.id && i.title === item.title))
        next.unshift(item)
        while (next.length > 50) drop(next.pop().nid, true)
        history = next
        if (n) n.closed.connect(() => root.drop(item.nid, false))
        if (quiet) return
        unread++
        if (!dnd) toast(item)
    }

    // Runs an action ("default" = the notification itself was clicked),
    // then removes it.
    function invoke(nid, id) {
        const item = history.find(i => i.nid === nid)
        if (item && id === "default" && item.onClick) item.onClick()
        else if (item && item.notification) {
            const action = item.notification.actions.find(a => a.identifier === id)
            if (action) action.invoke()
            else if (id === "default" && item.target) Tide.action(item.target)
        }
        remove(nid)
    }

    // Removes from the history and tells the app it was dismissed.
    function remove(nid) {
        drop(nid, true)
    }

    function clear() {
        for (const item of history.slice()) drop(item.nid, true)
    }

    function markRead() {
        unread = 0
    }

    function drop(nid, dismiss) {
        const item = history.find(i => i.nid === nid)
        if (!item) return
        const n = item.notification
        item.notification = null
        history = history.filter(i => i.nid !== nid)
        if (dismiss && n) n.dismiss()
    }

    NotificationServer {
        keepOnReload: true
        bodySupported: true
        imageSupported: true
        actionsSupported: true
        onNotification: n => {
            n.tracked = true
            root.push(n.appName, n.summary, n.body, n.appIcon, n, n.lastGeneration)
        }
    }

    // ── Kept across restarts ────────────────────────────────────────────
    // The history is saved (text, app, icon, file images; not the live
    // notification, so restored ones have no buttons) and comes back marked
    // read. Notifications older than a week are not kept.
    onHistoryChanged: saveTimer.restart()
    Timer {
        id: saveTimer
        interval: 1000
        onTriggered: {
            const keep = root.history.filter(i => Date.now() - i.ts < 7 * 86400000).slice(0, 50).map(i => ({
                id: i.id, app: i.app, title: i.title, body: i.body, icon: i.icon, ts: i.ts, time: i.time,
                image: /^(\/|file:)/.test(i.image) ? i.image : ""
            }))
            saved.setText(JSON.stringify(keep))
        }
    }
    FileView {
        id: saved
        path: Quickshell.statePath("notifications.json")
        printErrors: false
        blockLoading: true
    }
    Component.onCompleted: {
        let list = []
        try { list = JSON.parse(saved.text() || "[]") } catch (e) {}
        if (!Array.isArray(list)) return
        const restored = list.filter(i => i && Date.now() - i.ts < 7 * 86400000).map(i => Object.assign({
            nid: i.ts + Math.random(), notification: null, onClick: null, hasDefault: false, actions: [], restored: true
        }, i))
        // Live ones the server handed back already sit in front.
        root.history = root.history.concat(restored.filter(r => !root.history.some(h => h.id === r.id && r.id && h.title === r.title)))
    }

    // qs -c abyssal ipc call notify send "App" "Title" "Body"
    IpcHandler {
        target: "notify"
        function send(app: string, title: string, body: string): void {
            root.push(app, title, body, "", null)
        }
        function dnd(on: bool): void {
            root.dnd = on
        }
    }
}
