import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs

// User avatar, display name and password shortcut.
ColumnLayout {
    id: page
    property var account: ({})
    property string avatarSource: ""
    width: parent.width
    spacing: 24
    FileDialog {
        id: avatarPicker
        nameFilters: ["Images (*.png *.jpg *.jpeg *.webp *.svg)"]
        onAccepted: Store.setValue("profile", "avatar", decodeURIComponent(selectedFile.toString().replace(/^file:\/\//, "")))
    }
    RowLayout {
        Layout.leftMargin: 0
        Layout.rightMargin: 0
        Layout.fillWidth: true
        Avatar {
            Layout.preferredWidth: 72
            Layout.preferredHeight: 72
            source: page.avatarSource
        }
        ColumnLayout {
            Label {
                text: page.account.login
                color: Theme.text
                font.pixelSize: 20 * Theme.textScale
            }
            Label {
                text: page.account.host
                color: Theme.subtext
            }
        }
        Item {
            Layout.fillWidth: true
        }
        ArchiveButton {
            text: "Choose avatar…"
            onClicked: avatarPicker.open()
        }
    }
    JsonForm {
        Layout.fillWidth: true
        Layout.leftMargin: 0
        Layout.rightMargin: 0
        documentId: "profile"
        fields: [
            {
                title: "Display name",
                hint: "Shown in the Abyssal quick menu. Your system login stays unchanged.",
                key: "displayName",
                fallback: page.account.login
            }
        ]
    }
    Note {
        Layout.leftMargin: 0
        Layout.rightMargin: 0
        text: "Home folder: " + page.account.home
    }
    ArchiveButton {
        Layout.leftMargin: 0
        text: "Change login password…"
        onClicked: Store.launch("password")
    }
}
