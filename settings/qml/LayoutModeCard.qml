import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// One layout-mode card for Desktop → Layout. It intentionally looks like a
// compact desktop tile rather than a generic button: a small diagram, the
// mode name, what it means, the current shortcut (if one exists), and a clear
// active state.
Button {
    id: control

    property string mode: "scroll"
    property string title: ""
    property string hint: ""
    property string shortcut: ""
    property bool active: false
    signal activated()

    implicitHeight: 92 * Theme.density
    padding: 12 * Theme.density
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Accessible.name: title
    Accessible.description: hint
    onClicked: activated()

    contentItem: RowLayout {
        anchors.fill: parent
        spacing: 12 * Theme.density

        Item {
            Layout.preferredWidth: 66 * Theme.density
            Layout.preferredHeight: 50 * Theme.density
            Layout.alignment: Qt.AlignVCenter

            Repeater {
                model: 3
                Rectangle {
                    required property int index
                    readonly property bool floating: control.mode === "classic-floating"
                    readonly property bool tiling: control.mode === "classic-tiling"
                    readonly property bool ocean: control.mode === "ocean"
                    readonly property bool scroll: control.mode === "scroll"

                    x: scroll ? index * (parent.width / 3)
                        : ocean ? index * parent.width * 0.22
                        : tiling && index > 0 ? parent.width * 0.58
                        : floating ? index * parent.width * 0.16
                        : 0
                    y: ocean ? index * parent.height * 0.17
                        : tiling && index > 0 ? index === 1 ? 0 : parent.height * 0.5
                        : floating ? index * parent.height * 0.13
                        : 0
                    width: scroll ? parent.width / 3 - 3
                        : ocean ? parent.width * 0.58
                        : tiling ? (index === 0 ? parent.width * 0.55 : parent.width * 0.40)
                        : floating ? parent.width * 0.66
                        : parent.width
                    height: scroll ? parent.height
                        : ocean ? parent.height * 0.58
                        : tiling ? (index === 0 ? parent.height : parent.height * 0.47)
                        : floating ? parent.height * 0.63
                        : parent.height
                    radius: 3
                    color: control.active
                        ? (index === 0 ? Theme.glowSoft : Theme.glass)
                        : Theme.glass
                    border.width: 1
                    border.color: control.active ? Theme.glowEdge : Theme.edge
                    opacity: floating && index < 2 ? 0.82 : 1
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 3 * Theme.density

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Label {
                    text: control.title
                    color: control.active ? Theme.glow : Theme.text
                    font.pixelSize: Theme.bodySize
                    font.bold: true
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }
                Rectangle {
                    visible: control.active
                    implicitWidth: activeLabel.implicitWidth + 12
                    implicitHeight: 19
                    radius: height / 2
                    color: Theme.glowSoft
                    border.width: 1
                    border.color: Theme.glowEdge
                    Label {
                        id: activeLabel
                        anchors.centerIn: parent
                        text: "Current"
                        color: Theme.glow
                        font.pixelSize: 9 * Theme.textScale
                        font.bold: true
                    }
                }
            }

            Label {
                Layout.fillWidth: true
                text: control.hint
                color: Theme.subtext
                font.pixelSize: 10 * Theme.textScale
                wrapMode: Text.WordWrap
                elide: Text.ElideRight
                maximumLineCount: 2
            }

            Label {
                Layout.fillWidth: true
                text: control.shortcut.length > 0 ? "⌨ " + control.shortcut : "No shortcut · set one in Shortcuts"
                color: control.shortcut.length > 0 ? Theme.subtext : Theme.overlay
                font.pixelSize: 9 * Theme.textScale
                elide: Text.ElideRight
            }
        }
    }

    background: Rectangle {
        radius: Theme.radius
        color: control.active ? Theme.glowSoft : control.hovered ? Theme.glass : Theme.deep
        border.width: control.active || control.visualFocus ? 2 : 1
        border.color: control.active || control.visualFocus ? Theme.glow
            : control.hovered ? Theme.glowEdge : Theme.edge
        Behavior on color { ColorAnimation { duration: Theme.duration } }
        Behavior on border.color { ColorAnimation { duration: Theme.duration } }
    }
}
