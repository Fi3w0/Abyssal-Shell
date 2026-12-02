import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Left column: account button, global search and the page navigation.
Rectangle {
    id: sidebar
    property bool narrow: false
    property string page: ""
    property string currentHall: ""
    property var groups: []
    property var expandedGroups: ({})
    property var account: ({})
    property string avatarSource: ""
    property string displayName: ""
    signal navigateTo(string id)
    signal groupToggled(string group, bool expanded)
    signal queryEdited(string query)
    signal filesSearch(string query)
    function focusSearch() { search.forceActiveFocus(); search.selectAll(); }
    Layout.fillHeight: true
    Layout.preferredWidth: narrow ? 56 : 262
    color: Theme.side
    Rectangle { anchors.right: parent.right; height: parent.height; width: 1; color: Theme.edge }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: sidebar.narrow ? 5 : 12
        spacing: 10
        ArchiveButton {
            Layout.fillWidth: true
            Layout.preferredHeight: 62
            Accessible.name: "Account"
            onClicked: sidebar.navigateTo("account")
            contentItem: RowLayout {
                spacing: 10
                Avatar {
                    Layout.preferredWidth: 40
                    Layout.preferredHeight: 40
                    source: sidebar.avatarSource
                    Label { anchors.centerIn: parent; visible: !parent.source.toString(); text: (sidebar.account.login || "a").slice(0, 1).toUpperCase(); color: Theme.glow; font.bold: true }
                }
                ColumnLayout {
                    visible: !sidebar.narrow
                    spacing: 3
                    Label { text: sidebar.displayName; color: Theme.text; font.bold: true; Layout.fillWidth: true; elide: Text.ElideRight }
                    Label { text: "account · " + (Theme.theme.name || Theme.themeId); color: Theme.subtext; font.pixelSize: Theme.captionSize; Layout.fillWidth: true; elide: Text.ElideRight }
                }
            }
        }
        ArchiveTextField {
            id: search
            objectName: "globalSearch"
            Layout.fillWidth: true
            placeholderText: sidebar.narrow ? "…" : "Search settings"
            rightPadding: sidebar.narrow ? 8 : 34
            Label { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; visible: !sidebar.narrow; text: "^F"; color: Theme.subtext; font.pixelSize: Theme.captionSize }
            Accessible.name: "Search settings"
            onTextChanged: { sidebar.queryEdited(text.toLowerCase()); if (activeFocus) globalResults.open(); }
            onActiveFocusChanged: if (activeFocus) globalResults.open()
            Keys.onDownPressed: { globalResults.open(); globalResults.contentItem.children[1].forceActiveFocus(); }
            SearchResults {
                id: globalResults
                y: search.height + 4
                query: search.text
                onRecalled: query => search.text = query
                onChosen: row => { search.clear(); Navigation.jump(row); }
                onFiles: query => { search.clear(); sidebar.filesSearch(query); }
            }
            ToolTip.visible: hovered && sidebar.narrow
            ToolTip.text: "Search settings · Ctrl+F"
        }
        NavigationList {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 0
            narrow: sidebar.narrow
            page: sidebar.page
            currentHall: sidebar.currentHall
            groups: sidebar.groups
            expandedGroups: sidebar.expandedGroups
            onNavigateTo: id => sidebar.navigateTo(id)
            onGroupToggled: (group, expanded) => sidebar.groupToggled(group, expanded)
        }
        Label { visible: !sidebar.narrow; text: sidebar.account.login + " · " + sidebar.account.host; color: Theme.subtext; font.pixelSize: Theme.captionSize; Layout.fillWidth: true; elide: Text.ElideRight }
    }
}
