import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Client-side title bar: drag to move, back button, title and window buttons.
Rectangle {
    id: bar
    property bool canGoBack: false
    property string sectionTitle: ""
    property bool maximized: false
    property bool hideOnMinimize: false
    signal back()
    signal moveRequested()
    signal minimizeRequested()
    signal maximizeToggled()
    signal closeRequested()
    height: 44
    color: Theme.bar
    Item {
        anchors.fill: parent
        anchors.leftMargin: 50
        anchors.rightMargin: 120
        DragHandler { target: null; onActiveChanged: if (active) bar.moveRequested() }
        TapHandler { onDoubleTapped: bar.maximizeToggled() }
    }
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 8
        spacing: 8
        WindowButton { symbol: "back"; text: "Back"; enabled: bar.canGoBack; onClicked: bar.back() }
        Label { text: "abyssal"; color: Theme.text; font.bold: true; font.letterSpacing: 0.5 }
        Label { text: "· settings — " + bar.sectionTitle.toLowerCase(); color: Theme.subtext; font.pixelSize: Theme.captionSize; Layout.fillWidth: true; elide: Text.ElideRight }
        WindowButton { objectName: "minimizeWindow"; symbol: "minimize"; text: bar.hideOnMinimize ? "Minimize · reopen Settings to restore" : "Minimize"; onClicked: bar.minimizeRequested() }
        WindowButton { symbol: bar.maximized ? "restore" : "maximize"; text: bar.maximized ? "Restore" : "Maximize"; onClicked: bar.maximizeToggled() }
        WindowButton { symbol: "close"; text: "Close"; destructive: true; onClicked: bar.closeRequested() }
    }
    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.edge }
}
