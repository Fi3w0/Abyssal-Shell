import QtQuick
import QtQuick.Layouts
import "../services"

// Accent uppercase title with a hairline rule filling the rest of the row.
RowLayout {
    id: header
    property string title: ""
    Layout.fillWidth: true
    spacing: 8
    Text {
        text: header.title.toUpperCase()
        color: Theme.accent
        font { family: Theme.monoFont; pixelSize: 10; bold: true; letterSpacing: 1.2 }
    }
    Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }
}
