import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs

SettingGroup {
    id: root
    objectName: "depthSettings"
    title: "Inactive windows"
    property string query: ""
    property int revision: 0
    property bool timingExpanded: false
    readonly property var definition: (Store.desktopPages.find(p => p.id === "windows") || {groups: []}).groups.find(g => g.editor === "depth") || {rows: []}
    readonly property var timingRows: definition.rows.filter(r => r.advanced)
    readonly property bool showTiming: timingExpanded || timingRows.some(r => Navigation.target === "desktop." + r.key)
    readonly property bool matchesQuery: !query || definition.rows.some(r => (r.title + " " + (r.hint || "") + " " + r.key + " " + (r.synonyms || "")).toLowerCase().includes(query.toLowerCase()))
    readonly property string backgroundPath: String(value("depth.background", "none"))
    readonly property bool hasImage: backgroundPath !== "" && backgroundPath !== "none"
    readonly property url previewUrl: { revision; return visible && hasImage ? Store.desktopImageUrl("depth.background") : ""; }
    readonly property string fit: String(value("depth.background_fit", "cover"))
    readonly property bool showTitle: !!value("depth.show_title", true)
    readonly property bool gif: /\.gif$/i.test(backgroundPath)
    function value(key, fallback) { revision; return Store.desktopValue(key, fallback); }
    function chooseBackground(url) { return Store.setDesktopValue("depth.background", String(url)); }
    function revealFocusedControl() {
        const window = root.Window.window;
        if (!root.visible || !window || !window.activeFocusItem) return;
        const item = window.activeFocusItem;
        let ancestor = item;
        let anchor = item;
        while (ancestor && ancestor !== root) {
            if (ancestor.settingId) anchor = ancestor;
            ancestor = ancestor.parent;
        }
        if (ancestor !== root) return;
        let viewport = anchor.parent;
        while (viewport && viewport.contentY === undefined) viewport = viewport.parent;
        if (!viewport) return;
        const point = anchor.mapToItem(viewport, 0, 0);
        if (point.y < 0 || point.y + Math.min(anchor.height, viewport.height) > viewport.height)
            Navigation.reveal(anchor);
    }
    Connections { target: Store; function onChanged() { root.revision++; } }
    Connections {
        target: root.Window.window
        function onActiveFocusItemChanged() { Qt.callLater(root.revealFocusedControl); }
    }

    FileDialog {
        id: picker
        objectName: "depthBackgroundPicker"
        title: "Choose an inactive-window background"
        fileMode: FileDialog.OpenFile
        nameFilters: ["Images and GIF (*.png *.jpg *.jpeg *.webp *.gif)"]
        onAccepted: root.chooseBackground(selectedFile)
    }
    Label {
        Layout.fillWidth: true
        text: "Inactive windows dim first, then show a title card or your chosen background. Focusing a window brings its content back."
        color: Theme.subtext
        font.pixelSize: Theme.captionSize
        wrapMode: Text.WordWrap
    }
    Field {
        objectName: "depth.enabled"
        settingId: "desktop.depth.enabled"
        title: "Replace deeply inactive windows"
        kind: "bool"
        value: root.value("depth.enabled", false)
        onEdited: next => Store.setDesktopValue("depth.enabled", next)
    }
    Field {
        objectName: "depth.background"
        settingId: "desktop.depth.background"
        title: "Background image or GIF"
        hint: "Leave empty to use the title card. You can choose a background before enabling the feature."
        kind: "text"
        value: root.hasImage ? root.backgroundPath : ""
        onEdited: next => Store.setDesktopValue("depth.background", next)
    }
    Flow {
        Layout.fillWidth: true
        spacing: 8 * Theme.density
        ArchiveButton {
            objectName: "chooseDepthBackground"
            text: "Choose image or GIF…"
            onClicked: picker.open()
        }
        ArchiveButton {
            objectName: "clearDepthBackground"
            text: "Use title card"
            enabled: root.hasImage
            onClicked: Store.setDesktopValue("depth.background", "none")
        }
    }
    Rectangle {
        id: preview
        objectName: "depthBackgroundPreview"
        Layout.fillWidth: true
        Layout.preferredHeight: 120 * Theme.density
        Layout.topMargin: 12 * Theme.density
        Layout.bottomMargin: 4 * Theme.density
        color: Theme.deep
        radius: Theme.radius
        border.color: Theme.edge
        clip: true
        Accessible.role: Accessible.Graphic
        Accessible.name: "Inactive-window background preview"
        Accessible.description: !root.hasImage ? "Title card" : root.gif ? "First frame of the selected GIF" : "Selected image"
        Image {
            id: artwork
            objectName: "depthPreviewImage"
            anchors.fill: parent
            source: root.previewUrl
            sourceSize: Qt.size(640, 320)
            fillMode: root.fit === "contain" ? Image.PreserveAspectFit : Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            visible: root.hasImage && status === Image.Ready
        }
        Label {
            anchors.centerIn: parent
            width: parent.width - 24
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            color: Theme.subtext
            font.pixelSize: Theme.captionSize
            visible: !artwork.visible
            text: !root.hasImage ? "Title card" : artwork.status === Image.Loading ? "Loading preview…" : "Preview unavailable"
        }
        Rectangle {
            anchors { top: parent.top; left: parent.left; right: parent.right }
            height: 28 * Theme.density
            color: Theme.deep
            visible: root.showTitle
            Label {
                objectName: "depthPreviewTitle"
                anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                text: "Window title"
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                color: Theme.text
                font.pixelSize: Theme.captionSize
            }
        }
    }
    Label {
        Layout.fillWidth: true
        visible: root.gif || (root.hasImage && root.previewUrl.toString() === "")
        text: root.previewUrl.toString() === "" ? "The desktop uses a title card if it cannot load this file. Choose a local PNG, JPEG, WebP or GIF, up to 64 MiB." : "This preview shows the first frame. The GIF animates on the desktop."
        wrapMode: Text.WordWrap
        color: Theme.subtext
        font.pixelSize: Theme.captionSize
    }
    Repeater {
        model: root.definition.rows.filter(r => ["depth.background_fit", "depth.show_title"].includes(r.key))
        Field {
            required property var modelData
            objectName: modelData.key
            settingId: "desktop." + modelData.key
            title: modelData.title
            hint: modelData.hint || ""
            kind: modelData.kind
            choices: modelData.choices || []
            value: root.value(modelData.key, modelData.default)
            enabled: root.hasImage || modelData.key === "depth.show_title"
            onEdited: next => Store.setDesktopValue(modelData.key, next)
        }
    }
    ArchiveSwitch {
        objectName: "depthTimingToggle"
        text: "Show timing settings"
        checked: root.showTiming
        onToggled: root.timingExpanded = checked
    }
    Repeater {
        model: root.timingRows
        Field {
            required property var modelData
            objectName: modelData.key
            settingId: "desktop." + modelData.key
            visible: root.showTiming
            title: modelData.title
            hint: modelData.hint || ""
            kind: modelData.scale ? "real" : modelData.kind
            minimum: modelData.min
            maximum: modelData.max
            unit: modelData.unit || ""
            value: root.value(modelData.key, modelData.default) * (modelData.scale || 1)
            onEdited: next => Store.setDesktopValue(modelData.key, Math.round(next / (modelData.scale || 1)))
        }
    }
    Label {
        Layout.fillWidth: true
        Layout.topMargin: 8 * Theme.density
        text: "Static images use fewer resources than GIF. This changes the window view; it does not suspend the app. Custom backgrounds require TideWM 0.90.187 or newer. Use Save changes to apply."
        wrapMode: Text.WordWrap
        color: Theme.subtext
        font.pixelSize: Theme.captionSize
    }
}
