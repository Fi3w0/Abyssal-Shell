import QtQuick
import Quickshell
import Quickshell.Widgets
import "../services"

// A tray item's DBus menu in Abyssal style. Submenus drill down in place
// with a Back row. grabFocus closes it when you click anywhere else.
PopupWindow {
    id: pop

    required property var handle

    property var stack: []
    property var current: handle
    function enter(h) { stack = stack.concat([h]); current = h }
    function back() { stack = stack.slice(0, -1); current = stack.length ? stack[stack.length - 1] : pop.handle }
    // Reset after the event that closed it, never while Qt is still
    // delivering that click to the rows this reset destroys.
    onVisibleChanged: if (!visible) Qt.callLater(() => { if (!pop.visible) { pop.stack = []; pop.current = pop.handle } })

    grabFocus: true
    implicitWidth: 248
    implicitHeight: bg.implicitHeight
    color: "transparent"

    QsMenuOpener { id: opener; menu: pop.current }

    // Accept every button: Qt (6.8+) turns a click nothing accepted into a
    // context-menu event, and delivering that while the popup's items are
    // being torn down crashed in QQuickItem::mapToScene.
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

    ArchiveFrame {
        id: bg
        anchors.fill: parent
        implicitHeight: col.implicitHeight + 12
        ocean: true
        shaft: false
        corners: true
        cornerLength: 8
        radius: Theme.archiveGroupRadius
        border.color: Theme.archiveGlowEdge

        Column {
            id: col
            anchors { top: parent.top; left: parent.left; right: parent.right; margins: 6 }
            spacing: 1

            MenuRow {
                visible: pop.stack.length > 0
                leading: "chevron-left"
                leadingColor: Theme.accent
                label: "Back"
                labelColor: Theme.subtext
                onActivated: pop.back()
            }

            Repeater {
                model: opener.children

                delegate: Item {
                    id: row
                    required property var modelData
                    width: col.width
                    height: modelData.isSeparator ? 9 : 32

                    Rectangle {
                        visible: row.modelData.isSeparator
                        anchors.centerIn: parent
                        width: parent.width - 14
                        height: 1
                        color: Theme.alpha(Theme.text, 0.10)
                    }

                    MenuRow {
                        visible: !row.modelData.isSeparator
                        enabled: row.modelData.enabled
                        leading: row.modelData.buttonType !== 0 ? (row.modelData.checkState !== 0 ? "check" : "square") : ""
                        leadingColor: Theme.success
                        iconSource: row.modelData.buttonType === 0 ? row.modelData.icon : ""
                        label: (row.modelData.text || "").replace(/_(.)/g, "$1")
                        trailing: row.modelData.hasChildren ? "chevron-right" : ""
                        onActivated: {
                            if (row.modelData.hasChildren) {
                                pop.enter(row.modelData)
                            } else {
                                row.modelData.triggered()
                                pop.visible = false
                            }
                        }
                    }
                }
            }
        }
    }

    component MenuRow: Rectangle {
        id: mr
        property string leading: ""
        property color  leadingColor: Theme.subtext
        property string iconSource: ""
        property string label: ""
        property color  labelColor: Theme.text
        property string trailing: ""
        signal activated()

        width: col.width
        height: 30
        radius: Theme.archiveRadius - 1
        color: ma.containsMouse && enabled ? Theme.accentSoft : "transparent"

        Row {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 9

            Item {
                width: 16
                height: parent.height
                Icon {
                    anchors.centerIn: parent
                    visible: mr.leading !== ""
                    name: mr.leading
                    size: 14
                    color: mr.leadingColor
                }
                HiDpiIcon {
                    anchors.centerIn: parent
                    visible: mr.leading === "" && mr.iconSource !== ""
                    implicitSize: 16
                    source: mr.iconSource
                }
            }

            Text {
                width: parent.width - 16 - 9 - (mr.trailing !== "" ? 23 : 0)
                anchors.verticalCenter: parent.verticalCenter
                text: mr.label
                color: mr.enabled ? mr.labelColor : Theme.overlay
                font { family: Theme.font; pixelSize: 12 }
                elide: Text.ElideRight
            }

            Icon {
                visible: mr.trailing !== ""
                anchors.verticalCenter: parent.verticalCenter
                name: mr.trailing
                size: 13
                color: Theme.subtext
            }
        }

        MouseArea {
            id: ma
            anchors.fill: parent
            hoverEnabled: true
            enabled: mr.enabled
            cursorShape: Qt.PointingHandCursor
            onClicked: mr.activated()
        }
    }
}
