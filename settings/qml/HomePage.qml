import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
ColumnLayout {
    id: root
    spacing: 16
    property var status: Store.systemStatus()
    property var lastLocation: Store.navigationState()
    ArchiveButton { visible: !!root.lastLocation.page && root.lastLocation.page !== "home"; text: "Continue with " + root.lastLocation.page + " →"; onClicked: Navigation.openPage(root.lastLocation.page) }
    property var recent: Store.recentChanges()
    SettingGroup {
        title: "Your desktop"
        Label { text: (root.status.os || "Linux") + " · " + (root.status.kernel || "") + "\n" + (root.status.tidewm || "TideWM"); color: Theme.text; wrapMode: Text.WordWrap; Layout.fillWidth: true }
        Label { text: Store.dirtyCount ? Store.dirtyCount + " configuration files have unsaved changes." : "Your saved configuration is up to date."; color: Theme.subtext }
        Flow {
            Layout.fillWidth: true; spacing: 8
            Repeater {
                model: [{id: "appearance", title: "Colours & theme"}, {id: "panels", title: "Panels & widgets"}, {id: "keybinds", title: "Shortcuts"}, {id: "displays", title: "Displays"}, {id: "presets", title: "Whole-desktop presets"}]
                ArchiveButton { required property var modelData; text: modelData.title + " →"; onClicked: Navigation.openPage(modelData.id) }
            }
        }
    }
    SettingGroup {
        title: "Recent saved changes"
        Repeater { model: root.recent; Label { required property var modelData; text: modelData.label + " · " + modelData.time; color: Theme.subtext; Layout.fillWidth: true; elide: Text.ElideRight } }
        Label { visible: !root.recent.length; text: "Changes you save here will appear in this list."; color: Theme.subtext }
    }
    SettingGroup {
        title: "Available integrations"
        Repeater {
            model: root.status.backends || []
            Label { required property var modelData; text: modelData.name + " · " + (modelData.available ? "ready" : "not installed"); color: modelData.available ? Theme.subtext : Theme.warn; wrapMode: Text.WordWrap; Layout.fillWidth: true }
        }
    }
}
