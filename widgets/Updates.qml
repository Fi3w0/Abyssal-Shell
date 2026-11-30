import QtQuick
import "../components"
import "../services"

// Pending package updates widget with Apdatifier-style display modes (compact,
// corner badge, minimal dot), configurable left/middle/right mouse actions,
// animated checking indicator, error cue, and lazy-loaded hover/quick-menu
// popups. Zero hardcoded colours; icons are centered explicitly.
Item {
    id: root
    property var ctx
    readonly property var opts: ctx && ctx.options ? ctx.options : ({})

    readonly property string displayStyle: opts.style || "compact" // compact | badge | dot
    readonly property bool shown: Updates.count > 0 || Updates.checking || (opts.whenNone === "show")
    readonly property real iconSize: opts.iconSize ?? 17
    readonly property bool open: Shell.detail !== null && Shell.detail.page === "updates" && Shell.detail.output === (ctx ? ctx.output : "")
    readonly property bool hasError: !!(Updates.errors && Updates.errors !== "")
    readonly property string leftAction: opts.leftAction || "panel"
    readonly property string middleAction: opts.middleAction || "check"
    readonly property string rightAction: opts.rightAction || "menu"
    readonly property bool hoverCardEnabled: opts.hoverCard !== false

    readonly property color tint: open ? Theme.accent
        : hasError ? Theme.danger
        : Updates.checking ? Theme.cyan
        : Updates.important ? Theme.rose
        : Updates.count ? Theme.accent
        : Theme.subtext

    property bool hoverOpen: false
    property bool menuOpen: false

    implicitWidth: displayStyle === "compact" ? row.implicitWidth + 16
        : displayStyle === "badge" ? Math.max(36, iconSize + 18)
        : Math.max(32, iconSize + 14)
    readonly property real minimumContentWidth: displayStyle === "compact" ? row.implicitWidth + 2 : implicitWidth - 8
    readonly property real minimumContentHeight: displayStyle === "compact" ? row.implicitHeight + 2 : iconSize + 4
    implicitHeight: 28

    function openDetail(page) {
        if (!ctx) return
        const p = root.mapToItem(null, root.width / 2, root.height / 2)
        Shell.toggleDetail(ctx.output, ctx.edge, page, ctx.vertical ? p.y : p.x, ctx.thickness)
    }

    function runAction(action) {
        hoverDelay.stop()
        hoverOpen = false
        if (action === "none") return
        if (action === "menu") {
            menuOpen = !menuOpen
            return
        }
        menuOpen = false
        if (action === "panel") openDetail("updates")
        else if (action === "check") Updates.check(false)
        else if (action === "sync") Updates.sync()
        else if (action === "upgrade") Updates.upgrade([])
    }

    onOpenChanged: { hoverDelay.stop(); hoverOpen = false; if (open) menuOpen = false }
    onVisibleChanged: if (!visible) { hoverDelay.stop(); hoverOpen = false; menuOpen = false }

    Rectangle {
        anchors.fill: parent
        radius: Theme.archiveRadius
        color: root.open || root.menuOpen ? Theme.accentSoft : area.containsMouse ? Theme.hover : "transparent"
        border.width: root.open || root.menuOpen ? 1 : 0
        border.color: Theme.archiveGlowEdge
        Behavior on color { ColorAnimation { duration: Theme.anim } }
    }

    // ── Style 1: Compact (centered icon + count) ────────────────────────
    Row {
        id: row
        visible: root.displayStyle === "compact"
        anchors.centerIn: parent
        spacing: 5
        opacity: pulse.value

        Item {
            width: root.iconSize
            height: root.iconSize
            anchors.verticalCenter: parent.verticalCenter
            Icon {
                anchors.centerIn: parent
                name: Updates.checking ? "refresh" : "package"
                size: root.iconSize
                color: root.tint
                RotationAnimator on rotation {
                    running: Updates.checking && root.visible && root.displayStyle === "compact"
                    from: 0; to: 360; duration: 900
                    loops: Animation.Infinite
                }
            }
        }
        Text {
            visible: Updates.count > 0
            anchors.verticalCenter: parent.verticalCenter
            text: Updates.count
            color: root.tint
            font { family: Theme.monoFont; pixelSize: 11; bold: true }
        }
    }

    // ── Style 2 & 3: Badge / Dot (centered icon + overlay badge or dot) ─
    Item {
        visible: root.displayStyle !== "compact"
        anchors.fill: parent
        opacity: pulse.value

        Icon {
            anchors.centerIn: parent
            name: Updates.checking ? "refresh" : "package"
            size: root.iconSize
            color: root.tint
            RotationAnimator on rotation {
                running: Updates.checking && root.visible && root.displayStyle !== "compact"
                from: 0; to: 360; duration: 900
                loops: Animation.Infinite
            }
        }

        // Apdatifier corner counter pill.
        Rectangle {
            visible: root.displayStyle === "badge" && Updates.count > 0
            anchors { right: parent.right; top: parent.top; rightMargin: 2; topMargin: 1 }
            implicitWidth: Math.max(15, badgeCount.implicitWidth + 6)
            implicitHeight: 13
            radius: 4
            color: root.hasError ? Theme.danger : Updates.important ? Theme.rose : Theme.accent
            Text {
                id: badgeCount
                anchors.centerIn: parent
                text: Updates.count > 99 ? "99+" : Updates.count
                color: Theme.crust
                font { family: Theme.monoFont; pixelSize: 9; bold: true }
            }
        }

        // Minimal status dot.
        Rectangle {
            visible: root.displayStyle === "dot" && (Updates.count > 0 || root.hasError)
            anchors { right: parent.right; top: parent.top; rightMargin: 5; topMargin: 4 }
            width: 6
            height: 6
            radius: 2
            color: root.hasError ? Theme.danger : Updates.important ? Theme.rose : Theme.accent
        }
    }

    // Subtle error dot in compact mode when a source failed.
    Rectangle {
        visible: root.displayStyle === "compact" && root.hasError
        anchors { right: parent.right; top: parent.top; rightMargin: 3; topMargin: 3 }
        width: 5
        height: 5
        radius: 2.5
        color: Theme.danger
    }

    // Gentle pulse while checking (paused when hidden).
    QtObject { id: pulse; property real value: 1 }
    SequentialAnimation {
        running: Updates.checking && root.visible
        loops: Animation.Infinite
        onRunningChanged: if (!running) pulse.value = 1
        NumberAnimation { target: pulse; property: "value"; to: 0.45; duration: 700; easing.type: Easing.InOutSine }
        NumberAnimation { target: pulse; property: "value"; to: 1; duration: 700; easing.type: Easing.InOutSine }
    }

    Timer {
        id: hoverDelay
        interval: 450
        onTriggered: if (root.hoverCardEnabled && !root.open && !root.menuOpen && !Shell.editing) root.hoverOpen = true
    }

    // Lazy-loaded Quickshell popups (keeps this widget lightweight and testable headless).
    Loader {
        id: popupsLoader
        active: (root.hoverOpen || root.menuOpen) && !!root.ctx
        source: Qt.resolvedUrl("../panels/UpdatesWidgetPopups.qml")
        onLoaded: {
            item.anchorItem = root
            item.ctx = Qt.binding(() => root.ctx)
            item.hoverOpen = Qt.binding(() => root.hoverOpen)
            item.menuOpen = Qt.binding(() => root.menuOpen)
            item.middleLabel = Qt.binding(() => root.middleAction)
            item.rightLabel = Qt.binding(() => root.rightAction)
            item.closeMenu.connect(() => { root.menuOpen = false })
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onEntered: if (root.hoverCardEnabled && !root.open && !root.menuOpen && !Shell.editing) hoverDelay.restart()
        onExited: { hoverDelay.stop(); root.hoverOpen = false }
        onClicked: mouse => {
            if (mouse.button === Qt.MiddleButton) root.runAction(root.middleAction)
            else if (mouse.button === Qt.RightButton) root.runAction(root.rightAction)
            else root.runAction(root.leftAction)
        }
    }
}
