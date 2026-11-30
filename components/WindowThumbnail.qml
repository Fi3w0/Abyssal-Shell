import QtQuick
import Quickshell.Wayland

// The same foreign-toplevel capture path used by Alt+Tab. Instantiated only
// while a preview card is visible, so hidden task popups retain no captures.
Item {
    id: root
    property var window: null
    property string iconName: ""
    readonly property bool hasContent: capture.hasContent
    ScreencopyView {
        id: capture
        anchors.fill: parent
        captureSource: root.window
        live: root.visible
        constraintSize: Qt.size(root.width, root.height)
    }
    AppIcon { anchors.centerIn: parent; visible: !capture.hasContent; iconName: root.iconName; implicitSize: 36 }
}
