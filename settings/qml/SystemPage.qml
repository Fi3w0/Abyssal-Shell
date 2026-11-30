import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
ColumnLayout {
    id: root
    property string pageId: "fonts"
    property int revision: 0
    property var audio: pageId === "sound" ? Store.soundState() : ({})
    property var defaults: pageId === "defaults" ? Store.defaultApplications() : []
    property var cursors: pageId === "cursor" ? Store.cursorThemes() : []
    property string cursorTheme: Store.desktopValue("env.XCURSOR_THEME", cursors.length ? cursors[0].value : "")
    property int cursorSize: Number(Store.desktopValue("env.XCURSOR_SIZE", 24))
    Connections { target: Store; function onChanged() { root.revision++; } }
    spacing: 16
    JsonForm {
        visible: root.pageId === "fonts"
        documentId: "settings"
        fields: [
            {key: "font", title: "Settings font", kind: "choice", fallback: "JetBrains Mono", choices: Theme.fonts.map(v => ({value: v, label: v}))},
            {key: "monoFont", title: "Editor font", kind: "choice", fallback: "monospace", choices: Theme.fonts.map(v => ({value: v, label: v}))},
            {key: "textScale", title: "Text size", kind: "real", min: .85, max: 1.5, fallback: 1, hint: "Applies throughout Abyssal Settings. Other applications keep their own font preferences."},
            {key: "highContrast", title: "Stronger borders and secondary text", kind: "bool", fallback: false}
        ]
    }
    SettingGroup {
        visible: root.pageId === "fonts"
        title: "Readability preview"
        Label { text: "The quick brown fox jumps over the lazy dog.\n0123456789 · Search, select, and save."; color: Theme.text; wrapMode: Text.WordWrap; Layout.fillWidth: true }
        ArchiveTextField { Layout.fillWidth: true; placeholderText: "Try typing with this font…" }
    }
    SettingGroup {
        visible: root.pageId === "cursor"
        title: "TideWM cursor"
        Label { text: "These preferences are stored in TideWM’s environment. New applications pick them up after your next TideWM login. Plasma keeps its own cursor settings."; wrapMode: Text.WordWrap; color: Theme.subtext; Layout.fillWidth: true }
        Field { title: "Installed theme"; kind: "choice"; choices: root.cursors; value: root.cursorTheme; onEdited: next => root.cursorTheme = next }
        Field { title: "Size"; kind: "number"; minimum: 16; maximum: 96; value: root.cursorSize; onEdited: next => root.cursorSize = next }
        ArchiveButton { text: "Add cursor preference to draft"; enabled: root.cursors.length > 0 && Store.desktopEditable; onClicked: Store.setCursor(root.cursorTheme, root.cursorSize) }
        Label { visible: !root.cursors.length; text: "No installed cursor themes were found."; color: Theme.subtext }
    }
    SettingGroup {
        visible: root.pageId === "sound"
        title: "Audio devices"
        Label { text: root.audio.available ? "Save changes applies these settings to the current audio session, shared with other desktops." : root.audio.reason || "Audio server unavailable"; color: Theme.subtext; wrapMode: Text.WordWrap; Layout.fillWidth: true }
        ArchiveButton { text: "Refresh devices"; onClicked: root.audio = Store.soundState() }
        Repeater {
            model: root.pageId === "sound" && root.audio.available ? ["output", "input"] : []
            ColumnLayout {
                required property string modelData
                Layout.fillWidth: true
                readonly property string prefix: modelData
                Field { settingId: "sound." + parent.prefix; title: parent.prefix === "output" ? "Output device" : "Microphone"; kind: "choice"; choices: root.audio[parent.prefix === "output" ? "sinks" : "sources"] || []; value: { root.revision; return Store.value("sound", parent.prefix, root.audio[parent.prefix]); } onEdited: next => Store.setValue("sound", parent.prefix, next) }
                Field { settingId: "sound." + parent.prefix + "Volume"; title: parent.prefix === "output" ? "Output volume" : "Microphone volume"; kind: "slider"; minimum: 0; maximum: 100; unit: "%"; value: { root.revision; return Store.value("sound", parent.prefix + "Volume", root.audio[parent.prefix + "Volume"] || 0); } onEdited: next => Store.setValue("sound", parent.prefix + "Volume", next) }
                Field { settingId: "sound." + parent.prefix + "Muted"; title: "Mute " + parent.prefix; kind: "bool"; value: { root.revision; return Store.value("sound", parent.prefix + "Muted", root.audio[parent.prefix + "Muted"] || false); } onEdited: next => Store.setValue("sound", parent.prefix + "Muted", next) }
            }
        }
    }
    SettingGroup {
        visible: root.pageId === "defaults"
        title: "Default applications in TideWM"
        Label { text: "Desktop-specific MIME preferences are saved in tidewm-mimeapps.list. Plasma’s default applications remain independent. Applications must support desktop MIME preferences."; color: Theme.subtext; wrapMode: Text.WordWrap; Layout.fillWidth: true }
        Repeater {
            model: root.defaults
            Field {
                required property var modelData
                settingId: "default." + modelData.id
                title: modelData.id
                hint: modelData.inherited ? "Inherited: " + modelData.inherited : ""
                kind: "choice"
                choices: [{value: "", label: "Use inherited default"}].concat(modelData.candidates)
                value: modelData.current
                onEdited: next => { if (Store.setDefaultApplication(modelData.id, next)) root.defaults = Store.defaultApplications(); }
            }
        }
    }
}
