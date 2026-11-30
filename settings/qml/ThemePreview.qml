import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: root
    implicitHeight: 254
    radius: Theme.groupRadius
    border.color: Theme.edge
    gradient: Gradient {
        GradientStop { position: 0; color: Theme.backdropTop }
        GradientStop { position: 1; color: Theme.crust }
    }
    readonly property real panelOpacity: { Theme.revision; return Store.value("theme:" + Theme.themeId, "glass", 0.72); }
    readonly property real popupOpacity: { Theme.revision; return Store.value("theme:" + Theme.themeId, "glassStrong", 0.88); }
    readonly property real popupRadius: { Theme.revision; return Store.value("theme:" + Theme.themeId, "radius.popup", 22); }
    readonly property real controlRadius: { Theme.revision; return Store.value("theme:" + Theme.themeId, "radius.control", 16); }

    Rectangle {
        x: 12; y: 12; width: parent.width - 24; height: 26
        radius: Theme.square ? 3 : 13
        color: Theme.alpha(Theme.base, root.panelOpacity); border.color: Theme.edge
        Row {
            anchors.left: parent.left; anchors.leftMargin: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 5
            Repeater { model: 3; Rectangle { required property int index; width: index === 0 ? 18 : 5; height: 5; radius: 3; color: index === 0 ? Theme.accent : Theme.overlay } }
        }
        Label { anchors.centerIn: parent; text: "21:47"; font.pixelSize: Theme.captionSize; color: Theme.text }
        Label { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; text: "upd · ai · wi-fi"; font.pixelSize: 9 * Theme.textScale; color: Theme.subtext }
    }

    Rectangle {
        x: 16; y: 50; width: parent.width * 0.54; height: 158
        radius: Theme.square ? 3 : 8; color: Theme.base; border.color: Theme.accent
        Column {
            anchors.fill: parent; anchors.margins: 12; spacing: 7
            Label { text: "terminal · ~/abyssal"; color: Theme.subtext; font.pixelSize: 9 * Theme.textScale }
            Rectangle { width: parent.width; height: 1; color: Theme.edge }
            Label { text: "~ › git status"; color: Theme.cyan; font.pixelSize: Theme.captionSize }
            Label { text: "on branch main"; color: Theme.text; font.pixelSize: Theme.captionSize }
            Label { text: "modified: my-theme.json"; color: Theme.warn; font.pixelSize: 9 * Theme.textScale }
            Label { text: "✓ changes ready"; color: Theme.success; font.pixelSize: 9 * Theme.textScale }
            Row { spacing: 5; Repeater { model: [Theme.accent, Theme.cyan, Theme.rose, Theme.warn, Theme.danger, Theme.success]; Rectangle { required property color modelData; width: 12; height: 8; radius: 2; color: modelData } } }
        }
    }

    Rectangle {
        x: parent.width * 0.52; y: 56; width: parent.width * 0.44 - 12; height: 84
        radius: Math.min(14, root.popupRadius); color: Theme.alpha(Theme.surface0, root.popupOpacity); border.color: Theme.edge
        ColumnLayout {
            anchors.fill: parent; anchors.margins: 10; spacing: 5
            Label { text: "Update ready"; color: Theme.text; font.pixelSize: Theme.captionSize }
            Label { text: "12 packages · 84 MB"; color: Theme.subtext; font.pixelSize: 9 * Theme.textScale }
            Row {
                spacing: 5
                Rectangle { width: 48; height: 20; radius: Math.min(8, root.controlRadius); color: Theme.accent; Label { anchors.centerIn: parent; text: "Install"; color: Theme.crust; font.pixelSize: 9 * Theme.textScale } }
                Rectangle { width: 42; height: 20; radius: Math.min(8, root.controlRadius); color: Theme.surface1; Label { anchors.centerIn: parent; text: "Later"; color: Theme.text; font.pixelSize: 9 * Theme.textScale } }
            }
        }
    }

    Rectangle {
        x: parent.width * 0.54; y: 150; width: parent.width * 0.42 - 12; height: 58
        radius: Math.min(12, root.popupRadius); color: Theme.alpha(Theme.surface0, root.popupOpacity); border.color: Theme.edge
        Column {
            anchors { fill: parent; margins: 9 }
            spacing: 5
            Label { text: "ai usage · 5h & wk"; color: Theme.text; font.pixelSize: 9 * Theme.textScale }
            Rectangle { width: parent.width; height: 4; radius: 2; color: Theme.alpha(Theme.text, 0.14); Rectangle { width: parent.width * 0.56; height: 4; radius: 2; color: Theme.accent } }
            Rectangle { width: parent.width; height: 3; radius: 1.5; color: Theme.alpha(Theme.text, 0.14); Rectangle { width: parent.width * 0.34; height: 3; radius: 1.5; color: Theme.cyan } }
        }
    }

    Label { x: 12; anchors.bottom: parent.bottom; anchors.bottomMargin: 10; text: "LIVE PREVIEW · your palette, opacity & shape"; color: Theme.subtext; font.pixelSize: 9 * Theme.textScale }
}
