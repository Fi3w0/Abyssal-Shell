import QtQuick
import QtQuick.Controls

// Confirms staging the defaults for the controls on the current page.
Dialog {
    property string sectionTitle: ""
    anchors.centerIn: parent
    title: "Restore " + sectionTitle.toLowerCase() + " defaults?"
    modal: true
    standardButtons: Dialog.Ok | Dialog.Cancel
    Label { width: 420; text: "This stages defaults for the controls on this page. You can review, undo or discard the draft before saving."; wrapMode: Text.WordWrap; color: Theme.text }
}
