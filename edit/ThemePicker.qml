import QtQuick
import QtQuick.Layouts
import "../components"
import "../services"

// Global theme (or wallpaper colours) and sans/mono typography switch.
GridLayout {
    id: themePicker
    readonly property var themeOptions: {
        const list = Themes.ids.map(id => ({ value: id, label: Themes.name(id) }))
        if (Appearance.fromWallpaper && Themes.themes.wallpaper)
            list.unshift({ value: "wallpaper", label: "Wallpaper colours" })
        return list
    }

    Layout.fillWidth: true
    columns: 2
    columnSpacing: 12
    rowSpacing: 8

    FieldLabel { text: "Theme" }
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        OptionPicker {
            Layout.fillWidth: true
            enabled: Appearance.writable
            options: themePicker.themeOptions
            selectedValue: Themes.activeId
            onPicked: v => {
                if (v === "wallpaper") {
                    Appearance.set("fromWallpaper", true)
                } else {
                    Appearance.set("fromWallpaper", false)
                    Appearance.set("theme", v)
                }
            }
        }
        Segmented {
            Layout.preferredWidth: 140
            uniform: true
            enabled: Appearance.writable
            options: [{ value: "sans", label: "Sans" }, { value: "mono", label: "Mono" }]
            value: Appearance.mono ? "mono" : "sans"
            onPicked: v => Appearance.set("mono", v === "mono")
        }
    }
}
