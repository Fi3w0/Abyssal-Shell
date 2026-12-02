import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import "../components"
import "../services"

// Quick settings header: avatar, name and uptime, then lock, edit,
// settings and power buttons.
RowLayout {
    id: header
    // Saved icon spec for the avatar when no profile image is set.
    property string icon: ""
    property bool editing: false
    required property string screenName
    signal editToggled()

    spacing: 12
    // Click (any time) to pick an image; right click
    // goes back to the Abyssal mark.
    Rectangle {
        implicitWidth: 38
        implicitHeight: 38
        radius: 19
        color: Theme.alpha(Theme.cyan, 0.08)
        border.width: 1
        border.color: avatarArea.containsMouse ? Theme.alpha(Theme.cyan, 0.6) : Theme.alpha(Theme.text, 0.12)
        id: avatar
        readonly property string spec: Profile.avatar ? "file:" + Profile.avatar : header.icon || "builtin:logo"
        readonly property bool image: spec.startsWith("file:")
        // An imported image fills the circle, cropped to fit.
        ClippingRectangle {
            visible: avatar.image
            anchors.fill: parent
            radius: width / 2
            color: "transparent"
            Image {
                anchors.fill: parent
                source: avatar.image ? "file://" + avatar.spec.slice(5).split("/").map(encodeURIComponent).join("/") : ""
                sourceSize.width: 96
                sourceSize.height: 96
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                smooth: true
                mipmap: true
            }
        }
        // The ring again, over the image.
        Rectangle {
            visible: avatar.image
            anchors.fill: parent
            radius: width / 2
            color: "transparent"
            border.width: 1
            border.color: avatar.border.color
        }
        CustomIcon {
            visible: !avatar.image
            anchors.centerIn: parent
            spec: avatar.spec
            size: 22
            tint: Theme.cyan
        }
        Rectangle {
            visible: avatarArea.containsMouse
            anchors { right: parent.right; bottom: parent.bottom; margins: -2 }
            width: 14; height: 14; radius: 7
            color: Theme.base
            border.width: 1
            border.color: Theme.alpha(Theme.text, 0.18)
            Icon { anchors.centerIn: parent; name: "pencil"; size: 8; color: Theme.text }
        }
        MouseArea {
            id: avatarArea
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) {Profile.setAvatar(""); PanelLayout.setQuickMenuField("header", "icon", "")}
                else Shell.pickHeaderIcon()
            }
        }
    }
    ColumnLayout {
        spacing: 0
        Layout.fillWidth: true
        Text {
            text: Profile.displayName
            color: Theme.text
            font { family: Theme.font; pixelSize: 13; weight: Font.Medium }
        }
        Text {
            readonly property int mins: Math.floor(SystemInfo.uptimeSec / 60)
            text: "up " + (mins >= 60 ? Math.floor(mins / 60) + "h " : "") + (mins % 60) + "m · TideWM"
            color: Theme.overlay
            font { family: Theme.font; pixelSize: 11 }
        }
    }
    BarButton { implicitWidth: 30; implicitHeight: 30; icon: "lock"; iconSize: 14; onClicked: Shell.lock() }
    BarButton { implicitWidth: 30; implicitHeight: 30; icon: "sliders"; iconSize: 14; active: header.editing; onClicked: header.editToggled() }
    BarButton { implicitWidth: 30; implicitHeight: 30; icon: "settings"; iconSize: 14; onClicked: Shell.settings() }
    BarButton { implicitWidth: 30; implicitHeight: 30; icon: "power"; iconSize: 14; iconColor: Theme.danger; onClicked: Shell.togglePower(header.screenName) }
}
