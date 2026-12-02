import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../components"
import "../services"

// Quick settings, opened from a bar on this monitor. Sits next to that bar
// (the right end of a horizontal bar, the top of a vertical one); bars'
// exclusive zones keep it clear of them. Click outside to close.
//
// The main view is a free 4-column grid (PanelLayout.quickMenu): toggle
// tiles (1×1 or 2×1), sliders (2×1 or 4×1), the header and the media
// player, packed densely in their saved order. The header's sliders
// button turns it into an editor: drag to move, ⤡ cycles an item's sizes,
// × removes it, the catalog adds items back. Tiles with a › slide in their
// detail page. Click the header icon to pick an image (right click resets).
Scope {
    id: root

    required property var screen
    readonly property var qs: Shell.quickSettings
    readonly property bool open: qs !== null && screen && qs.output === screen.name
    // Edge of the panel it last opened from, kept while it animates out.
    property var lastAnchor: ({ edge: "top" })
    function rememberAnchor() {
        const current = Shell.quickSettings
        // Do not depend on `open` here: its binding may still have the
        // previous value while the changed signal is being delivered.
        if (current && screen && current.output === screen.name) lastAnchor = current
    }
    onQsChanged: rememberAnchor()
    readonly property string edge: lastAnchor.edge
    readonly property bool vertical: edge === "left" || edge === "right"
    // The window stays up until the closing animation is done; the page and
    // edit mode reset only then, so closing doesn't jump back first.
    property bool shown: false
    // Detail page slid in over the main view: "", "wifi", "bluetooth", "sound".
    property string page: ""
    onOpenChanged: if (open) { rememberAnchor(); shown = true }
    onShownChanged: if (!shown) { page = ""; quickMenu.editing = false; quickMenu.dragFrom = -1 }

    QuickTileInfo {
        id: tileInfo
        screen: root.screen
        onPageRequested: p => root.page = p
    }
    QuickMenuModel {
        id: quickMenu
        tiles: tileInfo
    }

    // Full-screen click catcher under the panel.
    PanelWindow {
        screen: root.screen
        visible: root.open
        WlrLayershell.namespace: "abyssal-catcher"
        WlrLayershell.layer: WlrLayer.Top
        anchors { top: true; bottom: true; left: true; right: true }
        exclusiveZone: 0
        color: "transparent"
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onClicked: Shell.quickSettings = null
        }
    }

    PanelWindow {
        id: panel
        screen: root.screen
        visible: root.shown
        WlrLayershell.namespace: "abyssal-quick-settings"
        WlrLayershell.layer: WlrLayer.Overlay
        // The Wi-Fi page's password field needs the keyboard.
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        anchors.top: root.edge !== "bottom"
        anchors.bottom: root.edge === "bottom"
        anchors.left: root.edge !== "right"
        anchors.right: root.edge === "right"
        readonly property real inset: typeof root.lastAnchor.inset === "number" ? root.lastAnchor.inset + 14 : 8
        readonly property real along: {
            const span = root.vertical ? root.screen.height : root.screen.width
            const size = root.vertical ? implicitHeight : implicitWidth
            const pos = typeof root.lastAnchor.pos === "number" ? root.lastAnchor.pos
                : root.vertical ? size / 2 + 8 : span - size / 2 - 8
            return Math.max(8, Math.min(Math.max(8, span - size - 8), Math.round(pos - size / 2)))
        }
        margins.top: root.edge === "top" ? inset : root.vertical ? along : 0
        margins.bottom: root.edge === "bottom" ? inset : 0
        margins.left: root.edge === "left" ? inset : root.vertical ? 0 : along
        margins.right: root.edge === "right" ? inset : 0
        exclusiveZone: 0
        color: "transparent"
        implicitWidth: 380
        implicitHeight: card.implicitHeight

        onVisibleChanged: if (visible) SystemInfo.refreshUptime()

        Rectangle {
            id: card
            anchors.fill: parent
            implicitHeight: (root.page ? sub.implicitHeight : col.implicitHeight) + 32
            clip: true
            focus: true
            // Grows in from the bar's side and fades; closing reverses it.
            property real t: root.open ? 1 : 0
            Behavior on t { NumberAnimation { duration: root.open ? 220 : 150; easing.type: Easing.OutCubic } }
            onTChanged: if (t === 0 && !root.open) root.shown = false
            opacity: t
            scale: 0.95 + 0.05 * t
            transformOrigin: root.edge === "bottom" ? Item.BottomRight : root.edge === "left" ? Item.TopLeft : Item.TopRight

            Keys.onEscapePressed: {
                if (root.page) root.page = ""
                else if (quickMenu.editing) quickMenu.editing = false
                else Shell.quickSettings = null
            }
            radius: Theme.archiveGroupRadius
            color: "transparent"
            border.width: 0

            ArchiveFrame {
                anchors.fill: parent
                ocean: true
                shaft: true
                corners: true
                cornerLength: 12
                border.color: Theme.archiveGlowEdge
            }

            ColumnLayout {
                id: col
                x: root.page ? -card.width + 16 : 16
                y: 16
                width: card.width - 32
                spacing: 12
                Behavior on x { NumberAnimation { duration: 300; easing.type: Easing.InOutCubic } }

                // ── Grid ────────────────────────────────────────────────
                QuickGrid {
                    Layout.fillWidth: true
                    menu: quickMenu
                    tiles: tileInfo
                    screenName: root.screen.name
                    mediaActive: root.open && !root.page
                    onPageRequested: p => root.page = p
                }

                // ── Editing options and catalog ─────────────────────────
                QuickMenuEditor {
                    visible: quickMenu.editing
                    Layout.fillWidth: true
                    menu: quickMenu
                }

                // ── Footer ──────────────────────────────────────────────
                RowLayout {
                    spacing: 8
                    Layout.fillWidth: true
                    TextButton {
                        visible: !quickMenu.editing
                        text: "Edit panels"
                        icon: "pencil"
                        onClicked: Shell.setEditing(true)
                    }
                    TextButton {
                        visible: quickMenu.editing
                        text: "Reset"
                        onClicked: PanelLayout.setQuickMenu(null)
                    }
                    Item { Layout.fillWidth: true }
                    TextButton {
                        visible: quickMenu.editing
                        text: "Done"
                        accent: true
                        onClicked: quickMenu.editing = false
                    }
                }
            }

            // The page slides in from the right; its back button returns.
            Loader {
                id: sub
                x: root.page ? 16 : card.width + 16
                y: 16
                width: card.width - 32
                active: root.page !== ""
                source: root.page === "wifi" ? "WifiPage.qml"
                      : root.page === "bluetooth" ? "BluetoothPage.qml"
                      : root.page === "sound" ? "SoundPage.qml"
                      : root.page === "idle" ? "IdlePage.qml"
                      : root.page === "updates" ? "UpdatesPanel.qml"
                      : root.page === "drives" ? "DrivesPanel.qml"
                      : root.page === "usage" ? "AiUsagePanel.qml" : ""
                Behavior on x { NumberAnimation { duration: 300; easing.type: Easing.InOutCubic } }
                onLoaded: {
                    item.showBack = true
                    item.active = Qt.binding(() => root.open && root.page !== "")
                    item.back.connect(() => root.page = "")
                }
            }
        }
    }
}
