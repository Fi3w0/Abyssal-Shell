import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs

ApplicationWindow {
    id: win
    visible: true
    width: 1180
    height: 780
    minimumWidth: 860
    minimumHeight: 560
    title: "Abyssal Settings"
    color: "transparent"
    palette {
        window: Theme.base
        windowText: Theme.text
        base: Theme.deep
        alternateBase: Theme.surface1
        text: Theme.text
        button: Theme.deep
        buttonText: Theme.text
        highlight: Theme.glow
        highlightedText: Theme.crust
        placeholderText: Theme.subtext
        mid: Theme.edge
        dark: Theme.crust
        light: Theme.glowEdge
    }
    font.family: Theme.fontFamily
    font.pixelSize: Theme.bodySize
    background: Atmosphere {
        active: win.active
        exposed: win.visible && win.visibility !== Window.Minimized
    }
    property int revision: 0
    property string page: initialPage === "tidewm" ? "windows" : initialPage === "input" ? "keyboard" : initialPage
    property string query: ""
    property string themeId: Theme.themeId
    property string output: Store.outputs()[0] || "*"
    property var account: Store.account()
    property var caps: Store.capabilities()
    property var transitionProfiles: Store.transitions()
    property bool allowClose: false
    property bool closing: false
    // TideWM has no minimized window state. Keep this session available through
    // the existing launcher activation socket while its surface is hidden.
    property bool hideOnMinimize: false
    property bool hiddenByMinimize: false
    property bool restoreMaximized: false
    function minimizeWindow() {
        if (hideOnMinimize) {
            restoreMaximized = visibility === Window.Maximized;
            hiddenByMinimize = true;
            hide();
        } else {
            showMinimized();
        }
    }
    function restoreWindow() {
        if (hiddenByMinimize && restoreMaximized)
            showMaximized();
        else if (hiddenByMinimize || visibility === Window.Minimized)
            showNormal();
        else
            show();
        hiddenByMinimize = false;
        raise();
        requestActivate();
    }
    property string documentId: (Store.documents.find(d => d.id.startsWith("wave:") && d.path.endsWith("/config.wave")) || {}).id || "layout"
    readonly property var sections: [
        {
                "id": "home",
                "title": "Home",
                "group": "OVERVIEW",
                "words": "status recent integrations"
        },
        {
                "id": "presets",
                "title": "Desktop presets",
                "group": "",
                "words": "setup import export"
        },
        {
                "id": "appearance",
                "title": "Colours & theme",
                "group": "LOOK",
                "words": "palette accent"
        },
        {
                "id": "appLook",
                "title": "This app",
                "group": "",
                "words": "background glass"
        },
        {
                "id": "wallpaper",
                "title": "Wallpapers",
                "group": "",
                "words": "image transition"
        },
        {
                "id": "panels",
                "title": "Panels & widgets",
                "group": "",
                "words": "bar dock widgets"
        },
        {
                "id": "fonts",
                "title": "Fonts & readability",
                "group": "",
                "words": "font scale contrast"
        },
        {
                "id": "cursor",
                "title": "Cursor",
                "group": "",
                "words": "pointer size theme"
        },
        {
                "id": "layout",
                "title": "Layout engine",
                "group": "DESKTOP",
                "words": "classic scroll ocean"
        },
        {
                "id": "windows",
                "title": "Windows",
                "group": "",
                "words": "gaps borders focus"
        },
        {"id": "rules", "title": "Window rules", "group": "", "words": "application match placement opacity floating"},
        {
                "id": "workspaces",
                "title": "Workspaces",
                "group": "",
                "words": "switching navigation"
        },
        {
                "id": "motion",
                "title": "Motion & effects",
                "group": "",
                "words": "animations"
        },
        {
                "id": "displays",
                "title": "Displays",
                "group": "",
                "words": "monitor scale position rotation"
        },
        {
                "id": "keyboard",
                "title": "Keyboard",
                "group": "INPUT",
                "words": "language repeat layout"
        },
        {
                "id": "mouse",
                "title": "Mouse",
                "group": "",
                "words": "pointer cursor"
        },
        {
                "id": "touchpad",
                "title": "Touchpad",
                "group": "",
                "words": "tap scroll acceleration"
        },
        {
                "id": "keybinds",
                "title": "Shortcuts",
                "group": "",
                "words": "keybind commands bash"
        },
        {
                "id": "sound",
                "title": "Sound",
                "group": "SYSTEM",
                "words": "audio microphone volume"
        },
        {
                "id": "defaults",
                "title": "Default applications",
                "group": "",
                "words": "browser file editor mime"
        },
        {
                "id": "autostart",
                "title": "Startup apps",
                "group": "",
                "words": "login"
        },
        {
                "id": "updates",
                "title": "Updates",
                "group": "",
                "words": "packages"
        },
        {
                "id": "notifications",
                "title": "Notifications",
                "group": "",
                "words": "alerts dnd"
        },
        {
                "id": "idle",
                "title": "Power & idle",
                "group": "",
                "words": "blank lock"
        },
        {
                "id": "account",
                "title": "Account",
                "group": "",
                "words": "avatar user"
        },
        {
                "id": "files",
                "title": "Config files",
                "group": "EXPERT",
                "words": "json wave editor"
        }
]

    Connections {
        target: Store
        function onChanged() {
            win.revision++;
        }
    }
    function get(id, key, fallback) {
        revision;
        return Store.value(id, key, fallback);
    }
    function startup() {
        return get("autostart", "apps", []).slice();
    }
    Component.onCompleted: { const saved = Store.navigationState(); if (saved.page) pagePositions[saved.page] = saved.position || 0; }
    onClosing: event => {
        Store.rememberLocation(page, scroll.contentItem.contentY);
        if (activeFocusItem)
            activeFocusItem.focus = false;
        if (!allowClose && Store.dirtyCount) {
            event.accepted = false;
            closing = true;
            discard.open();
        }
    }
    Dialog {
        id: discard
        anchors.centerIn: parent
        title: closing ? "Close with unsaved changes?" : "Discard unsaved changes?"
        modal: true
        standardButtons: Dialog.Discard | Dialog.Cancel
        onDiscarded: {
            if (win.closing) {
                win.allowClose = true;
                win.close();
            } else
                Store.reload();
        }
        onRejected: win.closing = false
        Label {
            text: "Your saved configuration will stay as it is."
        }
    }
    FileDialog {
        id: imagePicker
        nameFilters: ["Images and videos (*.png *.jpg *.jpeg *.webp *.avif *.gif *.mp4 *.mkv *.webm)"]
        onAccepted: {
            let path = decodeURIComponent(selectedFile.toString().replace(/^file:\/\//, ""));
            let screens = win.get("wallpaper", "screens", {});
            let entry = Object.assign({}, screens[win.output] || screens["*"] || {});
            delete entry.video;
            delete entry.image;
            entry[/\.(mp4|mkv|webm|gif)$/i.test(path) ? "video" : "image"] = path;
            screens[win.output] = entry;
            Store.setValue("wallpaper", "screens", screens);
        }
    }
    FileDialog {
        id: avatarPicker
        nameFilters: ["Images (*.png *.jpg *.jpeg *.webp *.svg)"]
        onAccepted: Store.setValue("profile", "avatar", decodeURIComponent(selectedFile.toString().replace(/^file:\/\//, "")))
    }
    function searchable(section) {
        const desktop = Store.desktopPages.find(p => p.id === section.id);
        return (section.title + " " + section.words + " " + (desktop ? desktop.groups.flatMap(g => g.rows.map(r => r.title + " " + (r.hint || ""))).join(" ") : "")).toLowerCase();
    }
    function openPage(target) { const page = target === "tidewm" ? "windows" : target === "input" ? "keyboard" : target === "widgets" ? "panels" : target; if (sections.some(s => s.id === page)) navigate(page); }
    property bool saveFailed: false
    property bool recording: false
    readonly property var currentSection: sections.find(s => s.id === page) || sections[0]
    readonly property string currentHall: {
        let hall = "settings";
        for (const section of sections) { if (section.group) hall = section.group.toLowerCase(); if (section.id === page) break; }
        return hall;
    }
    readonly property bool narrow: width < 1000
    Component { id: rulesPage; WindowRulesPage { onEditSource: path => { win.expertSearch = path; win.navigate("files"); } } }
    property var expandedGroups: ({})
    readonly property var navigationGroups: {
        const groups = [];
        for (const section of sections) {
            if (section.group) groups.push({title: section.group, items: []});
            groups[groups.length - 1].items.push(section);
        }
        return groups;
    }
    function setGroupExpanded(group, expanded) {
        expandedGroups = Object.assign({}, expandedGroups, {[group]: expanded});
    }
    onPageChanged: setGroupExpanded(currentHall.toUpperCase(), true)
    property var history: []
    property var pagePositions: ({})
    property string expertSearch: ""
    property bool resetAvailable: { revision; return Store.settingsIndex.some(r => r.page === page && r.default !== null && r.default !== undefined && r.document !== "page"); }
    Connections {
        target: Navigation
        function onOpenPage(target) { win.openPage(target); }
        function onReveal(item) { Qt.callLater(() => { if (item && item.visible) { const y = item.mapToItem(scroll.contentItem, 0, 0).y + scroll.contentItem.contentY; scroll.contentItem.contentY = Math.max(0, Math.min(y - 20, scroll.contentItem.contentHeight - scroll.height)); } }); }
    }
    ChangesDialog { id: changesReview }
    Dialog {
        id: resetDialog
        anchors.centerIn: parent
        title: "Restore " + win.currentSection.title.toLowerCase() + " defaults?"
        modal: true
        standardButtons: Dialog.Ok | Dialog.Cancel
        onAccepted: { if (pageLoader.item && ["panels", "widgets"].includes(win.page)) { Store.beginEdit("Reset selected panel"); Store.resetPage("panels", pageLoader.item.output, pageLoader.item.panelIndex); Store.resetPage("widgets", pageLoader.item.output, pageLoader.item.panelIndex); Store.endEdit(); } else Store.resetPage(win.page); }
        Label { width: 420; text: "This stages defaults for the controls on this page. You can review, undo or discard the draft before saving."; wrapMode: Text.WordWrap; color: Theme.text }
    }
    Dialog {
        id: displayConfirm
        width: Math.min(440, win.width - 40)
        anchors.centerIn: parent
        modal: true
        visible: Store.displayCountdown > 0
        title: "Keep this display arrangement?"
        closePolicy: Popup.NoAutoClose
        contentItem: ColumnLayout {
            Label { text: "Reverting in " + Store.displayCountdown + " seconds"; color: Theme.text }
            RowLayout {
                ArchiveButton { text: "Revert now"; onClicked: Store.revertDisplays() }
                ArchiveButton { text: "Keep in draft"; highlighted: true; onClicked: Store.keepDisplays() }
            }
        }
    }
    Shortcut { enabled: !win.recording; sequence: "Ctrl+Z"; onActivated: Store.undo() }
    Shortcut { enabled: !win.recording; sequence: "Ctrl+Shift+Z"; onActivated: Store.redo() }

    function navigate(target) {
        if (page === target) return;
        pagePositions[page] = scroll.contentItem.contentY;
        Store.rememberLocation(target, pagePositions[target] || 0);
        history = history.concat([page]);
        page = target;
    }
    Shortcut { enabled: !win.recording; sequence: "Ctrl+F"; onActivated: { if (win.page === "files" && expertLoader.item) expertLoader.item.focusFind(); else { search.forceActiveFocus(); search.selectAll(); } } }
    Shortcut { enabled: !win.recording && win.page === "files"; sequence: "Ctrl+Shift+F"; onActivated: if (expertLoader.item) expertLoader.item.focusSearch() }
    Shortcut { enabled: !win.recording; sequence: "Ctrl+,"; onActivated: win.navigate("appLook") }
    Shortcut { enabled: !win.recording; sequence: "Alt+Left"; onActivated: { if (win.history.length) { const h = win.history.slice(); win.page = h.pop(); win.history = h; } } }
    header: Rectangle {
        height: 44
        color: Theme.bar
        Item {
            anchors.fill: parent
            anchors.leftMargin: 50
            anchors.rightMargin: 120
            DragHandler { target: null; onActiveChanged: if (active) win.startSystemMove() }
            TapHandler { onDoubleTapped: win.visibility === Window.Maximized ? win.showNormal() : win.showMaximized() }
        }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 8
            spacing: 8
            WindowButton { symbol: "back"; text: "Back"; enabled: win.history.length > 0; onClicked: { const h = win.history.slice(); win.page = h.pop(); win.history = h; } }
            Label { text: "abyssal"; color: Theme.text; font.bold: true; font.letterSpacing: 0.5 }
            Label { text: "· settings — " + win.currentSection.title.toLowerCase(); color: Theme.subtext; font.pixelSize: Theme.captionSize; Layout.fillWidth: true; elide: Text.ElideRight }
            WindowButton { objectName: "minimizeWindow"; symbol: "minimize"; text: win.hideOnMinimize ? "Minimize · reopen Settings to restore" : "Minimize"; onClicked: win.minimizeWindow() }
            WindowButton { symbol: win.visibility === Window.Maximized ? "restore" : "maximize"; text: win.visibility === Window.Maximized ? "Restore" : "Maximize"; onClicked: win.visibility === Window.Maximized ? win.showNormal() : win.showMaximized() }
            WindowButton { symbol: "close"; text: "Close"; destructive: true; onClicked: win.close() }
        }
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.edge }
    }
    RowLayout {
        anchors.fill: parent
        spacing: 0
        Rectangle {
            Layout.fillHeight: true
            Layout.preferredWidth: win.narrow ? 56 : 262
            color: Theme.side
            Rectangle { anchors.right: parent.right; height: parent.height; width: 1; color: Theme.edge }
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: win.narrow ? 5 : 12
                spacing: 10
                ArchiveButton {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 62
                    Accessible.name: "Account"
                    onClicked: win.navigate("account")
                    contentItem: RowLayout {
                        spacing: 10
                        Avatar {
                            Layout.preferredWidth: 40
                            Layout.preferredHeight: 40
                            source: { const path = win.get("profile", "avatar", win.account.avatar); return path ? "file://" + path : ""; }
                            Label { anchors.centerIn: parent; visible: !parent.source.toString(); text: (win.account.login || "a").slice(0, 1).toUpperCase(); color: Theme.glow; font.bold: true }
                        }
                        ColumnLayout {
                            visible: !win.narrow
                            spacing: 3
                            Label { text: win.get("profile", "displayName", win.account.login); color: Theme.text; font.bold: true; Layout.fillWidth: true; elide: Text.ElideRight }
                            Label { text: "account · " + (Theme.theme.name || Theme.themeId); color: Theme.subtext; font.pixelSize: Theme.captionSize; Layout.fillWidth: true; elide: Text.ElideRight }
                        }
                    }
                }
                ArchiveTextField {
                    id: search
                    objectName: "globalSearch"
                    Layout.fillWidth: true
                    placeholderText: win.narrow ? "…" : "Search settings"
                    rightPadding: win.narrow ? 8 : 34
                    Label { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; visible: !win.narrow; text: "^F"; color: Theme.subtext; font.pixelSize: Theme.captionSize }
                    Accessible.name: "Search settings"
                    onTextChanged: { win.query = text.toLowerCase(); if (activeFocus) globalResults.open(); }
                    onActiveFocusChanged: if (activeFocus) globalResults.open()
                    Keys.onDownPressed: { globalResults.open(); globalResults.contentItem.children[1].forceActiveFocus(); }
                    SearchResults {
                        id: globalResults
                        y: search.height + 4
                        query: search.text
                        onRecalled: query => search.text = query
                        onChosen: row => { search.clear(); Navigation.jump(row); }
                        onFiles: query => { win.expertSearch = query; search.clear(); win.navigate("files"); Qt.callLater(() => { if (expertLoader.item) expertLoader.item.searchAll(query); }); }
                    }
                    ToolTip.visible: hovered && win.narrow
                    ToolTip.text: "Search settings · Ctrl+F"
                }
                ScrollView {
                    id: navigation
                    objectName: "navigationScroll"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 0
                    contentWidth: availableWidth
                    contentHeight: navColumn.implicitHeight
                    clip: true
                    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                    ScrollBar.vertical.policy: ScrollBar.AsNeeded
                    function reveal(item) {
                        const top = item.mapToItem(navColumn, 0, 0).y;
                        const bottom = top + item.height;
                        const view = contentItem;
                        if (top < view.contentY)
                            view.contentY = top;
                        else if (bottom > view.contentY + availableHeight)
                            view.contentY = bottom - availableHeight;
                        view.contentY = Math.max(0, Math.min(view.contentY, contentHeight - availableHeight));
                    }
                    Column {
                        id: navColumn
                        width: navigation.availableWidth
                        spacing: 3
                        property Item selectedItem: null
                        property real selectionY: 0
                        function placeSelection() { selectionY = selectedItem ? selectedItem.mapToItem(navColumn, 0, 0).y : 0; }
                        onSelectedItemChanged: Qt.callLater(placeSelection)
                        Rectangle {
                            id: selection
                            parent: navColumn.parent
                            z: -1
                            visible: !!navColumn.selectedItem && navColumn.selectedItem.visible
                            x: 0
                            y: navColumn.selectionY
                            width: navColumn.width
                            height: navColumn.selectedItem ? navColumn.selectedItem.height : 0
                            radius: Theme.radius
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0; color: Theme.glowSoft }
                                GradientStop { position: 0.85; color: Theme.setting("selectionStyle", "edge") === "filled" ? Theme.glowSoft : "transparent" }
                            }
                            Rectangle {
                                width: Theme.setting("selectionStyle", "edge") === "underline" ? parent.width : 2
                                height: Theme.setting("selectionStyle", "edge") === "underline" ? 2 : parent.height
                                anchors.bottom: parent.bottom
                                color: Theme.glow
                            }
                            Behavior on y { enabled: !Theme.reduceMotion; NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }
                        }
                        Repeater {
                            model: win.navigationGroups
                            Column {
                                id: category
                                required property var modelData
                                width: navColumn.width
                                onHeightChanged: Qt.callLater(navColumn.placeSelection)
                                readonly property bool expanded: win.expandedGroups[modelData.title] === undefined ? win.currentHall.toUpperCase() === modelData.title : win.expandedGroups[modelData.title]
                                ArchiveButton {
                                    id: categoryButton
                                    objectName: "navigation-group-" + category.modelData.title.toLowerCase()
                                    width: parent.width
                                    text: (category.expanded ? "⌄ " : "› ") + (win.narrow ? category.modelData.title.slice(0, 2) : category.modelData.title.toLowerCase())
                                    Accessible.name: category.modelData.title + (category.expanded ? ", expanded" : ", collapsed")
                                    contentItem: Text { text: categoryButton.text; font: categoryButton.font; color: categoryButton.visualFocus ? Theme.glow : Theme.subtext; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight }
                                    background: Rectangle { color: categoryButton.hovered ? Theme.glass : "transparent"; border.color: categoryButton.visualFocus ? Theme.glow : "transparent"; radius: Theme.radius }
                                    onClicked: win.setGroupExpanded(category.modelData.title, !category.expanded)
                                    onActiveFocusChanged: if (activeFocus) navigation.reveal(categoryButton)
                                    Keys.onRightPressed: win.setGroupExpanded(category.modelData.title, true)
                                    Keys.onLeftPressed: win.setGroupExpanded(category.modelData.title, false)
                                    ToolTip.visible: hovered && win.narrow
                                    ToolTip.text: category.modelData.title
                                }
                                Column {
                                    id: categoryItems
                                    width: parent.width
                                    visible: category.expanded
                                    Repeater {
                                        model: category.modelData.items
                                        ArchiveButton {
                                            id: navButton
                                            required property var modelData
                                            objectName: "navigation-" + modelData.id
                                            width: categoryItems.width
                                            height: Math.max(32, Theme.bodySize + 16 * Theme.density)
                                            text: win.narrow ? modelData.title.slice(0, 2).toLowerCase() : modelData.title.toLowerCase()
                                            Accessible.name: modelData.title
                                            onClicked: win.navigate(modelData.id)
                                            onActiveFocusChanged: if (activeFocus) navigation.reveal(navButton)
                                            function updateSelection() {
                                                if (win.page === modelData.id && category.expanded) {
                                                    navColumn.selectedItem = navButton;
                                                    Qt.callLater(navColumn.placeSelection);
                                                    const focusWhenScheduled = win.activeFocusItem;
                                                    Qt.callLater(() => { if (win.activeFocusItem === focusWhenScheduled) navigation.reveal(navButton); });
                                                }
                                            }
                                            Component.onCompleted: updateSelection()
                                            Connections { target: win; function onPageChanged() { Qt.callLater(navButton.updateSelection); } }
                                            Connections { target: category; function onExpandedChanged() { Qt.callLater(navButton.updateSelection); } }
                                            contentItem: RowLayout {
                                                spacing: 10
                                                ArchiveIcon { symbol: ({home: "tidewm", presets: "appearance", fonts: "appLook", cursor: "input", layout: "windows", rules: "windows", workspaces: "windows", displays: "windows", keyboard: "input", mouse: "input", touchpad: "input", sound: "notifications", defaults: "autostart"})[navButton.modelData.id] || navButton.modelData.id; tint: win.page === navButton.modelData.id ? Theme.glow : Theme.subtext; Layout.preferredWidth: 15; Layout.preferredHeight: 15; Layout.leftMargin: win.narrow ? 4 : 10 }
                                                Label { visible: !win.narrow; text: navButton.text; verticalAlignment: Text.AlignVCenter; color: win.page === navButton.modelData.id ? Theme.glow : navButton.hovered ? Theme.text : Theme.subtext; font.pixelSize: Theme.bodySize; font.bold: win.page === navButton.modelData.id; Layout.fillWidth: true; elide: Text.ElideRight }
                                            }
                                            background: Rectangle {
                                                color: navButton.hovered ? Theme.glass : "transparent"
                                                Rectangle { width: 1; height: parent.height; color: Theme.edge; visible: win.page !== navButton.modelData.id }
                                            }
                                            ToolTip.visible: hovered && win.narrow
                                            ToolTip.text: navButton.modelData.title
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                Label { visible: !win.narrow; text: win.account.login + " · " + win.account.host; color: Theme.subtext; font.pixelSize: Theme.captionSize; Layout.fillWidth: true; elide: Text.ElideRight }
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0
            ColumnLayout {
                Layout.fillWidth: true
                Layout.margins: 22 * Theme.density
                spacing: 5
                Label { text: win.currentHall + " › " + win.currentSection.title.toLowerCase(); color: Theme.subtext; font.pixelSize: Theme.captionSize }
                RowLayout {
                    Layout.fillWidth: true
                    Label { text: win.currentSection.title; color: Theme.text; font.pixelSize: 26 * Theme.textScale; font.weight: Font.ExtraBold; font.letterSpacing: -0.5; Layout.fillWidth: true; wrapMode: Text.WordWrap }
                    ArchiveButton { visible: win.resetAvailable; text: "Restore page defaults…"; onClicked: resetDialog.open() }
                }
                Label {
                    text: win.page === "rules" ? "Choose which windows a rule matches and what it changes." : win.page === "files" ? "Search your config files, jump to a matching line, then edit in place." : win.page === "appLook" ? "Shape the water, light and surfaces. One accent follows the whole desktop." : (Store.desktopPages.find(p => p.id === win.page) || {}).description || "Choose your preferences, then save your changes."
                    color: Theme.subtext
                    font.pixelSize: Theme.captionSize
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }
            }
            RowLayout {
                visible: Store.externalChange
                Layout.fillWidth: true
                Layout.leftMargin: 22
                Layout.rightMargin: 22
                Label { text: "Settings changed in another app. Your unsaved changes are kept."; color: Theme.warn; font.pixelSize: Theme.captionSize; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                ArchiveButton { text: "Reload"; onClicked: { win.closing = false; discard.open(); } }
            }
            ScrollView {
                id: scroll
                visible: !["files", "rules"].includes(win.page)
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: availableWidth
                Loader {
                    id: pageLoader
                    x: 22 * Theme.density
                    width: Math.max(0, scroll.availableWidth - 44 * Theme.density)
                    active: !["files", "rules"].includes(win.page)
                    sourceComponent: ({ appearance: appearance, appLook: appLook, wallpaper: wallpaper, panels: panels, keybinds: keybinds, home: homePage, presets: setupPage, fonts: systemPage, cursor: systemPage, sound: systemPage, defaults: systemPage, displays: displaysPage, widgets: panels, layout: desktopPage, windows: desktopPage, workspaces: desktopPage, motion: desktopPage, keyboard: desktopPage, mouse: desktopPage, touchpad: desktopPage, updates: updates, notifications: notifications, idle: idle, account: accountPage, autostart: autostart })[win.page] || appearance
                    onLoaded: { scroll.contentItem.contentY = win.pagePositions[win.page] || 0; pageEnter.restart(); }
                    SequentialAnimation {
                        id: pageEnter
                        PropertyAction { target: pageLoader; property: "opacity"; value: 0 }
                        NumberAnimation { target: pageLoader; property: "opacity"; to: 1; duration: Theme.reduceMotion ? 80 : 180; easing.type: Easing.OutCubic }
                    }
                }
            }
            Loader {
                id: expertLoader
                visible: ["files", "rules"].includes(win.page)
                active: visible
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 0
                Layout.leftMargin: 22 * Theme.density
                Layout.rightMargin: 22 * Theme.density
                Layout.bottomMargin: 12
                sourceComponent: win.page === "rules" ? rulesPage : files
                onLoaded: if (win.page === "files" && win.expertSearch) { item.searchAll(win.expertSearch); win.expertSearch = ""; }
            }
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 22; Layout.rightMargin: 22
                Label { text: "Related"; color: Theme.subtext }
                Repeater {
                    model: ({layout: ["windows", "workspaces", "motion"], windows: ["layout", "rules", "motion"], rules: ["windows", "keybinds"], keyboard: ["touchpad", "keybinds"], touchpad: ["mouse", "keyboard"], panels: ["appearance", "presets"], appearance: ["wallpaper", "fonts", "panels"], motion: ["windows", "workspaces"]})[win.page] || []
                    ArchiveButton { required property string modelData; text: (win.sections.find(s => s.id === modelData) || {}).title || modelData; onClicked: win.navigate(modelData) }
                }
                Item { Layout.fillWidth: true }
            }
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: win.saveFailed ? 64 : 52
                color: Theme.bar
                Rectangle { width: parent.width; height: 1; color: Theme.edge }
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 22
                    anchors.rightMargin: 22
                    spacing: 12
                    Rectangle { width: 6; height: 6; radius: 3; color: win.saveFailed ? Theme.danger : Store.dirtyCount ? Theme.warn : Theme.success }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3
                        Label { text: win.saveFailed ? "Couldn’t save changes" : Store.dirtyCount ? "Unsaved changes" : "Changes saved"; color: Theme.text; font.pixelSize: Theme.captionSize }
                        Label { visible: win.saveFailed; text: Store.message; color: Theme.subtext; font.pixelSize: Theme.captionSize; Layout.fillWidth: true; elide: Text.ElideMiddle }
                    }
                    ArchiveButton { text: "Undo"; enabled: Store.canUndo; onClicked: Store.undo() }
                    ArchiveButton { text: "Redo"; enabled: Store.canRedo; onClicked: Store.redo() }
                    ArchiveButton { text: "Review (" + Store.dirtyCount + ")"; visible: Store.dirtyCount > 0; onClicked: changesReview.open() }
                    Label { visible: !Store.dirtyCount; text: "Ctrl+F  Search"; color: Theme.subtext; font.pixelSize: Theme.captionSize }
                    ArchiveButton { text: "Discard"; visible: Store.dirtyCount > 0; onClicked: { win.closing = false; discard.open(); win.saveFailed = false; } }
                    ArchiveButton { objectName: "saveChanges"; text: "Save changes"; visible: Store.dirtyCount > 0; highlighted: true; onClicked: { if (win.activeFocusItem) win.activeFocusItem.focus = false; win.saveFailed = !Store.apply(); } }
                }
            }
        }
    }
    component Note: Label {
        color: Theme.subtext
        wrapMode: Text.WordWrap
        Layout.fillWidth: true
        font.pixelSize: Theme.bodySize
    }
    component PageBody: ColumnLayout {
        width: parent ? parent.width : 600
        spacing: 24
        Layout.fillWidth: true
    }
    Component { id: homePage; HomePage {} }
    Component { id: setupPage; SetupPage {} }
    Component { id: systemPage; SystemPage { pageId: win.page } }
    Component { id: displaysPage; DisplaysPage {} }
    Component { id: desktopPage; DesktopPage { pageId: win.page } }
    Component {
        id: appLook
        AppLook {}
    }
    Component { id: appearance; ThemePage {} }
    Component {
        id: wallpaper
        ColumnLayout {
            width: parent.width
            spacing: 24
            RowLayout {
                Layout.leftMargin: 0
                Layout.rightMargin: 0
                Layout.fillWidth: true
                ArchiveComboBox {
                    model: Store.outputs().concat(["*"])
                    currentIndex: model.indexOf(win.output)
                    onActivated: win.output = currentText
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
                source: {
                    let s = win.get("wallpaper", "screens", {});
                    let e = s[win.output] || s["*"] || {};
                    return e.image ? "file://" + e.image : "";
                }
                visible: source.toString() !== ""
                asynchronous: true
            }
            Note {
                Layout.leftMargin: 0
                Layout.rightMargin: 0
                text: {
                    let s = win.get("wallpaper", "screens", {});
                    let e = s[win.output] || s["*"] || {};
                    return e.video || e.image || "No wallpaper selected for this output.";
                }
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
                            {
                                value: "auto",
                                label: "Automatic (awww)"
                            },
                            {
                                value: "native",
                                label: "Native"
                            }
                        ]
                    },
                    {
                        title: "Transition preset",
                        key: "transitionPreset",
                        kind: "choice",
                        fallback: "",
                        choices: [
                            {
                                value: "",
                                label: "Custom"
                            }
                        ].concat(Object.keys(win.transitionProfiles).map(id => ({
                                    value: id,
                                    label: win.transitionProfiles[id].name
                                })))
                    },
                    {
                        title: "Transition",
                        key: "transition",
                        kind: "choice",
                        fallback: "fade",
                        choices: ["none", "fade", "wave", "wipe", "grow", "outer", "left", "right", "random"].map(v => ({
                                    value: v,
                                    label: v
                                }))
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
    }
    Component { id: panels; PanelsPage {} }
    Component {
        id: keybinds
        ShortcutsPage { onRecordingChanged: win.recording = recording }
    }
    Component {
        id: files
        ConfigFilesPage {
            documentId: win.documentId
            onDocumentIdChanged: win.documentId = documentId
        }
    }
    Component {
        id: updates
        ColumnLayout {
            width: parent.width
            spacing: 22
            JsonForm {
                Layout.fillWidth: true
                Layout.leftMargin: 0
                Layout.rightMargin: 0
                documentId: "updates"
                fields: [
                    {
                        title: "Check every (minutes)",
                        hint: "0 disables automatic checks.",
                        key: "intervalMinutes",
                        kind: "number",
                        fallback: 60,
                        max: 10080
                    },
                    {
                        title: "Check at login",
                        key: "onStartup",
                        kind: "bool",
                        fallback: true
                    },
                    {
                        title: "Check after installs",
                        key: "afterTransactions",
                        kind: "bool",
                        fallback: true
                    },
                    {
                        title: "Package manager",
                        key: "manager",
                        kind: "choice",
                        fallback: "auto",
                        choices: [
                            {
                                value: "auto",
                                label: "Automatic"
                            }
                        ].concat((win.caps.managers || []).map(m => ({
                                    value: m,
                                    label: m
                                })), [
                            {
                                value: "none",
                                label: "No system packages"
                            }
                        ])
                    },
                    {
                        title: "Flatpak updates",
                        key: "flatpak",
                        kind: "bool",
                        fallback: true
                    },
                    {
                        title: "Include AUR packages",
                        hint: "Applies to pacman, paru and yay.",
                        key: "includeAur",
                        kind: "bool",
                        fallback: true
                    },
                    {
                        title: "AUR helper",
                        key: "aurHelper",
                        kind: "choice",
                        fallback: "auto",
                        choices: ["auto", "paru", "yay"].map(v => ({
                                    value: v,
                                    label: v
                                }))
                    }
                ]
            }
            Note {
                Layout.leftMargin: 0
                Layout.rightMargin: 0
                text: "Fedora repository selection and package ignore/important rules are also preserved in updates.json."
            }
        }
    }
    Component {
        id: notifications
        ColumnLayout {
            width: parent.width
            spacing: 16
            InlinePreview { previewType: "notifications" }
        JsonForm {
            Layout.fillWidth: true
            documentId: "notifications"
            fields: [
                {
                    title: "Show notifications for",
                    key: "toastDuration",
                    kind: "slider",
                    min: 1,
                    max: 30,
                    step: 0.1,
                    scale: 0.001,
                    unit: " s",
                    fallback: 4200
                },
                {
                    title: "Maximum visible notifications",
                    key: "maxToasts",
                    kind: "number",
                    min: 1,
                    max: 10,
                    fallback: 5
                },
                {
                    title: "Start in Do Not Disturb",
                    key: "dnd",
                    kind: "bool",
                    fallback: false
                },
                { title: "Volume and keyboard popup position", key: "osdPosition", kind: "choice", fallback: "bottom", choices: ["top", "bottom", "left", "right"].map(v => ({value: v, label: v})) }
            ]
        }
        }
    }
    Component {
        id: idle
        JsonForm {
            width: parent.width
            documentId: "idle"
            fields: [
                {
                    title: "Blank screen after (minutes)",
                    hint: "0 means never. Screen blanking does not power off the display.",
                    key: "blank",
                    kind: "number",
                    fallback: 0,
                    max: 1440
                },
                {
                    title: "Lock after (minutes)",
                    hint: "0 means never. Caffeine pauses the idle timers.",
                    key: "lock",
                    kind: "number",
                    fallback: 0,
                    max: 1440
                }
            ]
        }
    }
    Component {
        id: accountPage
        ColumnLayout {
            width: parent.width
            spacing: 24
            RowLayout {
                Layout.leftMargin: 0
                Layout.rightMargin: 0
                Layout.fillWidth: true
                Avatar {
                    Layout.preferredWidth: 72
                    Layout.preferredHeight: 72
                    source: { const p = win.get("profile", "avatar", win.account.avatar); return p ? "file://" + p : ""; }
                }
                ColumnLayout {
                    Label {
                        text: win.account.login
                        color: Theme.text
                        font.pixelSize: 20 * Theme.textScale
                    }
                    Label {
                        text: win.account.host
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
                        fallback: win.account.login
                    }
                ]
            }
            Note {
                Layout.leftMargin: 0
                Layout.rightMargin: 0
                text: "Home folder: " + win.account.home
            }
            ArchiveButton {
                Layout.leftMargin: 0
                text: "Change login password…"
                onClicked: Store.launch("password")
            }
        }
    }
    Component { id: autostart; StartupPage {} }
}
