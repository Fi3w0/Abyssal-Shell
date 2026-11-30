import QtQuick
import QtQuick.Controls as C
import QtQuick.Layouts

C.ComboBox {
    id: control
    implicitHeight: Math.max(30, contentItem.implicitHeight + 12 * Theme.density)
    font.family: Theme.fontFamily
    font.pixelSize: Theme.captionSize
    leftPadding: 10
    rightPadding: 26
    opacity: enabled ? 1 : 0.5
    contentItem: Text {
        text: control.displayText
        font: control.font
        color: Theme.text
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
    indicator: Text {
        x: control.width - width - 10
        y: (control.height - height) / 2
        text: "⌄"
        color: Theme.subtext
        font.pixelSize: 13 * Theme.textScale
        rotation: control.popup.visible ? 180 : 0
        Behavior on rotation { NumberAnimation { duration: Theme.duration } }
    }
    background: Rectangle {
        color: Theme.deep
        radius: Theme.radius
        border.color: control.visualFocus ? Theme.glow : control.hovered ? Theme.glowEdge : Theme.edge
        border.width: control.visualFocus ? 2 : 1
    }
    wheelEnabled: false
    popup: C.Popup {
        id: menu
        y: control.height + 4
        width: Math.max(control.width, Math.min(360, control.Window.window ? control.Window.window.width - 30 : 360))
        height: Math.min(360, (control.Window.window ? control.Window.window.height - 70 : 360), body.implicitHeight + 16)
        padding: 8
        onOpened: { filter.text = ""; Qt.callLater(() => options.positionViewAtIndex(Math.max(0, control.currentIndex), ListView.Center)); }
        background: Rectangle { color: Theme.base; border.color: Theme.glowEdge; radius: Theme.radius }
        contentItem: ColumnLayout {
            id: body
            spacing: 6
            ArchiveTextField {
                id: filter
                visible: control.count > 8
                Layout.fillWidth: true
                placeholderText: "Filter choices…"
                Accessible.name: "Filter " + control.Accessible.name
                Keys.onDownPressed: options.forceActiveFocus()
            }
            ListView {
                id: options
                Layout.fillWidth: true
                Layout.fillHeight: true
                implicitHeight: Math.min(280, contentHeight)
                clip: true
                readonly property var indices: { const out = []; for (let i = 0; i < control.count; ++i) if (!filter.text || control.textAt(i).toLowerCase().includes(filter.text.toLowerCase())) out.push(i); return out; }
                model: indices
                currentIndex: Math.max(0, indices.indexOf(control.currentIndex))
                C.ScrollBar.vertical: C.ScrollBar {}
                delegate: C.ItemDelegate {
                    required property int modelData
                    width: options.width
                    height: 34 * Theme.density
                    text: control.textAt(modelData)
                    highlighted: control.currentIndex === modelData
                    font: control.font
                    contentItem: Text { text: parent.text; color: parent.highlighted ? Theme.glow : Theme.text; font: control.font; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
                    background: Rectangle { color: parent.highlighted || parent.hovered ? Theme.glowSoft : "transparent"; radius: Theme.radius }
                    onClicked: { control.currentIndex = modelData; control.activated(modelData); menu.close(); }
                }
                Keys.onReturnPressed: { if (currentIndex >= 0 && currentIndex < indices.length) { control.currentIndex = indices[currentIndex]; control.activated(control.currentIndex); menu.close(); } }
                Keys.onEscapePressed: menu.close()
            }
            C.Label { visible: !options.count; text: "No matching choices"; color: Theme.subtext }
        }
    }

}
