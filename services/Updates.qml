pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Pending package updates from scripts/updates (Portage, pacman + AUR,
// DNF, APT, XBPS, Flatpak: whichever this system has). Checks a minute
// and a half after start, then every hour, skipping while the system is
// busy (a game, a package manager, high load); again a minute after a
// package manager's log stops changing, and when an upgrade terminal
// closes. The last result is kept, so a restart shows it at once. A toast
// tells about each new batch once.
Singleton {
    id: root

    property var result: ({ sources: [], updates: [], news: 0, unchecked: true })
    property bool checking: false
    property string busy: ""
    property string checkingConfig: ""
    readonly property var updates: result.updates || []
    readonly property var sources: result.sources || []
    readonly property var ignored: UpdateConfig.ignore.length ? UpdateConfig.ignore : (result.ignored || [])
    readonly property int count: updates.length
    readonly property int important: updates.filter(u => u.important).length
    readonly property int news: result.news || 0
    readonly property bool canSync: sources.some(s => s.canSync)
    readonly property string errors: sources.filter(s => s.error).map(s => s.name + ": " + s.error).join("\n")
    readonly property real synced: Math.max(0, ...sources.map(s => s.synced || 0))

    function check(scheduled) {
        if (checker.running) return
        checkingConfig = JSON.stringify(UpdateConfig.sourcePolicy)
        checker.command = [Quickshell.shellPath("scripts/updates"), "check"].concat(scheduled ? ["--scheduled"] : [])
        checking = true
        checker.running = true
    }

    // Upgrades (all sources, or the given ids) / single package / syncs in a terminal.
    function upgrade(ids) {
        if (term.running) return
        term.command = [Quickshell.shellPath("scripts/terminal"), Quickshell.shellPath("scripts/updates"), "upgrade"].concat(ids || [])
        term.running = true
    }
    function upgradePackage(source, pkgId, repo) {
        if (term.running || !source || !pkgId) return
        const args = [Quickshell.shellPath("scripts/terminal"), Quickshell.shellPath("scripts/updates"), "upgrade-pkg", source, pkgId]
        if (repo) args.push(repo)
        term.command = args
        term.running = true
    }
    function ignorePackage(name) {
        if (!name) return
        UpdateConfig.ignorePackage(name)
        const nextUpdates = updates.filter(u => u.name !== name && u.pkgId !== name)
        const nextSources = sources.map(s => Object.assign({}, s, { count: nextUpdates.filter(u => u.source === s.id).length }))
        result = Object.assign({}, result, { updates: nextUpdates, sources: nextSources, ignored: UpdateConfig.ignore })
        cache.setText(JSON.stringify(result))
    }
    function unignorePackage(name) {
        if (!name) return
        UpdateConfig.unignorePackage(name)
        check(false)
    }
    function sync() {
        if (term.running) return
        term.command = [Quickshell.shellPath("scripts/terminal"), Quickshell.shellPath("scripts/updates"), "sync"]
        term.running = true
    }
    function manage() {
        if (term.running) return
        term.command = [Quickshell.shellPath("scripts/terminal"), Quickshell.shellPath("scripts/updates"), "manage"]
        term.running = true
    }
    function openNews() {
        if (news <= 0) return
        Quickshell.execDetached([Quickshell.shellPath("scripts/terminal"), "sh", "-c", "eselect news read new | ${PAGER:-less}"])
    }
    readonly property bool upgrading: term.running

    Process {
        id: checker
        stdout: StdioCollector {
            onStreamFinished: {
                root.checking = false
                if (root.checkingConfig !== JSON.stringify(UpdateConfig.sourcePolicy)) {
                    if (UpdateConfig.automatic) settingsDelay.restart()
                    return
                }
                let r
                try { r = JSON.parse(text) } catch (e) { return }
                if (r.busy) {
                    root.busy = r.busy
                    if (UpdateConfig.automatic) retry.restart()
                    return
                }
                root.busy = ""
                root.result = r
                cache.setText(JSON.stringify(r))
                root.announce()
            }
        }
        onExited: checking = false
    }
    Process {
        id: term
        onExited: root.check(false)
    }

    // ── Kept across restarts ────────────────────────────────────────────
    FileView {
        id: cache
        path: Quickshell.statePath("updates.json")
        printErrors: false
        onLoaded: {
            try {
                const saved = JSON.parse(text())
                if (saved.policy && Object.keys(UpdateConfig.sourcePolicy).every(k =>
                    JSON.stringify(saved.policy[k]) === JSON.stringify(UpdateConfig.sourcePolicy[k]))) root.result = saved
            } catch (e) {}
        }
    }
    // What the last toast was about: "source name version" per update.
    property var told: []
    FileView {
        id: toldFile
        path: Quickshell.statePath("updates-told.json")
        printErrors: false
        onLoaded: { try { root.told = JSON.parse(text()) } catch (e) {} }
    }
    function announce() {
        const keys = updates.map(u => u.source + " " + u.name + " " + u.new)
        const fresh = keys.filter(k => !told.includes(k))
        told = keys
        toldFile.setText(JSON.stringify(keys))
        if (!fresh.length) return
        const imp = updates.filter(u => u.important).map(u => u.name.replace(/^.*\//, ""))
        Notifications.push("Updates", count + (count === 1 ? " update available" : " updates available"),
            imp.length ? "Including " + imp.slice(0, 3).join(", ") + (imp.length > 3 ? "…" : "") : "", "package", null, false,
            function() {
                const out = Tide.focusedOutput !== "" ? Tide.focusedOutput : (Quickshell.screens[0]?.name ?? "")
                if (out) Shell.toggleDetail(out, "top", "updates", 400, 42)
            })
    }

    // ── When to check ───────────────────────────────────────────────────
    Timer { running: UpdateConfig.loaded && UpdateConfig.automatic && UpdateConfig.onStartup; interval: 90 * 1000; onTriggered: root.check(true) }
    Timer { running: UpdateConfig.loaded && UpdateConfig.automatic; repeat: true; interval: Math.max(1, UpdateConfig.intervalMinutes) * 60000; onTriggered: root.check(true) }
    Timer { id: retry; interval: 10 * 60 * 1000; onTriggered: root.check(true) }
    Timer { id: settingsDelay; interval: 1500; onTriggered: if (UpdateConfig.automatic) root.check(true) }
    Connections {
        target: UpdateConfig
        function onOptionsChanged() {
            retry.stop()
            afterLog.stop()
            root.result = ({ sources: [], updates: [], news: 0, unchecked: true })
            root.busy = ""
            cache.setText(JSON.stringify(root.result))
            if (UpdateConfig.automatic) settingsDelay.restart()
            else settingsDelay.stop()
        }
    }

    // A package manager wrote its log: check once it has been quiet a minute.
    Timer { id: afterLog; interval: 60 * 1000; onTriggered: root.check(false) }
    Instantiator {
        model: ["/var/log/emerge.log", "/var/log/pacman.log", "/var/log/dpkg.log", "/var/log/dnf.rpm.log", "/var/log/dnf5.log"]
        delegate: FileView {
            required property string modelData
            path: modelData
            preload: false
            watchChanges: true
            printErrors: false
            onFileChanged: if (UpdateConfig.automatic && UpdateConfig.afterTransactions) afterLog.restart()
        }
    }

    // qs -c abyssal ipc call updates check | upgrade | sync | pending
    IpcHandler {
        target: "updates"
        function check(): void { root.check(false) }
        function upgrade(): void { root.upgrade([]) }
        function sync(): void { root.sync() }
        function pending(): int { return root.count }
    }
}
