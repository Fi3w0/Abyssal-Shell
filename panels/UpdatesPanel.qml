import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import "../components"
import "../services"

// Apdatifier-classic updates panel styled to match Abyssal Settings (Drowned
// Archive): ocean backdrop, corner brackets, JetBrains Mono aligned columns,
// search + source filter tabs, density toggle, per-package drawer and split
// per-source upgrade menu. Every colour comes from Theme tokens.
ColumnLayout {
    id: root

    property bool showBack: false
    property bool active: false
    signal back()

    spacing: 10

    property string sourceFilter: "all" // all | important | explicit | <source id>
    property string query: ""
    property string sortKey: "priority" // priority | name | repo
    property bool sortAsc: true
    property string expandedKey: ""
    property bool showIgnored: false
    property bool sourceMenuOpen: false

    readonly property bool extended: UpdateConfig.viewMode === "extended"
    readonly property bool hasReasons: Updates.updates.some(u => u.reason)
    readonly property int explicitCount: Updates.updates.filter(u => u.reason === "explicit").length
    readonly property var sourceErrors: Updates.sources.filter(s => s.error && s.error !== "")
    readonly property var upgradeableSources: Updates.sources.filter(s => s.count > 0)

    readonly property var rows: {
        const q = query.trim().toLowerCase()
        const list = Updates.updates.filter(u => {
            if (sourceFilter === "important" && !u.important) return false
            else if (sourceFilter === "explicit" && u.reason !== "explicit") return false
            else if (!["all", "important", "explicit"].includes(sourceFilter) && u.source !== sourceFilter) return false
            if (!q) return true
            return (u.name || "").toLowerCase().includes(q)
                || (u.pkgId || "").toLowerCase().includes(q)
                || (u.repo || "").toLowerCase().includes(q)
                || (u.desc || "").toLowerCase().includes(q)
                || (u.source || "").toLowerCase().includes(q)
        })
        const dir = sortAsc ? 1 : -1
        list.sort((a, b) => {
            if (sortKey === "name") return dir * (a.name || "").localeCompare(b.name || "")
            if (sortKey === "repo") return dir * ((a.repo || a.source || "").localeCompare(b.repo || b.source || "") || (a.name || "").localeCompare(b.name || ""))
            const prio = (b.important - a.important)
                || ((a.reason === "dependency") - (b.reason === "dependency"))
                || (a.name || "").localeCompare(b.name || "")
            return dir * prio
        })
        return list
    }

    property real now: Date.now()
    Timer { running: root.active; interval: 60000; repeat: true; triggeredOnStart: true; onTriggered: root.now = Date.now() }
    onActiveChanged: if (!active) sourceMenuOpen = false

    function ago(sec) {
        if (!sec) return ""
        const m = Math.max(0, Math.floor((now / 1000 - sec) / 60))
        return m < 1 ? qsTr("just now") : m < 60 ? qsTr("%1m ago").arg(m) : m < 48 * 60 ? qsTr("%1h ago").arg(Math.floor(m / 60)) : qsTr("%1d ago").arg(Math.floor(m / 1440))
    }

    function toggleSort(key) {
        if (sortKey === key) sortAsc = !sortAsc
        else { sortKey = key; sortAsc = true }
    }

    function rowKey(u) {
        return (u.source || "") + ":" + (u.pkgId || u.name || "")
    }

    // "/" focuses the package filter; Escape clears query before closing popup.
    Keys.onPressed: event => {
        if (event.text === "/" && !searchField.activeFocus) {
            searchField.forceActiveFocus()
            event.accepted = true
        } else if (event.key === Qt.Key_Escape && (query !== "" || sourceMenuOpen || showIgnored)) {
            if (sourceMenuOpen) sourceMenuOpen = false
            else if (showIgnored) showIgnored = false
            else query = ""
            event.accepted = true
        }
    }

    // ── Header Bar ──────────────────────────────────────────────────────
    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        ArchiveActionButton {
            visible: root.showBack
            icon: "chevron-left"
            iconSize: 14
            implicitWidth: 28
            implicitHeight: 28
            onClicked: root.back()
        }

        Item {
            Layout.preferredWidth: 20
            Layout.preferredHeight: 20
            Layout.alignment: Qt.AlignVCenter
            Icon { anchors.centerIn: parent; name: "package"; size: 17; color: Theme.accent }
        }

        Text {
            text: qsTr("UPDATES")
            color: Theme.text
            font { family: Theme.monoFont; pixelSize: 13; bold: true; letterSpacing: 1.4 }
        }

        Rectangle {
            visible: Updates.count > 0
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: Math.max(26, countBadge.implicitWidth + 12)
            implicitHeight: 20
            radius: 5
            color: Updates.important > 0 ? Theme.alpha(Theme.rose, 0.16) : Theme.accentSoft
            border.width: 1
            border.color: Updates.important > 0 ? Theme.alpha(Theme.rose, 0.42) : Theme.archiveGlowEdge
            Text {
                id: countBadge
                anchors.centerIn: parent
                text: Updates.count
                color: Updates.important > 0 ? Theme.rose : Theme.accent
                font { family: Theme.monoFont; pixelSize: 11; bold: true }
            }
        }

        Text {
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: Updates.checking ? qsTr("checking…")
                : Updates.busy ? qsTr("paused: %1").arg(Updates.busy)
                : Updates.result.unchecked ? qsTr("unchecked")
                : Updates.synced ? qsTr("synced %1").arg(root.ago(Updates.synced))
                : Updates.count === 0 ? qsTr("up to date") : ""
            color: Theme.overlay
            font { family: Theme.monoFont; pixelSize: 11 }
        }

        ArchiveActionButton {
            visible: Updates.news > 0
            text: qsTr("%1 NEWS").arg(Updates.news)
            textColor: Theme.warn
            edgeColor: Theme.warn
            implicitHeight: 26
            horizontalPadding: 9
            onClicked: Updates.openNews()
        }

        ArchiveActionButton {
            objectName: "densityToggle"
            icon: root.extended ? "list-extended" : "list-compact"
            iconSize: 14
            checked: root.extended
            implicitWidth: 28
            implicitHeight: 26
            Accessible.name: root.extended ? qsTr("Switch to compact table") : qsTr("Switch to extended rows")
            onClicked: UpdateConfig.set("viewMode", root.extended ? "compact" : "extended")
        }

        ArchiveActionButton {
            objectName: "refreshUpdates"
            icon: "refresh"
            iconSize: 14
            spinning: Updates.checking
            implicitWidth: 28
            implicitHeight: 26
            Accessible.name: qsTr("Check for updates")
            onClicked: Updates.check(false)
        }

        ArchiveActionButton {
            objectName: "openUpdateSettings"
            icon: "sliders"
            iconSize: 14
            implicitWidth: 28
            implicitHeight: 26
            Accessible.name: qsTr("Update settings")
            onClicked: Shell.openPage("update-settings")
        }
    }

    Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }

    // ── Search Bar ──────────────────────────────────────────────────────
    Rectangle {
        visible: Updates.count > 0
        Layout.fillWidth: true
        implicitHeight: 32
        radius: Theme.archiveRadius
        color: Theme.archiveDeep
        border.width: searchField.activeFocus ? 2 : 1
        border.color: searchField.activeFocus ? Theme.accent : Theme.hairline

        RowLayout {
            anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
            spacing: 6

            Item {
                Layout.preferredWidth: 18
                Layout.preferredHeight: 18
                Layout.alignment: Qt.AlignVCenter
                Icon { anchors.centerIn: parent; name: "search"; size: 13; color: searchField.activeFocus ? Theme.accent : Theme.overlay }
            }

            TextInput {
                id: searchField
                objectName: "updatesSearch"
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                text: root.query
                onTextChanged: root.query = text
                color: Theme.text
                selectionColor: Theme.accentSoft
                selectedTextColor: Theme.text
                font { family: Theme.monoFont; pixelSize: 12 }
                clip: true

                Text {
                    visible: searchField.text === ""
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("Filter packages, repos or categories…")
                    color: Theme.overlay
                    font: searchField.font
                }
            }

            ArchiveActionButton {
                visible: root.query !== ""
                icon: "x"
                iconSize: 11
                implicitWidth: 20
                implicitHeight: 20
                Accessible.name: qsTr("Clear filter")
                onClicked: { root.query = ""; searchField.text = "" }
            }

            Rectangle {
                visible: root.query === "" && !searchField.activeFocus
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: 20
                implicitHeight: 18
                radius: 4
                color: Theme.alpha(Theme.text, 0.05)
                border.width: 1
                border.color: Theme.hairline
                Text {
                    anchors.centerIn: parent
                    text: "/"
                    color: Theme.overlay
                    font { family: Theme.monoFont; pixelSize: 10 }
                }
            }
        }
    }

    // ── Source & Priority Filter Tabs ───────────────────────────────────
    Flow {
        visible: Updates.count > 0
        Layout.fillWidth: true
        spacing: 6

        ArchiveActionButton {
            text: qsTr("ALL %1").arg(Updates.count)
            checked: root.sourceFilter === "all"
            implicitHeight: 25
            horizontalPadding: 9
            onClicked: root.sourceFilter = "all"
        }

        Repeater {
            model: Updates.sources.filter(s => s.count > 0)
            delegate: ArchiveActionButton {
                required property var modelData
                text: modelData.name + " " + modelData.count
                checked: root.sourceFilter === modelData.id
                implicitHeight: 25
                horizontalPadding: 9
                onClicked: root.sourceFilter = modelData.id
            }
        }

        ArchiveActionButton {
            visible: Updates.important > 0
            text: qsTr("Important %1").arg(Updates.important)
            checked: root.sourceFilter === "important"
            edgeColor: Theme.rose
            textColor: Theme.rose
            implicitHeight: 25
            horizontalPadding: 10
            onClicked: root.sourceFilter = "important"
        }

        ArchiveActionButton {
            visible: root.hasReasons && root.explicitCount > 0
            text: qsTr("Selected %1").arg(root.explicitCount)
            checked: root.sourceFilter === "explicit"
            implicitHeight: 25
            horizontalPadding: 9
            onClicked: root.sourceFilter = "explicit"
        }
    }

    // ── Source Error Strip ──────────────────────────────────────────────
    Repeater {
        model: root.sourceErrors
        delegate: Rectangle {
            required property var modelData
            Layout.fillWidth: true
            implicitHeight: errText.implicitHeight + 12
            radius: Theme.archiveRadius
            color: Theme.alpha(Theme.danger, 0.09)
            border.width: 1
            border.color: Theme.alpha(Theme.danger, 0.35)
            Rectangle { anchors { left: parent.left; top: parent.top; bottom: parent.bottom; margins: 3 } width: 2; color: Theme.danger }
            Text {
                id: errText
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 12; rightMargin: 8 }
                wrapMode: Text.WordWrap
                maximumLineCount: 3
                elide: Text.ElideRight
                text: modelData.name + ": " + modelData.error
                color: Theme.danger
                font { family: Theme.monoFont; pixelSize: 10 }
            }
        }
    }

    // ── Ignored Packages Drawer (toggled from footer) ───────────────────
    ArchiveFrame {
        visible: root.showIgnored && Updates.ignored.length > 0
        Layout.fillWidth: true
        implicitHeight: ignoredCol.implicitHeight + 16
        cornerLength: 8

        ColumnLayout {
            id: ignoredCol
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Text {
                    text: qsTr("IGNORED PATTERNS")
                    color: Theme.accent
                    font { family: Theme.monoFont; pixelSize: 10; bold: true; letterSpacing: 1.2 }
                }
                Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }
                ArchiveActionButton {
                    icon: "x"
                    iconSize: 11
                    implicitWidth: 22
                    implicitHeight: 22
                    onClicked: root.showIgnored = false
                }
            }

            Flow {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: Updates.ignored
                    delegate: ArchiveActionButton {
                        required property string modelData
                        text: modelData + " ×"
                        implicitHeight: 24
                        horizontalPadding: 8
                        onClicked: Updates.unignorePackage(modelData)
                    }
                }
            }
        }
    }

    // ── Corner-Bracketed Table Container ────────────────────────────────
    ArchiveFrame {
        visible: Updates.count > 0
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(390, Math.max(96, tableList.contentHeight + 36))
        cornerLength: 10

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // Sticky Sortable Column Header.
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 26
                radius: Theme.archiveGroupRadius - 1
                color: Theme.alpha(Theme.crust, 0.58)

                RowLayout {
                    anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                    spacing: 6

                    Item { Layout.preferredWidth: 18; Layout.preferredHeight: 1 }

                    Text {
                        Layout.fillWidth: true
                        text: qsTr("PACKAGE") + (root.sortKey === "priority" || root.sortKey === "name" ? (root.sortAsc ? " ▾" : " ▴") : "")
                        color: root.sortKey === "priority" || root.sortKey === "name" ? Theme.accent : Theme.overlay
                        font { family: Theme.monoFont; pixelSize: 10; bold: true; letterSpacing: 1.1 }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.toggleSort(root.sortKey === "priority" ? "name" : "priority")
                        }
                    }

                    Text {
                        Layout.preferredWidth: 84
                        horizontalAlignment: Text.AlignRight
                        text: qsTr("CURRENT")
                        color: Theme.overlay
                        font { family: Theme.monoFont; pixelSize: 10; bold: true; letterSpacing: 1.1 }
                    }

                    Item { Layout.preferredWidth: 12; Layout.preferredHeight: 1 }

                    Text {
                        Layout.preferredWidth: 96
                        text: qsTr("NEW")
                        color: Theme.overlay
                        font { family: Theme.monoFont; pixelSize: 10; bold: true; letterSpacing: 1.1 }
                    }

                    Text {
                        Layout.preferredWidth: 66
                        horizontalAlignment: Text.AlignRight
                        text: qsTr("REPO") + (root.sortKey === "repo" ? (root.sortAsc ? " ▾" : " ▴") : "")
                        color: root.sortKey === "repo" ? Theme.accent : Theme.overlay
                        font { family: Theme.monoFont; pixelSize: 10; bold: true; letterSpacing: 1.1 }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.toggleSort("repo")
                        }
                    }
                }

                Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 1; color: Theme.hairline }
            }

            ListView {
                id: tableList
                objectName: "updatesTable"
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.margins: 4
                spacing: root.extended ? 4 : 2
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: root.rows
                Controls.ScrollBar.vertical: Controls.ScrollBar { policy: Controls.ScrollBar.AsNeeded }

                delegate: UpdateTableRow {
                    required property var modelData
                    required property int index
                    width: tableList.width
                    entry: modelData
                    extended: root.extended
                    alternating: index % 2 === 1
                    expanded: root.expandedKey === root.rowKey(modelData)
                    upgrading: Updates.upgrading
                    onToggleExpand: {
                        const k = root.rowKey(modelData)
                        root.expandedKey = root.expandedKey === k ? "" : k
                    }
                    onUpgradeRequested: (src, pkgId, repo) => Updates.upgradePackage(src, pkgId, repo)
                    onIgnoreRequested: pkgName => {
                        root.expandedKey = ""
                        Updates.ignorePackage(pkgName)
                    }
                }

                Text {
                    visible: root.rows.length === 0
                    anchors.centerIn: parent
                    text: qsTr("No matching packages")
                    color: Theme.overlay
                    font { family: Theme.monoFont; pixelSize: 11 }
                }
            }
        }
    }

    // ── Up-to-Date / Unchecked Empty State ──────────────────────────────
    ArchiveFrame {
        visible: Updates.count === 0 && !root.sourceErrors.length
        Layout.fillWidth: true
        implicitHeight: 108
        cornerLength: 10

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 8
            Item {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 28
                Layout.preferredHeight: 28
                Icon {
                    anchors.centerIn: parent
                    name: Updates.checking ? "refresh" : "check"
                    size: 22
                    color: Updates.checking ? Theme.cyan : Theme.success
                }
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: Updates.checking ? qsTr("Checking repositories…")
                    : Updates.result.unchecked ? qsTr("Ready to check for updates")
                    : qsTr("System is up to date")
                color: Theme.subtext
                font { family: Theme.monoFont; pixelSize: 12 }
            }
        }
    }

    // ── Per-Source Upgrade Split Menu ───────────────────────────────────
    ArchiveFrame {
        visible: root.sourceMenuOpen && root.upgradeableSources.length > 0
        Layout.fillWidth: true
        implicitHeight: srcMenuCol.implicitHeight + 12
        cornerLength: 8

        ColumnLayout {
            id: srcMenuCol
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 6 }
            spacing: 4

            Text {
                Layout.leftMargin: 4
                text: qsTr("UPGRADE SINGLE SOURCE")
                color: Theme.accent
                font { family: Theme.monoFont; pixelSize: 10; bold: true; letterSpacing: 1.1 }
            }

            Flow {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: root.upgradeableSources
                    delegate: ArchiveActionButton {
                        required property var modelData
                        text: qsTr("%1 (%2)").arg(modelData.name).arg(modelData.count)
                        icon: modelData.id === "firmware" ? "shield" : "package"
                        iconSize: 12
                        implicitHeight: 26
                        horizontalPadding: 10
                        onClicked: {
                            root.sourceMenuOpen = false
                            Updates.upgrade([modelData.id])
                        }
                    }
                }
            }
        }
    }

    // ── Bottom Action Bar ───────────────────────────────────────────────
    Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6

        ArchiveActionButton {
            visible: Updates.ignored.length > 0
            text: qsTr("%1 ignored").arg(Updates.ignored.length)
            checked: root.showIgnored
            implicitHeight: 28
            horizontalPadding: 10
            onClicked: root.showIgnored = !root.showIgnored
        }

        ArchiveActionButton {
            visible: Updates.canSync
            text: qsTr("Sync")
            icon: "refresh"
            iconSize: 12
            implicitHeight: 28
            horizontalPadding: 10
            onClicked: Updates.sync()
        }

        ArchiveActionButton {
            text: qsTr("Manage")
            icon: "terminal"
            iconSize: 12
            implicitHeight: 28
            horizontalPadding: 10
            onClicked: Updates.manage()
        }

        Item { Layout.fillWidth: true }

        ArchiveActionButton {
            visible: Updates.count > 0
            text: Updates.upgrading ? qsTr("Updating…") : qsTr("Update all")
            icon: "package"
            iconSize: 13
            highlighted: true
            enabled: !Updates.upgrading
            implicitHeight: 28
            horizontalPadding: 12
            onClicked: Updates.upgrade([])
        }

        ArchiveActionButton {
            visible: root.upgradeableSources.length > 1
            icon: "chevron-down"
            iconSize: 13
            highlighted: true
            enabled: !Updates.upgrading
            implicitWidth: 28
            implicitHeight: 28
            Accessible.name: qsTr("Upgrade single source")
            onClicked: root.sourceMenuOpen = !root.sourceMenuOpen
        }
    }
}
