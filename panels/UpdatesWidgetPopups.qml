import QtQuick
import QtQuick.Layouts
import Quickshell
import "../components"
import "../services"

// Lazy-loaded Quickshell popups for widgets/Updates.qml:
//  - Hover summary card (source breakdown + important packages)
//  - Right-click quick menu (check, sync, upgrade all, upgrade single source)
// Uses Drowned Archive ArchiveFrame and Theme tokens with zero hardcoded colours.
Item {
    id: root

    required property Item anchorItem
    required property var ctx
    property bool hoverOpen: false
    property bool menuOpen: false
    property string middleLabel: "check"
    property string rightLabel: "menu"

    signal closeMenu()

    readonly property string edge: ctx && ctx.edge ? ctx.edge : "top"
    readonly property int anchorEdge: edge === "bottom" ? Edges.Top
        : edge === "left" ? Edges.Right
        : edge === "right" ? Edges.Left : Edges.Bottom
    readonly property var importantList: Updates.updates.filter(u => u.important).slice(0, 3)
    readonly property var sourceSummary: Updates.sources.filter(s => s.count > 0)
        .map(s => s.name + " " + s.count).join(" · ")
    readonly property var upgradeSources: Updates.sources.filter(s => s.count > 0)

    onMenuOpenChanged: if (ctx && ctx.setPopupOpen) ctx.setPopupOpen(menuOpen)
    Component.onDestruction: if (ctx && ctx.setPopupOpen) ctx.setPopupOpen(false)

    // ── Hover Summary Card ──────────────────────────────────────────────
    PopupWindow {
        id: hoverWin
        visible: root.hoverOpen && !root.menuOpen
        anchor.item: root.anchorItem
        anchor.edges: root.anchorEdge
        anchor.gravity: root.anchorEdge
        anchor.margins { top: 8; bottom: 8; left: 8; right: 8 }
        color: "transparent"
        implicitWidth: Math.max(220, hoverCol.implicitWidth + 28)
        implicitHeight: hoverCol.implicitHeight + 24

        // Accept every button to avoid Qt 6.8+ context-menu teardown crash.
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

        ArchiveFrame {
            anchors.fill: parent
            ocean: true
            shaft: true
            corners: true
            cornerLength: 9

            ColumnLayout {
                id: hoverCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Text {
                        text: qsTr("HOVER SUMMARY")
                        color: Theme.accent
                        font { family: Theme.monoFont; pixelSize: 10; bold: true; letterSpacing: 1.2 }
                    }
                    Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }
                }

                Text {
                    text: Updates.checking ? qsTr("Checking repositories…")
                        : Updates.count > 0 ? qsTr("%1 updates pending").arg(Updates.count)
                        : qsTr("System is up to date")
                    color: Theme.text
                    font { family: Theme.monoFont; pixelSize: 12; bold: true }
                }

                Text {
                    visible: root.sourceSummary !== ""
                    text: root.sourceSummary
                    color: Theme.subtext
                    font { family: Theme.monoFont; pixelSize: 10 }
                }

                Rectangle {
                    visible: root.importantList.length > 0
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.hairline
                }

                Text {
                    visible: root.importantList.length > 0
                    text: qsTr("IMPORTANT")
                    color: Theme.rose
                    font { family: Theme.monoFont; pixelSize: 10; bold: true; letterSpacing: 1.1 }
                }

                Repeater {
                    model: root.importantList
                    delegate: Text {
                        required property var modelData
                        text: "› " + (modelData.name || "").replace(/^.*\//, "") + "  " + (modelData.new || "")
                        color: Theme.text
                        font { family: Theme.monoFont; pixelSize: 11 }
                    }
                }

                Text {
                    visible: Updates.errors !== ""
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    text: Updates.errors
                    color: Theme.danger
                    font { family: Theme.monoFont; pixelSize: 10 }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }

                Text {
                    text: qsTr("M-click: %1 · R-click: %2").arg(root.middleLabel).arg(root.rightLabel)
                    color: Theme.overlay
                    font { family: Theme.monoFont; pixelSize: 10 }
                }
            }
        }
    }

    // ── Right-Click Quick Source Menu ───────────────────────────────────
    PopupWindow {
        id: menuWin
        visible: root.menuOpen
        anchor.item: root.anchorItem
        anchor.edges: root.anchorEdge
        anchor.gravity: root.anchorEdge
        anchor.margins { top: 8; bottom: 8; left: 8; right: 8 }
        color: "transparent"
        implicitWidth: Math.max(216, menuCol.implicitWidth + 24)
        implicitHeight: menuCol.implicitHeight + 22

        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

        ArchiveFrame {
            anchors.fill: parent
            ocean: true
            shaft: true
            corners: true
            cornerLength: 9

            ColumnLayout {
                id: menuCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Text {
                        text: qsTr("QUICK MENU")
                        color: Theme.accent
                        font { family: Theme.monoFont; pixelSize: 10; bold: true; letterSpacing: 1.2 }
                    }
                    Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }
                    ArchiveActionButton {
                        icon: "x"
                        iconSize: 10
                        implicitWidth: 20
                        implicitHeight: 20
                        onClicked: root.closeMenu()
                    }
                }

                component MenuItem: Item {
                    id: mi
                    property string label: ""
                    property string icon: ""
                    property color fg: Theme.text
                    property bool accentEdge: false
                    signal triggered()
                    Layout.fillWidth: true
                    implicitHeight: 26
                    implicitWidth: miRow.implicitWidth + 20

                    Rectangle {
                        anchors.fill: parent
                        radius: 5
                        color: miArea.containsMouse ? Theme.accentSoft : "transparent"
                    }
                    Rectangle {
                        visible: miArea.containsMouse || mi.accentEdge
                        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                        width: 2; height: 16; radius: 1
                        color: mi.accentEdge ? Theme.accent : Theme.cyan
                    }
                    Row {
                        id: miRow
                        anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                        spacing: 7
                        Item {
                            visible: mi.icon !== ""
                            width: 14; height: 14
                            anchors.verticalCenter: parent.verticalCenter
                            Icon { anchors.centerIn: parent; name: mi.icon; size: 12; color: mi.fg }
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: mi.label
                            color: mi.fg
                            font { family: Theme.monoFont; pixelSize: 11; bold: mi.accentEdge }
                        }
                    }
                    MouseArea {
                        id: miArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { root.closeMenu(); mi.triggered() }
                    }
                }

                MenuItem {
                    label: qsTr("Check for updates")
                    icon: "refresh"
                    onTriggered: Updates.check(false)
                }

                MenuItem {
                    visible: Updates.canSync
                    label: qsTr("Sync repositories")
                    icon: "refresh"
                    fg: Theme.subtext
                    onTriggered: Updates.sync()
                }

                Rectangle {
                    visible: Updates.count > 0
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.hairline
                }

                MenuItem {
                    visible: Updates.count > 0
                    label: qsTr("Upgrade all (%1)").arg(Updates.count)
                    icon: "package"
                    fg: Theme.accent
                    accentEdge: true
                    onTriggered: Updates.upgrade([])
                }

                Repeater {
                    model: root.upgradeSources
                    delegate: MenuItem {
                        required property var modelData
                        label: qsTr("Upgrade %1 (%2)").arg(modelData.name).arg(modelData.count)
                        icon: modelData.id === "firmware" ? "shield" : "package"
                        fg: Theme.subtext
                        onTriggered: Updates.upgrade([modelData.id])
                    }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }

                MenuItem {
                    label: qsTr("Package management")
                    icon: "terminal"
                    fg: Theme.subtext
                    onTriggered: Updates.manage()
                }

                MenuItem {
                    label: qsTr("Update settings")
                    icon: "sliders"
                    fg: Theme.subtext
                    onTriggered: {
                        const p = root.anchorItem.mapToItem(null, root.anchorItem.width / 2, root.anchorItem.height / 2)
                        Shell.toggleDetail(root.ctx.output, root.ctx.edge, "update-settings", root.ctx.vertical ? p.y : p.x, root.ctx.thickness)
                    }
                }
            }
        }
    }
}
