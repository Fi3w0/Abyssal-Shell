import QtQuick
import QtTest
import "../panels" as Panels
import "../widgets" as Widgets
import "../components"
import "../services"

Item {
    id: scene
    width: 1100; height: 740

    Rectangle {
        id: host
        x: 20; y: 20; width: 580; height: 620
        color: Theme.base
        Panels.UpdatesPanel {
            id: panel
            anchors { fill: parent; margins: 14 }
            active: true
        }
    }

    Widgets.Updates {
        id: badgeWidget
        x: 640; y: 30
        width: implicitWidth; height: 28
        ctx: ({ output: "DP-1", edge: "top", vertical: false, thickness: 36,
                options: { style: "badge", leftAction: "panel", middleAction: "check", rightAction: "sync", hoverCard: false } })
    }

    Widgets.Updates {
        id: dotWidget
        x: 720; y: 30
        width: implicitWidth; height: 28
        ctx: ({ output: "DP-1", edge: "top", vertical: false, thickness: 36,
                options: { style: "dot", hoverCard: false } })
    }

    ArchiveActionButton {
        id: iconBtn
        x: 640; y: 80
        icon: "refresh"
        iconSize: 14
        implicitWidth: 28; implicitHeight: 28
    }

    TestCase {
        name: "ApdatifierUpdates"
        when: windowShown

        function seedUpdates() {
            Updates.calls = []
            Shell.calls = []
            Updates.ignored = []
            UpdateConfig.viewMode = "compact"
            panel.sourceFilter = "all"
            panel.query = ""
            panel.expandedKey = ""
            Updates.sources = [
                { id: "portage", name: "Portage", count: 2, error: "", synced: 0, canSync: true },
                { id: "flatpak", name: "Flatpak", count: 1, error: "", synced: 0, canSync: false },
                { id: "firmware", name: "Firmware", count: 1, error: "", synced: 0, canSync: false }
            ]
            Updates.updates = [
                { source: "portage", name: "sys-kernel/gentoo-sources", pkgId: "sys-kernel/gentoo-sources", old: "6.13.4", new: "6.13.8", repo: "gentoo", reason: "explicit", desc: "Gentoo kernel sources", important: true, icon: "cpu" },
                { source: "portage", name: "app-editors/neovim", pkgId: "app-editors/neovim", old: "0.10.4", new: "0.11.0", repo: "gentoo", reason: "explicit", desc: "Vim fork", important: false, icon: "terminal" },
                { source: "flatpak", name: "OBS Studio", pkgId: "com.obsproject.Studio", old: "31.0.1", new: "31.0.2", repo: "flathub", reason: "explicit", desc: "com.obsproject.Studio", important: false, icon: "package" },
                { source: "firmware", name: "UEFI dbx", pkgId: "dev-uefi-dbx", old: "371", new: "466", repo: "fwupd", reason: "explicit", desc: "Revocation database", important: true, icon: "shield" }
            ]
            Updates.count = Updates.updates.length
            Updates.important = 2
            wait(20)
        }

        function test_searchAndSourceFiltersNarrowRows() {
            seedUpdates()
            compare(panel.rows.length, 4)
            panel.sourceFilter = "flatpak"
            wait(10)
            compare(panel.rows.length, 1)
            compare(panel.rows[0].name, "OBS Studio")
            panel.sourceFilter = "important"
            wait(10)
            compare(panel.rows.length, 2)
            panel.sourceFilter = "all"
            panel.query = "neovim"
            wait(10)
            compare(panel.rows.length, 1)
            compare(panel.rows[0].pkgId, "app-editors/neovim")
        }

        function test_densityToggleUpdatesConfig() {
            seedUpdates()
            compare(panel.extended, false)
            const btn = findChild(panel, "densityToggle")
            verify(btn !== null)
            mouseClick(btn)
            wait(10)
            compare(UpdateConfig.viewMode, "extended")
            compare(panel.extended, true)
            mouseClick(btn)
            wait(10)
            compare(UpdateConfig.viewMode, "compact")
        }

        function test_widgetConfigurableClickActions() {
            seedUpdates()
            mouseClick(badgeWidget, badgeWidget.width / 2, badgeWidget.height / 2, Qt.LeftButton)
            mouseClick(badgeWidget, badgeWidget.width / 2, badgeWidget.height / 2, Qt.MiddleButton)
            mouseClick(badgeWidget, badgeWidget.width / 2, badgeWidget.height / 2, Qt.RightButton)
            wait(10)
            compare(Shell.calls.length, 1)
            compare(Shell.calls[0][1], "updates")
            compare(Updates.calls.length, 2)
            compare(Updates.calls[0][0], "check")
            compare(Updates.calls[1][0], "sync")
        }

        function test_iconCenteredInsideArchiveButtonAndDotWidget() {
            seedUpdates()
            // Verify ArchiveActionButton icon is mathematically centered.
            const btnRow = iconBtn.children.find(c => c.children && c.children.some(i => i.name === "refresh"))
            verify(btnRow !== undefined)
            const glyph = btnRow.children.find(i => i.name === "refresh")
            const c1 = glyph.mapToItem(iconBtn, glyph.width / 2, glyph.height / 2)
            fuzzyCompare(c1.x, iconBtn.width / 2, 0.5)
            fuzzyCompare(c1.y, iconBtn.height / 2, 0.5)

            // Verify dotWidget icon is centered inside the widget box.
            const iconHost = dotWidget.children.find(c => c.visible && c.children && c.children.some(i => i.name === "package"))
            verify(iconHost !== undefined)
            const pkgIcon = iconHost.children.find(i => i.name === "package")
            const c2 = pkgIcon.mapToItem(dotWidget, pkgIcon.width / 2, pkgIcon.height / 2)
            fuzzyCompare(c2.x, dotWidget.width / 2, 0.5)
            fuzzyCompare(c2.y, dotWidget.height / 2, 0.5)
        }
    }
}
