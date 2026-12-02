import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Countdown asking whether to keep a just-applied display arrangement.
Dialog {
    anchors.centerIn: parent
    modal: true
    visible: Store.displayCountdown > 0
    title: "Keep this display arrangement?"
    closePolicy: Popup.NoAutoClose
    contentItem: ColumnLayout {
        Label { text: "Reverting in " + Store.displayCountdown + " seconds"; color: Theme.text }
        RowLayout {
            ArchiveButton { text: "Revert now"; onClicked: Store.revertDisplays() }
            ArchiveButton { text: "Keep in draft"; highlighted: true; onClicked: Store.keepDisplays() }
        }
    }
}
