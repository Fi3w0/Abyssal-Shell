import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import Quickshell.Widgets
import "../components"
import "../components/Icons.js" as Icons
import "../services"

// Drowned Archive notification centre: newest first, grouped by app with
// tracked uppercase headers + hairline rules, lit urgency edges, centered
// icon wells, and ArchiveActionButton controls. Zero hardcoded colours.
ColumnLayout {
    id: root

    property bool showBack: false
    property bool active: false
    signal back()

    spacing: 8

    onActiveChanged: if (active) Notifications.markRead()
    Connections {
        target: Notifications
        function onHistoryChanged() { if (root.active) Notifications.markRead() }
    }

    readonly property var groups: {
        const out = []
        const byApp = {}
        for (const n of Notifications.history) {
            if (!byApp[n.app]) { byApp[n.app] = { app: n.app, items: [] }; out.push(byApp[n.app]) }
            byApp[n.app].items.push(n)
        }
        return out
    }

    property real now: Date.now()
    Timer { running: root.active; interval: 30000; repeat: true; triggeredOnStart: true; onTriggered: root.now = Date.now() }
    function ago(ts) {
        const s = Math.max(0, Math.floor((now - ts) / 1000))
        if (s < 60) return qsTr("now")
        if (s < 3600) return qsTr("%1m").arg(Math.floor(s / 60))
        if (s < 86400) return qsTr("%1h").arg(Math.floor(s / 3600))
        return qsTr("%1d").arg(Math.floor(s / 86400))
    }

    // ── Header Bar ──────────────────────────────────────────────────────
    RowLayout {
        spacing: 8
        Layout.fillWidth: true

        ArchiveActionButton {
            visible: root.showBack
            implicitWidth: 28; implicitHeight: 26
            icon: "chevron-left"; iconSize: 14
            onClicked: root.back()
        }

        Item {
            Layout.preferredWidth: 18; Layout.preferredHeight: 18
            Layout.alignment: Qt.AlignVCenter
            Icon { anchors.centerIn: parent; name: Notifications.dnd ? "bell-off" : "bell"; size: 15; color: Notifications.dnd ? Theme.rose : Theme.accent }
        }

        Text {
            text: qsTr("NOTIFICATIONS")
            color: Theme.text
            font { family: Theme.monoFont; pixelSize: 12; bold: true; letterSpacing: 1.3 }
            Layout.fillWidth: true
        }

        Rectangle {
            visible: Notifications.history.length > 0
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: Math.max(24, histCount.implicitWidth + 10)
            implicitHeight: 19
            radius: 5
            color: Theme.accentSoft
            border.width: 1
            border.color: Theme.archiveGlowEdge
            Text {
                id: histCount
                anchors.centerIn: parent
                text: Notifications.history.length
                color: Theme.accent
                font { family: Theme.monoFont; pixelSize: 10; bold: true }
            }
        }

        ArchiveActionButton {
            implicitWidth: 28; implicitHeight: 26
            icon: Notifications.dnd ? "bell-off" : "bell"
            iconSize: 13
            checked: Notifications.dnd
            edgeColor: Notifications.dnd ? Theme.rose : "transparent"
            textColor: Notifications.dnd ? Theme.rose : Theme.subtext
            Accessible.name: qsTr("Toggle do not disturb")
            onClicked: Notifications.dnd = !Notifications.dnd
        }

        ArchiveActionButton {
            visible: Notifications.history.length > 0
            text: qsTr("Clear")
            implicitHeight: 26
            horizontalPadding: 10
            onClicked: Notifications.clear()
        }
    }

    Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }

    // ── DND Notice ──────────────────────────────────────────────────────
    Rectangle {
        visible: Notifications.dnd
        Layout.fillWidth: true
        implicitHeight: dndText.implicitHeight + 12
        radius: Theme.archiveRadius
        color: Theme.alpha(Theme.rose, 0.09)
        border.width: 1
        border.color: Theme.alpha(Theme.rose, 0.34)
        Rectangle { anchors { left: parent.left; top: parent.top; bottom: parent.bottom; margins: 3 } width: 2; color: Theme.rose }
        Text {
            id: dndText
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 11; rightMargin: 8 }
            text: qsTr("Do not disturb is on: alerts collect here without popups.")
            color: Theme.rose
            wrapMode: Text.WordWrap
            font { family: Theme.monoFont; pixelSize: 10 }
        }
    }

    // ── Empty State ─────────────────────────────────────────────────────
    ArchiveFrame {
        visible: Notifications.history.length === 0
        Layout.fillWidth: true
        implicitHeight: 120
        cornerLength: 9

        Column {
            anchors.centerIn: parent
            spacing: 8
            Item {
                width: 24; height: 24
                anchors.horizontalCenter: parent.horizontalCenter
                Icon { anchors.centerIn: parent; name: "bell"; size: 20; stroke: 1.5; color: Theme.overlay }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: qsTr("No notifications")
                color: Theme.overlay
                font { family: Theme.monoFont; pixelSize: 11 }
            }
        }
    }

    // ── Grouped History List ────────────────────────────────────────────
    Flickable {
        visible: Notifications.history.length > 0
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, 440)
        contentHeight: list.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Controls.ScrollBar.vertical: Controls.ScrollBar { policy: Controls.ScrollBar.AsNeeded }

        Column {
            id: list
            width: parent.width
            spacing: 8

            Repeater {
                model: root.groups
                delegate: Column {
                    id: group
                    required property var modelData
                    width: list.width
                    spacing: 5

                    RowLayout {
                        width: group.width
                        spacing: 8
                        Text {
                            text: (group.modelData.app || qsTr("SYSTEM")).toUpperCase()
                            color: Theme.accent
                            font { family: Theme.monoFont; pixelSize: 10; bold: true; letterSpacing: 1.3 }
                        }
                        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }
                    }

                    Repeater {
                        model: group.modelData.items
                        delegate: NotificationCard { width: group.width; page: root }
                    }
                }
            }
        }
    }

    component NotificationCard: Rectangle {
        id: card
        required property var modelData
        property var page: null

        readonly property bool critical: card.modelData.urgency === "critical"
        readonly property color signalColor: critical ? Theme.rose : Theme.accent
        readonly property bool builtinIcon: !!(card.modelData.icon && Icons.paths[card.modelData.icon])

        implicitHeight: body.implicitHeight + 18
        radius: Theme.archiveRadius
        color: hover.hovered ? Theme.alpha(Theme.text, 0.05) : Theme.archiveDeep
        border.width: 1
        border.color: critical ? Theme.alpha(Theme.rose, 0.34) : hover.hovered ? Theme.archiveGlowEdge : Theme.hairline

        Rectangle {
            anchors { left: parent.left; top: parent.top; bottom: parent.bottom; topMargin: 5; bottomMargin: 5 }
            width: 2
            radius: 1
            color: card.critical ? Theme.rose : hover.hovered ? Theme.accent : Theme.alpha(Theme.accent, 0.4)
        }

        HoverHandler { id: hover }

        MouseArea {
            anchors.fill: parent
            cursorShape: card.modelData.hasDefault ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: if (card.modelData.hasDefault) Notifications.invoke(card.modelData.nid, "default")
        }

        RowLayout {
            id: body
            anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 12; rightMargin: 9; topMargin: 9 }
            spacing: 10

            ClippingRectangle {
                implicitWidth: 28
                implicitHeight: 28
                radius: Theme.archiveRadius - 1
                color: Theme.alpha(card.signalColor, 0.1)
                border.width: 1
                border.color: Theme.alpha(card.signalColor, 0.3)
                Layout.alignment: Qt.AlignTop

                NotificationPicture {
                    id: picture
                    anchors.fill: parent
                    source: card.modelData.image || ""
                    category: String(card.modelData.notification?.hints?.category || "")
                    visible: compact
                }
                AppIcon {
                    id: appIcon
                    anchors.centerIn: parent
                    implicitSize: 16
                    iconName: card.builtinIcon || card.modelData.icon.startsWith("/") || card.modelData.icon.startsWith("file:") ? "" : card.modelData.icon
                    visible: !picture.compact && !card.builtinIcon && status === Image.Ready
                }
                Icon {
                    anchors.centerIn: parent
                    visible: !picture.compact && (card.builtinIcon || !appIcon.visible)
                    name: card.builtinIcon ? card.modelData.icon : "bell"
                    size: 14
                    color: card.signalColor
                }
            }

            ColumnLayout {
                spacing: 3
                Layout.fillWidth: true

                RowLayout {
                    spacing: 6
                    Layout.fillWidth: true
                    Text {
                        text: card.modelData.title || card.modelData.app
                        color: Theme.text
                        elide: Text.ElideRight
                        font { family: Theme.monoFont; pixelSize: 12; bold: true }
                        Layout.fillWidth: true
                    }
                    Text {
                        visible: !hover.hovered
                        text: card.page ? card.page.ago(card.modelData.ts) : ""
                        color: Theme.overlay
                        font { family: Theme.monoFont; pixelSize: 10 }
                    }
                    ArchiveActionButton {
                        visible: hover.hovered
                        implicitWidth: 20; implicitHeight: 20
                        icon: "x"; iconSize: 10
                        Accessible.name: qsTr("Remove notification")
                        onClicked: Notifications.remove(card.modelData.nid)
                    }
                }

                Text {
                    visible: card.modelData.body !== ""
                    text: card.modelData.body
                    color: Theme.subtext
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    font { family: Theme.monoFont; pixelSize: 11 }
                    Layout.fillWidth: true
                }

                Image {
                    visible: picture.status === Image.Ready && !picture.compact && status === Image.Ready
                    Layout.fillWidth: true
                    Layout.topMargin: 4
                    Layout.preferredHeight: visible ? picture.previewHeight(width, 120) : 0
                    source: picture.status === Image.Ready && !picture.compact ? (card.modelData.image || "") : ""
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    sourceSize.width: Math.ceil(width * (Screen.devicePixelRatio || 1))
                    sourceSize.height: Math.ceil(120 * (Screen.devicePixelRatio || 1))
                    mipmap: true
                }

                Flow {
                    visible: card.modelData.actions.length > 0
                    spacing: 6
                    Layout.fillWidth: true
                    Layout.topMargin: 5
                    Repeater {
                        model: card.modelData.actions
                        delegate: ArchiveActionButton {
                            required property var modelData
                            required property int index
                            text: modelData.text
                            checked: index === 0
                            implicitHeight: 24
                            horizontalPadding: 9
                            onClicked: Notifications.invoke(card.modelData.nid, modelData.id)
                        }
                    }
                }
            }
        }
    }
}
