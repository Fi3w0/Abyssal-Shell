import QtQuick
import QtQuick.Layouts
import "../components"
import "../services"

// A quick settings toggle tile: click toggles, › opens its page.
Rectangle {
    id: tile
    // From QuickTileInfo: icon or glyph, title, detail, on, accent, page, action.
    required property var info
    // 1×1 shows icon over label; wider shows title, state and ›.
    required property bool small
    signal pageRequested(string page)

    readonly property bool usable: info.available !== false || info.setup === true
    readonly property color tint: info.on ? info.accent : Theme.subtext
    opacity: info.available !== false ? 1 : info.setup ? 0.7 : 0.4
    radius: Theme.archiveRadius
    color: tileArea.containsMouse ? Theme.hover : Theme.archiveDeep
    border.width: 1
    border.color: info.on ? Theme.alpha(info.accent, 0.45) : Theme.hairline
    Behavior on border.color { ColorAnimation { duration: Theme.anim } }

    Rectangle {
        visible: tile.info.on
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom; topMargin: 7; bottomMargin: 7 }
        width: 2
        radius: 1
        color: tile.info.accent
    }

    // Soft light from the icon side when on.
    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        opacity: tile.info.on ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.anim } }
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Theme.alpha(tile.info.accent, 0.14) }
            GradientStop { position: 0.75; color: "transparent" }
        }
    }

    MouseArea {
        id: tileArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: tile.usable ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: if (tile.usable && tile.info.action) tile.info.action()
    }

    // 1×1: icon over a small label.
    Column {
        visible: tile.small
        anchors.centerIn: parent
        spacing: 5
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 18; height: 18
            Icon { anchors.centerIn: parent; visible: !tile.info.glyph; name: tile.info.icon || "square"; size: 17; stroke: 1.7; color: tile.tint }
            Text { anchors.centerIn: parent; visible: !!tile.info.glyph; text: tile.info.glyph || ""; color: tile.tint; font { family: Theme.font; pixelSize: 11; weight: Font.DemiBold; letterSpacing: 0.6 } }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(implicitWidth, tile.width - 8)
            text: tile.info.short || tile.info.title
            color: tile.info.on ? tile.info.accent : Theme.subtext
            elide: Text.ElideRight
            font { family: Theme.font; pixelSize: 10 }
        }
    }

    // 2×1: icon, title and state, optional ›.
    RowLayout {
        visible: !tile.small
        anchors { fill: parent; leftMargin: 13; rightMargin: tile.info.page ? 0 : 12 }
        spacing: 11
        Item {
            implicitWidth: 18; implicitHeight: 18
            Icon { anchors.centerIn: parent; visible: !tile.info.glyph; name: tile.info.icon || "square"; size: 17; stroke: 1.7; color: tile.tint }
            Text { anchors.centerIn: parent; visible: !!tile.info.glyph; text: tile.info.glyph || ""; color: tile.tint; font { family: Theme.font; pixelSize: 11; weight: Font.DemiBold; letterSpacing: 0.6 } }
        }
        ColumnLayout {
            spacing: 0
            Layout.fillWidth: true
            Text {
                text: tile.info.title
                color: Theme.text
                elide: Text.ElideRight
                font { family: Theme.font; pixelSize: 12 }
                Layout.fillWidth: true
            }
            Text {
                text: tile.info.detail
                color: tile.info.on ? Theme.alpha(tile.info.accent, 0.75) : Theme.overlay
                elide: Text.ElideRight
                font { family: Theme.font; pixelSize: 10 }
                Layout.fillWidth: true
            }
        }
        Item {
            visible: !!tile.info.page
            Layout.fillHeight: true
            implicitWidth: 34
            Rectangle {
                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                width: 1
                height: parent.height - 24
                color: Theme.alpha(Theme.text, 0.07)
            }
            Icon {
                anchors.centerIn: parent
                name: "chevron-right"
                size: 13
                color: chevArea.containsMouse ? Theme.text : Theme.overlay
            }
            MouseArea {
                id: chevArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: tile.pageRequested(tile.info.page)
            }
        }
    }
}
