import QtQuick
import QtQuick.Layouts

// Update checker schedule and package sources.
ColumnLayout {
    id: page
    property var managers: []
    width: parent.width
    spacing: 22
    JsonForm {
        Layout.fillWidth: true
        Layout.leftMargin: 0
        Layout.rightMargin: 0
        documentId: "updates"
        fields: [
            { title: "Check every (minutes)", hint: "0 disables automatic checks.", key: "intervalMinutes", kind: "number", fallback: 60, max: 10080 },
            { title: "Check at login", key: "onStartup", kind: "bool", fallback: true },
            { title: "Check after installs", key: "afterTransactions", kind: "bool", fallback: true },
            {
                title: "Package manager",
                key: "manager",
                kind: "choice",
                fallback: "auto",
                choices: [{ value: "auto", label: "Automatic" }].concat(page.managers.map(m => ({ value: m, label: m })), [{ value: "none", label: "No system packages" }])
            },
            { title: "Flatpak updates", key: "flatpak", kind: "bool", fallback: true },
            { title: "Include AUR packages", hint: "Applies to pacman, paru and yay.", key: "includeAur", kind: "bool", fallback: true },
            { title: "AUR helper", key: "aurHelper", kind: "choice", fallback: "auto", choices: ["auto", "paru", "yay"].map(v => ({ value: v, label: v })) }
        ]
    }
    Note {
        Layout.leftMargin: 0
        Layout.rightMargin: 0
        text: "Fedora repository selection and package ignore/important rules are also preserved in updates.json."
    }
}
