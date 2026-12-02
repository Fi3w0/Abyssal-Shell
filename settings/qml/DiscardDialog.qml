import QtQuick
import QtQuick.Controls

// Confirms throwing away the draft, either on close or on reload.
Dialog {
    property bool closing: false
    anchors.centerIn: parent
    title: closing ? "Close with unsaved changes?" : "Discard unsaved changes?"
    modal: true
    standardButtons: Dialog.Discard | Dialog.Cancel
    Label {
        text: "Your saved configuration will stay as it is."
    }
}
