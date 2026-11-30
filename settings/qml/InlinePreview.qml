import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

SettingGroup {
    id: root
    objectName: "inlinePreview"
    property string previewType: "wallpaper"
    property int revision: 0
    property real progress: 0
    property real toastProgress: 0
    property real osdProgress: 0
    property real volumeLevel: .2
    readonly property bool playing: wallpaperPlayback.running || notificationPlayback.running || osdPlayback.running
    readonly property string transition: { revision; return Store.value("wallpaper", "transition", "fade"); }
    readonly property int milliseconds: { revision; return Math.max(1, Store.value("wallpaper", "transitionDuration", .6) * 1000); }
    readonly property int toastDuration: { revision; return Store.value("notifications", "toastDuration", 4200); }
    readonly property string osdEdge: { revision; return Store.value("notifications", "osdPosition", "bottom"); }
    Connections { target: Store; function onChanged() { root.revision++; } }
    function play() {
        if (previewType === "wallpaper") wallpaperPlayback.restart();
        else notificationPlayback.restart();
    }
    // These animations only run following an explicit preview click. The app's
    // reduced-motion preference still suppresses automatic/decorative motion.
    SequentialAnimation {
        id: wallpaperPlayback
        PropertyAction { target: root; property: "progress"; value: 0 }
        NumberAnimation { target: root; property: "progress"; to: 1; duration: root.transition === "none" ? 0 : root.milliseconds; easing.type: Easing.InOutCubic }
    }
    SequentialAnimation {
        id: notificationPlayback
        PropertyAction { target: root; property: "toastProgress"; value: 0 }
        NumberAnimation { target: root; property: "toastProgress"; to: 1; duration: 160; easing.type: Easing.OutCubic }
        PauseAnimation { duration: Math.max(0, root.toastDuration - 160) }
        NumberAnimation { target: root; property: "toastProgress"; to: 0; duration: 180 }
    }
    SequentialAnimation {
        id: osdPlayback
        PropertyAction { target: root; property: "osdProgress"; value: 0 }
        PropertyAction { target: root; property: "volumeLevel"; value: .2 }
        ParallelAnimation {
            NumberAnimation { target: root; property: "osdProgress"; to: 1; duration: 160 }
            NumberAnimation { target: root; property: "volumeLevel"; to: .7; duration: 350; easing.type: Easing.OutCubic }
        }
        PauseAnimation { duration: 950 }
        NumberAnimation { target: root; property: "osdProgress"; to: 0; duration: 180 }
    }
    title: previewType === "wallpaper" ? "Transition illustration" : "Notification & volume previews"
    Rectangle {
        id: viewport
        Layout.fillWidth: true
        Layout.preferredHeight: 180
        color: Theme.deep
        radius: Theme.radius
        clip: true
        Rectangle {
            visible: root.previewType === "wallpaper"
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0; color: Theme.surface1 }
                GradientStop { position: 1; color: Theme.crust }
            }
            Label { anchors.centerIn: parent; text: "Wallpaper A"; color: Theme.text }
        }
        Rectangle {
            id: incoming
            objectName: "wallpaperPreviewFrame"
            visible: root.previewType === "wallpaper"
            width: viewport.width
            height: viewport.height
            // A local illustration of timing/direction; the renderer owns the
            // full water/shader effects used for actual wallpaper changes.
            readonly property bool slides: ["left", "right", "wipe"].includes(root.transition)
            opacity: slides || ["grow", "outer"].includes(root.transition) ? 1 : root.progress
            x: slides ? (1 - root.progress) * width * (root.transition === "left" ? -1 : 1) : 0
            scale: ["grow", "outer"].includes(root.transition) ? root.progress : 1
            gradient: Gradient {
                GradientStop { position: 0; color: Theme.accent }
                GradientStop { position: 1; color: Theme.surface0 }
            }
            Label { anchors.centerIn: parent; text: "Wallpaper B"; color: Theme.text }
        }
        Label {
            visible: root.previewType === "notifications" && root.toastProgress === 0 && root.osdProgress === 0
            anchors.centerIn: parent
            width: parent.width - 30
            text: "Play a notification or volume popup below."
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
            color: Theme.subtext
        }
        Rectangle {
            id: osd
            objectName: "osdPreviewPopup"
            visible: root.previewType === "notifications" && root.osdProgress > 0
            width: Math.min(180, viewport.width - 20)
            height: 30
            radius: 15
            color: Theme.surface0
            border.color: Theme.glow
            opacity: root.osdProgress
            x: root.osdEdge === "left" ? 10 : root.osdEdge === "right" ? viewport.width - width - 10 : (viewport.width - width) / 2
            y: (root.osdEdge === "top" ? 8 : root.osdEdge === "bottom" ? viewport.height - height - 8 : (viewport.height - height) / 2) + 8 * (1 - root.osdProgress)
            RowLayout {
                anchors.fill: parent
                anchors.margins: 8
                spacing: 8
                Rectangle {
                    Layout.fillWidth: true
                    height: 5
                    color: Theme.edge
                    Rectangle { width: parent.width * root.volumeLevel; height: parent.height; color: Theme.glow }
                }
                Label { text: Math.round(root.volumeLevel * 100) + "%"; color: Theme.text; font.pixelSize: Theme.captionSize }
            }
        }
        Rectangle {
            objectName: "notificationPreviewPopup"
            visible: root.previewType === "notifications" && root.toastProgress > 0
            x: (viewport.width - width) / 2
            y: (viewport.height - height) / 2 - 18 * (1 - root.toastProgress)
            width: Math.min(330, viewport.width - 30)
            height: 76 * Theme.textScale
            opacity: root.toastProgress
            color: Theme.surface0
            radius: Theme.groupRadius
            border.color: Theme.edge
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                Label { text: "Abyssal · Example notification"; color: Theme.text; font.bold: true; Layout.fillWidth: true; elide: Text.ElideRight }
                Label { text: "Dismisses after " + (root.toastDuration / 1000) + " seconds."; color: Theme.subtext; Layout.fillWidth: true; elide: Text.ElideRight }
            }
        }
    }
    Label {
        text: root.previewType === "wallpaper" ? "Local timing and direction preview. Explicit playback works with Reduce motion enabled." : "Local previews only; your system volume and notification history stay unchanged."
        color: Theme.subtext
        wrapMode: Text.WordWrap
        Layout.fillWidth: true
        font.pixelSize: Theme.captionSize
    }
    RowLayout {
        Layout.fillWidth: true
        ArchiveButton { objectName: "playInlinePreview"; text: root.previewType === "wallpaper" ? "Play preview" : "Play notification"; onClicked: root.play() }
        ArchiveButton { objectName: "playOsdPreview"; visible: root.previewType === "notifications"; text: "Play volume popup"; onClicked: osdPlayback.restart() }
        Item { Layout.fillWidth: true }
    }
}
