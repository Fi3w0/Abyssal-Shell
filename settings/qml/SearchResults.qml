import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
Popup {
    id: root
    property string query: ""
    property int revision: 0
    property var history: Store.searchHistory()
    readonly property var results: { revision; return query.trim() ? Store.findSettings(query) : []; }
    signal chosen(var row)
    signal recalled(string query)
    signal files(string query)
    padding: 12
    width: Math.min(580, Overlay.overlay ? Overlay.overlay.width - 40 : 580)
    height: Math.min(500, contentItem.implicitHeight + 24)
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    background: Rectangle { color: Theme.base; border.color: Theme.glowEdge; radius: Theme.radius }
    Connections { target: Store; function onChanged() { root.revision++; } }
    onOpened: history = Store.searchHistory()
    contentItem: ColumnLayout {
        spacing: 6
        RowLayout {
            Label { text: root.query ? root.results.length + " settings found" : "Recent searches"; color: Theme.subtext; Layout.fillWidth: true }
            ArchiveButton { visible: !root.query && root.history.length > 0; text: "Clear"; onClicked: { Store.clearSearchHistory(); root.history = []; } }
        }
        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            implicitHeight: Math.min(380, contentHeight)
            clip: true
            model: root.query ? root.results : root.history
            keyNavigationEnabled: true
            ScrollBar.vertical: ScrollBar {}
            delegate: ArchiveButton {
                required property var modelData
                required property int index
                width: ListView.view.width
                height: root.query ? 58 : 34
                highlighted: ListView.isCurrentItem
                onClicked: {
                    if (root.query) { Store.rememberSearch(root.query); root.chosen(modelData); root.close(); }
                    else root.recalled(modelData);
                }
                contentItem: ColumnLayout {
                    spacing: 3
                    Label { text: root.query ? modelData.title : modelData; color: Theme.text; Layout.fillWidth: true; elide: Text.ElideRight }
                    Label { visible: !!root.query; text: (modelData.pageTitle || modelData.page || "") + (modelData.group ? " › " + modelData.group : "") + (modelData.current !== undefined ? " · " + String(modelData.current) : ""); color: Theme.subtext; font.pixelSize: Theme.captionSize; Layout.fillWidth: true; elide: Text.ElideRight }
                }
            }
            Keys.onReturnPressed: { const row = model[currentIndex]; if (row !== undefined) { if (root.query) { Store.rememberSearch(root.query); root.chosen(row); root.close(); } else root.recalled(row); } }
        }
        Label { visible: !!root.query && !root.results.length; text: "No matching settings. Try a shorter word or search the config files."; color: Theme.subtext; wrapMode: Text.WordWrap; Layout.fillWidth: true }
        ArchiveButton { visible: !!root.query; text: "Search config file names and contents →"; Layout.fillWidth: true; onClicked: { Store.rememberSearch(root.query); root.files(root.query); root.close(); } }
    }
}
