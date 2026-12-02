import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Bottom bar: draft status, undo/redo, review, discard and save.
Rectangle {
    id: saveBar
    property bool saveFailed: false
    signal reviewRequested()
    signal discardRequested()
    signal saveRequested()
    Layout.preferredHeight: saveFailed ? 64 : 52
    color: Theme.bar
    Rectangle { width: parent.width; height: 1; color: Theme.edge }
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 22
        anchors.rightMargin: 22
        spacing: 12
        Rectangle { width: 6; height: 6; radius: 3; color: saveBar.saveFailed ? Theme.danger : Store.dirtyCount ? Theme.warn : Theme.success }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3
            Label { text: saveBar.saveFailed ? "Couldn’t save changes" : Store.dirtyCount ? "Unsaved changes" : "Changes saved"; color: Theme.text; font.pixelSize: Theme.captionSize }
            Label { visible: saveBar.saveFailed; text: Store.message; color: Theme.subtext; font.pixelSize: Theme.captionSize; Layout.fillWidth: true; elide: Text.ElideMiddle }
        }
        ArchiveButton { text: "Undo"; enabled: Store.canUndo; onClicked: Store.undo() }
        ArchiveButton { text: "Redo"; enabled: Store.canRedo; onClicked: Store.redo() }
        ArchiveButton { text: "Review (" + Store.dirtyCount + ")"; visible: Store.dirtyCount > 0; onClicked: saveBar.reviewRequested() }
        Label { visible: !Store.dirtyCount; text: "Ctrl+F  Search"; color: Theme.subtext; font.pixelSize: Theme.captionSize }
        ArchiveButton { text: "Discard"; visible: Store.dirtyCount > 0; onClicked: saveBar.discardRequested() }
        ArchiveButton { objectName: "saveChanges"; text: "Save changes"; visible: Store.dirtyCount > 0; highlighted: true; onClicked: saveBar.saveRequested() }
    }
}
