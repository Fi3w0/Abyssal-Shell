import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import "../components"
import "../components/Icons.js" as Icons
import "../services"

// Drowned Archive notification toasts for one monitor: ocean glass, diagonal
// corner brackets, lit urgency edge, top metadata bar, centered icon well,
// crisp mono typography, and a hover-pausable bottom timeout bar. Every colour
// derives from Theme tokens.
PanelWindow {
    id: root

    required property string output

    WlrLayershell.namespace: "abyssal-toast"
    WlrLayershell.layer: WlrLayer.Overlay

    anchors.top: true
    anchors.right: true
    margins.top: 10
    margins.right: 10
    exclusiveZone: 0
    implicitWidth: 348
    implicitHeight: 660
    color: "transparent"
    visible: toastModel.count > 0
    mask: Region { item: col }

    ListModel { id: toastModel }

    function close(tid) {
        for (let i = 0; i < toastModel.count; i++)
            if (toastModel.get(i).tid === tid) { toastModel.setProperty(i, "closing", true); break }
    }

    Connections {
        target: Notifications
        function onToast(item) {
            const here = root.output
            const target = Tide.focusedOutput !== "" ? Tide.focusedOutput : (Quickshell.screens[0]?.name ?? "")
            if (here !== target) return
            for (let i = 0; i < toastModel.count; i++) {
                const t = toastModel.get(i)
                if (!t.closing && t.app === item.app && t.title === item.title && t.body === item.body) {
                    toastModel.setProperty(i, "tid", item.nid)
                    toastModel.setProperty(i, "clickable", item.hasDefault)
                    toastModel.setProperty(i, "image", item.image || "")
                    toastModel.setProperty(i, "urgency", item.urgency || "normal")
                    toastModel.setProperty(i, "category", String(item.notification?.hints?.category || ""))
                    toastModel.setProperty(i, "actions", JSON.stringify((item.actions || []).slice(0, 3)))
                    toastModel.setProperty(i, "repeats", t.repeats + 1)
                    return
                }
            }
            toastModel.append({
                tid: item.nid, app: item.app, title: item.title, body: item.body, icon: item.icon || "",
                urgency: item.urgency || "normal", closing: false, repeats: 1, clickable: item.hasDefault,
                image: item.image || "", category: String(item.notification?.hints?.category || ""),
                actions: JSON.stringify((item.actions || []).slice(0, 3))
            })
            while (toastModel.count > Notifications.maxToasts) toastModel.remove(0)
        }
    }

    Column {
        id: col
        anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 4 }
        spacing: 8
        move: Transition { NumberAnimation { properties: "y"; duration: 220; easing.type: Easing.OutCubic } }

        Repeater {
            model: toastModel
            delegate: Item {
                id: toast
                required property var model
                required property int index
                property bool entered: false

                readonly property bool critical: model.urgency === "critical"
                readonly property bool low: model.urgency === "low"
                readonly property bool hasMedia: model.image !== "" && (model.category.includes("screenshot") || model.app.toLowerCase().includes("screenshot"))
                readonly property color signalColor: critical ? Theme.rose
                    : low ? Theme.overlay
                    : hasMedia ? Theme.cyan
                    : Theme.accent
                readonly property bool builtinIcon: !!(model.icon && Icons.paths[model.icon])
                readonly property real durationMs: critical ? Math.max(Notifications.toastDuration, 8000) : Notifications.toastDuration
                property real progress: 1.0

                width: col.width
                height: cardCol.implicitHeight + 22
                opacity: model.closing ? 0 : (entered ? 1 : 0)
                x: model.closing ? width + 28 : (entered ? 0 : 18)

                Component.onCompleted: {
                    entered = true
                    countdown.restart()
                }
                Behavior on x { NumberAnimation { duration: 220; easing.type: toast.model.closing ? Easing.InCubic : Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: toast.model.closing ? 180 : 240; easing.type: toast.model.closing ? Easing.InCubic : Easing.OutCubic } }

                readonly property int repeats: model.repeats
                onRepeatsChanged: {
                    progress = 1.0
                    countdown.restart()
                }

                // Visual + functional countdown bar: pauses cleanly while hovered.
                NumberAnimation {
                    id: countdown
                    target: toast
                    property: "progress"
                    from: 1.0
                    to: 0.0
                    duration: toast.durationMs
                    paused: running && (hover.containsMouse || toast.model.closing)
                    onFinished: if (!toast.model.closing) root.close(toast.model.tid)
                }

                Timer {
                    interval: 240
                    running: toast.model.closing
                    onTriggered: if (toast.index >= 0 && toast.index < toastModel.count) toastModel.remove(toast.index)
                }

                ArchiveFrame {
                    anchors.fill: parent
                    ocean: true
                    shaft: true
                    corners: true
                    cornerLength: 10
                    cornerColor: toast.signalColor
                    border.color: toast.critical ? Theme.alpha(toast.signalColor, 0.36) : Theme.hairline
                }

                // Lit left urgency strip.
                Rectangle {
                    anchors { left: parent.left; top: parent.top; bottom: parent.bottom; topMargin: 12; bottomMargin: 12 }
                    width: toast.critical ? 3 : 2
                    radius: 1
                    color: toast.signalColor
                }

                // Click body to trigger default action (open app / Updates table).
                MouseArea {
                    id: hover
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: toast.model.clickable ? Qt.LeftButton : Qt.NoButton
                    cursorShape: toast.model.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: { Notifications.invoke(toast.model.tid, "default"); root.close(toast.model.tid) }
                }

                ColumnLayout {
                    id: cardCol
                    anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 13; rightMargin: 11; topMargin: 9 }
                    spacing: 8

                    // Compact top metadata bar.
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: (toast.model.app || qsTr("ABYSSAL")).toUpperCase() + (toast.critical ? qsTr(" · CRITICAL") : "")
                            color: toast.signalColor
                            font { family: Theme.monoFont; pixelSize: 10; bold: true; letterSpacing: 1.1 }
                        }

                        Rectangle {
                            visible: toast.model.repeats > 1
                            Layout.alignment: Qt.AlignVCenter
                            implicitWidth: repeatText.implicitWidth + 10
                            implicitHeight: 16
                            radius: 4
                            color: Theme.alpha(toast.signalColor, 0.16)
                            border.width: 1
                            border.color: Theme.alpha(toast.signalColor, 0.36)
                            Text {
                                id: repeatText
                                anchors.centerIn: parent
                                text: "×" + toast.model.repeats
                                color: toast.signalColor
                                font { family: Theme.monoFont; pixelSize: 9; bold: true }
                            }
                        }

                        Text {
                            text: hover.containsMouse ? qsTr("paused") : qsTr("now")
                            color: Theme.overlay
                            font { family: Theme.monoFont; pixelSize: 10 }
                        }

                        ArchiveActionButton {
                            icon: "x"
                            iconSize: 11
                            implicitWidth: 22
                            implicitHeight: 20
                            Accessible.name: qsTr("Dismiss notification")
                            onClicked: root.close(toast.model.tid)
                        }
                    }

                    Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }

                    // Icon well + text + optional preview + action buttons.
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        ClippingRectangle {
                            Layout.alignment: Qt.AlignTop
                            implicitWidth: 34
                            implicitHeight: 34
                            radius: Theme.archiveRadius
                            color: toast.critical ? Theme.alpha(Theme.rose, 0.12) : Theme.archiveDeep
                            border.width: 1
                            border.color: Theme.alpha(toast.signalColor, 0.34)

                            NotificationPicture {
                                id: picture
                                anchors.fill: parent
                                source: toast.model.image
                                category: toast.model.category
                                visible: compact
                            }

                            AppIcon {
                                id: appIcon
                                anchors.centerIn: parent
                                implicitSize: 19
                                iconName: toast.builtinIcon ? "" : toast.model.icon
                                visible: !picture.compact && !toast.builtinIcon && status === Image.Ready
                            }

                            Icon {
                                anchors.centerIn: parent
                                visible: !picture.compact && (toast.builtinIcon || !appIcon.visible)
                                name: toast.builtinIcon ? toast.model.icon : "bell"
                                size: 16
                                color: toast.signalColor
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3

                            Text {
                                Layout.fillWidth: true
                                text: toast.model.title
                                color: Theme.text
                                font { family: Theme.monoFont; pixelSize: 12; bold: true }
                                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                                maximumLineCount: 2
                                elide: Text.ElideRight
                            }

                            Text {
                                visible: text !== ""
                                Layout.fillWidth: true
                                text: toast.model.body
                                textFormat: Text.PlainText
                                color: Theme.subtext
                                font { family: Theme.monoFont; pixelSize: 11 }
                                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                                maximumLineCount: 2
                                elide: Text.ElideRight
                            }

                            ClippingRectangle {
                                visible: picture.status === Image.Ready && !picture.compact && pic.status === Image.Ready
                                Layout.fillWidth: true
                                Layout.topMargin: 5
                                Layout.preferredHeight: visible ? picture.previewHeight(width, 148) : 0
                                radius: Theme.archiveRadius
                                color: Theme.archiveDeep
                                border.width: 1
                                border.color: Theme.hairline
                                Image {
                                    id: pic
                                    anchors.fill: parent
                                    source: picture.status === Image.Ready && !picture.compact ? toast.model.image : ""
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                    sourceSize.width: Math.ceil(width * (Screen.devicePixelRatio || 1))
                                    sourceSize.height: Math.ceil(148 * (Screen.devicePixelRatio || 1))
                                    mipmap: true
                                }
                            }

                            Flow {
                                readonly property var acts: { try { return JSON.parse(toast.model.actions || "[]") } catch (e) { return [] } }
                                visible: acts.length > 0
                                Layout.fillWidth: true
                                Layout.topMargin: 5
                                spacing: 6
                                Repeater {
                                    model: parent.acts
                                    delegate: ArchiveActionButton {
                                        required property var modelData
                                        required property int index
                                        text: modelData.text
                                        checked: index === 0
                                        implicitHeight: 26
                                        horizontalPadding: 10
                                        onClicked: { Notifications.invoke(toast.model.tid, modelData.id); root.close(toast.model.tid) }
                                    }
                                }
                            }
                        }
                    }
                }

                // Bottom timeout hairline bar.
                Rectangle {
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 2; rightMargin: 2; bottomMargin: 1 }
                    height: 2
                    radius: 1
                    color: Theme.alpha(Theme.text, 0.06)
                    Rectangle {
                        width: parent.width * Math.max(0, Math.min(1, toast.progress))
                        height: parent.height
                        radius: 1
                        color: toast.signalColor
                    }
                }
            }
        }
    }
}
