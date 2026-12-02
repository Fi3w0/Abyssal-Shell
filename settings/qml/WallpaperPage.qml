import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs

// Wallpaper image or video per output, plus renderer and transition options.
ColumnLayout {
    id: page
    property string output: "*"
    property var screens: ({})
    property var transitionProfiles: ({})
    signal outputPicked(string output)
    readonly property var entry: screens[output] || screens["*"] || {}
    width: parent.width
    spacing: 24
    FileDialog {
        id: imagePicker
        nameFilters: ["Images and videos (*.png *.jpg *.jpeg *.webp *.avif *.gif *.mp4 *.mkv *.webm)"]
        onAccepted: {
            let path = decodeURIComponent(selectedFile.toString().replace(/^file:\/\//, ""));
            let screens = Store.value("wallpaper", "screens", {});
            let entry = Object.assign({}, screens[page.output] || screens["*"] || {});
            delete entry.video;
            delete entry.image;
            entry[/\.(mp4|mkv|webm|gif)$/i.test(path) ? "video" : "image"] = path;
            screens[page.output] = entry;
            Store.setValue("wallpaper", "screens", screens);
        }
    }
    RowLayout {
        Layout.leftMargin: 0
        Layout.rightMargin: 0
        Layout.fillWidth: true
        ArchiveComboBox {
            model: Store.outputs().concat(["*"])
            currentIndex: model.indexOf(page.output)
            onActivated: page.outputPicked(currentText)
        }
        ArchiveButton {
            text: "Choose wallpaper…"
            onClicked: imagePicker.open()
        }
        ArchiveButton {
            text: "Open live picker"
            onClicked: Store.launch("wallpapers")
        }
    }
    Image {
        Layout.leftMargin: 0
        Layout.rightMargin: 0
        Layout.fillWidth: true
        Layout.preferredHeight: 210
        fillMode: Image.PreserveAspectCrop
        source: page.entry.image ? "file://" + page.entry.image : ""
        visible: source.toString() !== ""
        asynchronous: true
    }
    Note {
        Layout.leftMargin: 0
        Layout.rightMargin: 0
        text: page.entry.video || page.entry.image || "No wallpaper selected for this output."
    }
    InlinePreview { previewType: "wallpaper" }
    JsonForm {
        Layout.fillWidth: true
        Layout.leftMargin: 0
        Layout.rightMargin: 0
        documentId: "wallpaper"
        fields: [
            {
                title: "Image renderer",
                key: "imageBackend",
                kind: "choice",
                fallback: "auto",
                choices: [
                    { value: "auto", label: "Automatic (awww)" },
                    { value: "native", label: "Native" }
                ]
            },
            {
                title: "Transition preset",
                key: "transitionPreset",
                kind: "choice",
                fallback: "",
                choices: [{ value: "", label: "Custom" }].concat(Object.keys(page.transitionProfiles).map(id => ({
                    value: id,
                    label: page.transitionProfiles[id].name
                })))
            },
            {
                title: "Transition",
                key: "transition",
                kind: "choice",
                fallback: "fade",
                choices: ["none", "fade", "wave", "wipe", "grow", "outer", "left", "right", "random"].map(v => ({ value: v, label: v }))
            },
            {
                title: "Duration (seconds)",
                key: "transitionDuration",
                hint: "Decimals such as 0.6 are supported.",
                kind: "real",
                min: 0,
                max: 3,
                fallback: 0.6
            }
        ]
    }
}
