import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Muted wrapping paragraph used under page controls.
Label {
    color: Theme.subtext
    wrapMode: Text.WordWrap
    Layout.fillWidth: true
    font.pixelSize: Theme.bodySize
}
