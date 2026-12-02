import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Breadcrumb, title, description and reset action above the current page.
ColumnLayout {
    id: header
    property string page: ""
    property string hall: ""
    property string title: ""
    property bool resetAvailable: false
    signal resetRequested()
    spacing: 5
    Label { text: header.hall + " › " + header.title.toLowerCase(); color: Theme.subtext; font.pixelSize: Theme.captionSize }
    RowLayout {
        Layout.fillWidth: true
        Label { text: header.title; color: Theme.text; font.pixelSize: 26 * Theme.textScale; font.weight: Font.ExtraBold; font.letterSpacing: -0.5; Layout.fillWidth: true; wrapMode: Text.WordWrap }
        ArchiveButton { visible: header.resetAvailable; text: "Restore page defaults…"; onClicked: header.resetRequested() }
    }
    Label {
        text: header.page === "rules" ? "Choose which windows a rule matches and what it changes." : header.page === "files" ? "Search your config files, jump to a matching line, then edit in place." : header.page === "appLook" ? "Shape the water, light and surfaces. One accent follows the whole desktop." : (Store.desktopPages.find(p => p.id === header.page) || {}).description || "Choose your preferences, then save your changes."
        color: Theme.subtext
        font.pixelSize: Theme.captionSize
        wrapMode: Text.WordWrap
        Layout.fillWidth: true
    }
}
