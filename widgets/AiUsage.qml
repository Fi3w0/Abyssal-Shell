import QtQuick
import "../components"
import "../services"

// AI usage bar widget. Styles: individual (per-provider marks with 5h/weekly
// underline meters), merged (one peak gauge) and percent (marks with the 5h %).
// Style and source come from AI usage settings; a widget's own layout options
// (mode, show) override them. Meters are drawn only from real quota windows.
Item {
    id: root

    property var ctx
    readonly property var opts: ctx && ctx.options ? ctx.options : ({})
    readonly property bool vertical: ctx ? ctx.vertical : false

    readonly property var prefs: AiUsage.prefs || ({})
    readonly property string mode: opts.mode || prefs.widgetStyle || "individual" // individual | merged | percent
    readonly property bool percent: mode === "percent" && !vertical // no room for text on side bars
    readonly property string source: opts.show || prefs.widgetSource || "auto" // auto | all | <provider id>
    readonly property bool weekly: opts.weekly !== false
    readonly property int maxBarProviders: Math.max(1, Math.min(8, Number(opts.maxBarProviders ?? 5) || 5))
    readonly property bool hoverCardEnabled: opts.hoverCard !== false
    readonly property bool open: Shell.detail !== null && Shell.detail.page === "usage" && Shell.detail.output === (ctx ? ctx.output : "")

    // auto: providers with quota meters, else everything shown; all: everything
    // shown; an id pins one provider.
    readonly property var providers: {
        const list = AiUsage.shown || []
        if (source !== "auto" && source !== "all" && source !== "both") {
            const pinned = list.filter(p => p.id === source)
            if (pinned.length) return pinned
        }
        const metered = AiUsage.metered || []
        return (source === "auto" && metered.length ? metered : list).slice(0, maxBarProviders)
    }

    readonly property bool shown: providers.length > 0 || opts.whenEmpty === "show"
    readonly property real peak: AiUsage.peak
    readonly property color peakTint: AiUsage.trouble ? Theme.danger
        : AiUsage.level(peak) > 0 ? AiUsage.levelColor(peak)
        : AiUsage.minorTrouble ? Theme.warn
        : Theme.accent

    property bool hoverOpen: false

    implicitWidth: mode === "merged"
        ? (vertical ? 32 : mergedRow.implicitWidth + 16)
        : (vertical ? 32 : meters.implicitWidth + 14)
    implicitHeight: vertical ? ((mode === "merged" ? 32 : meters.implicitHeight) + 8) : 28
    readonly property real minimumContentWidth: (mode === "merged" ? mergedRow.implicitWidth : meters.implicitWidth) + 2
    readonly property real minimumContentHeight: (mode === "merged" ? mergedRow.implicitHeight : meters.implicitHeight) + 2

    function levelColor(v) {
        return AiUsage.levelColor(v)
    }

    onOpenChanged: { hoverDelay.stop(); hoverOpen = false }
    onVisibleChanged: if (!visible) { hoverDelay.stop(); hoverOpen = false }

    Rectangle {
        anchors.fill: parent
        radius: Theme.archiveRadius
        color: root.open ? Theme.accentSoft : area.containsMouse ? Theme.hover : "transparent"
        border.width: root.open ? 1 : 0
        border.color: Theme.archiveGlowEdge
        Behavior on color { ColorAnimation { duration: Theme.anim } }
    }

    // ── Mode 1: Merged compact peak gauge ───────────────────────────────
    Row {
        id: mergedRow
        visible: root.mode === "merged"
        anchors.centerIn: parent
        spacing: 6

        Item {
            width: 16; height: 16
            anchors.verticalCenter: parent.verticalCenter
            Icon {
                anchors.centerIn: parent
                name: "gauge"
                size: 15
                color: root.peakTint
            }
        }

        Text {
            visible: !root.vertical
            anchors.verticalCenter: parent.verticalCenter
            text: root.peak >= 0 ? Math.round(root.peak) + "%" : (AiUsage.weekPeak >= 0 ? Math.round(AiUsage.weekPeak) + "%" : String(AiUsage.activeCount))
            color: AiUsage.level(root.peak) > 0 ? root.peakTint : Theme.text
            font { family: Theme.monoFont; pixelSize: 11; bold: true }
        }

        // Stacked 5h (top) + Weekly (bottom) bars in merged mode.
        Column {
            visible: !root.vertical && (root.peak >= 0 || AiUsage.weekPeak >= 0)
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            Rectangle {
                width: 26; height: 3; radius: 1
                color: Theme.alpha(Theme.text, 0.22)
                Rectangle {
                    width: root.peak > 0 ? Math.max(3, parent.width * Math.min(1, root.peak / 100)) : 0
                    height: parent.height; radius: 1
                    color: root.peakTint
                    Behavior on width { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                }
            }
            Rectangle {
                visible: root.weekly
                width: 26; height: 2; radius: 1
                color: Theme.alpha(Theme.text, 0.18)
                Rectangle {
                    readonly property real wv: Math.max(0, AiUsage.weekPeak)
                    width: wv > 0 ? Math.max(3, parent.width * Math.min(1, wv / 100)) : 0
                    height: parent.height; radius: 1
                    color: AiUsage.levelColor(wv, Theme.cyan)
                    Behavior on width { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                }
            }
        }
    }

    // ── Mode 2: Individual per-provider marks + crisp 5h & weekly bars ──
    Grid {
        id: meters
        visible: root.mode !== "merged"
        anchors.centerIn: parent
        columns: root.vertical ? 1 : Math.max(1, root.providers.length)
        spacing: 8

        Repeater {
            model: root.providers
            delegate: Item {
                id: tool
                required property var modelData
                readonly property bool metered: !!modelData.showBars && !!modelData.windows && modelData.windows.length > 0
                readonly property var used: metered && typeof modelData.primaryUsed === "number" ? Math.max(0, Math.min(100, modelData.primaryUsed)) : null
                readonly property var weekUsed: metered && typeof modelData.secondaryUsed === "number" ? Math.max(0, Math.min(100, modelData.secondaryUsed)) : null
                readonly property color tint: modelData.error ? Theme.danger : used !== null ? root.levelColor(used) : Theme.accent
                readonly property string incident: modelData.status ? modelData.status.indicator : "none"

                width: root.percent ? 22 + pct.implicitWidth : 20
                height: root.percent ? 20 : root.weekly ? 25 : 21

                Text {
                    id: pct
                    visible: root.percent
                    x: 22
                    anchors.verticalCenter: parent.verticalCenter
                    text: tool.used !== null ? Math.round(tool.used) + "%" : "–"
                    color: tool.used !== null && AiUsage.level(tool.used) > 0 ? tool.tint : Theme.text
                    font { family: Theme.monoFont; pixelSize: 11; bold: true }
                }

                Item {
                    width: 20; height: root.percent ? 20 : 16
                    Icon {
                        anchors.centerIn: parent
                        name: tool.modelData.icon || "gauge"
                        size: 16
                        color: tool.used !== null && AiUsage.level(tool.used) === 2 ? Theme.rose : Theme.text
                    }
                }

                // Dual usage lines: top = 5-hour limit/activity (3px), bottom = Weekly (2px).
                Column {
                    objectName: "widgetMeters"
                    visible: !root.percent && tool.metered
                    y: 18
                    width: 20
                    spacing: 2

                    Rectangle {
                        width: parent.width; height: 3; radius: 1
                        color: Theme.alpha(Theme.text, 0.24)
                        Rectangle {
                            readonly property real pct: tool.used !== null ? tool.used : 0
                            width: pct > 0 ? Math.max(3, parent.width * Math.min(1, pct / 100)) : 0
                            height: parent.height; radius: 1
                            color: tool.tint
                            Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                        }
                    }

                    Rectangle {
                        visible: root.weekly
                        width: parent.width; height: 2; radius: 1
                        color: Theme.alpha(Theme.text, 0.18)
                        Rectangle {
                            readonly property real wpct: tool.weekUsed !== null ? tool.weekUsed : 0
                            width: wpct > 0 ? Math.max(3, parent.width * Math.min(1, wpct / 100)) : 0
                            height: parent.height; radius: 1
                            color: AiUsage.levelColor(wpct, Theme.cyan)
                            Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                        }
                    }
                }

                Rectangle {
                    visible: tool.incident !== "none" && tool.incident !== "unknown"
                    anchors { right: parent.right; top: parent.top }
                    width: 4; height: 4; radius: 2
                    color: tool.incident === "minor" ? Theme.warn : Theme.danger
                }
            }
        }
    }

    // Incident dot in merged mode.
    Rectangle {
        visible: root.mode === "merged" && (AiUsage.trouble || AiUsage.minorTrouble)
        anchors { right: parent.right; top: parent.top; rightMargin: 3; topMargin: 3 }
        width: 5; height: 5; radius: 2
        color: AiUsage.trouble ? Theme.danger : Theme.warn
    }

    Timer {
        id: hoverDelay
        interval: 450
        onTriggered: if (root.hoverCardEnabled && !root.open && !Shell.editing) root.hoverOpen = true
    }

    Loader {
        active: root.hoverOpen && !!root.ctx
        source: Qt.resolvedUrl("../panels/AiUsagePopups.qml")
        onLoaded: {
            item.anchorItem = root
            item.ctx = Qt.binding(() => root.ctx)
            item.hoverOpen = Qt.binding(() => root.hoverOpen)
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onEntered: if (root.hoverCardEnabled && !root.open && !Shell.editing) hoverDelay.restart()
        onExited: { hoverDelay.stop(); root.hoverOpen = false }
        onClicked: mouse => {
            hoverDelay.stop()
            root.hoverOpen = false
            if (mouse.button === Qt.MiddleButton) {
                AiUsage.refresh()
                return
            }
            if (!root.ctx) return
            const p = root.mapToItem(null, root.width / 2, root.height / 2)
            Shell.toggleDetail(root.ctx.output, root.ctx.edge, "usage", root.ctx.vertical ? p.y : p.x, root.ctx.thickness)
        }
    }
}
