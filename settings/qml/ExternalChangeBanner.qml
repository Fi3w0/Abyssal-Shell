import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Warns that another app changed the config while a draft is open.
RowLayout {
    id: banner
    signal reloadRequested()
    visible: Store.externalChange
    Label { text: "Settings changed in another app. Your unsaved changes are kept."; color: Theme.warn; font.pixelSize: Theme.captionSize; wrapMode: Text.WordWrap; Layout.fillWidth: true }
    ArchiveButton { text: "Reload"; onClicked: banner.reloadRequested() }
}
