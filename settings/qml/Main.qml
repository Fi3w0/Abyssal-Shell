import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Sections.js" as Sections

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
    readonly property var sections: Sections.all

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
    DiscardDialog {
        id: discard
        closing: win.closing
        onDiscarded: {
            if (win.closing) {
                win.allowClose = true;
                win.close();
            } else
                Store.reload();
        }
        onRejected: win.closing = false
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
    readonly property string avatarSource: { const path = get("profile", "avatar", account.avatar); return path ? "file://" + path : ""; }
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
    ResetDialog {
        id: resetDialog
        sectionTitle: win.currentSection.title
        onAccepted: { if (pageLoader.item && ["panels", "widgets"].includes(win.page)) { Store.beginEdit("Reset selected panel"); Store.resetPage("panels", pageLoader.item.output, pageLoader.item.panelIndex); Store.resetPage("widgets", pageLoader.item.output, pageLoader.item.panelIndex); Store.endEdit(); } else Store.resetPage(win.page); }
    }
    DisplayConfirmDialog { width: Math.min(440, win.width - 40) }
    Shortcut { enabled: !win.recording; sequence: "Ctrl+Z"; onActivated: Store.undo() }
    Shortcut { enabled: !win.recording; sequence: "Ctrl+Shift+Z"; onActivated: Store.redo() }

    function navigate(target) {
        if (page === target) return;
        pagePositions[page] = scroll.contentItem.contentY;
        Store.rememberLocation(target, pagePositions[target] || 0);
        history = history.concat([page]);
        page = target;
    }
    function goBack() { const h = history.slice(); page = h.pop(); history = h; }
    function toggleMaximized() { visibility === Window.Maximized ? showNormal() : showMaximized(); }
    function searchFiles(query) { expertSearch = query; navigate("files"); Qt.callLater(() => { if (expertLoader.item) expertLoader.item.searchAll(query); }); }
    Shortcut { enabled: !win.recording; sequence: "Ctrl+F"; onActivated: { if (win.page === "files" && expertLoader.item) expertLoader.item.focusFind(); else sidebar.focusSearch(); } }
    Shortcut { enabled: !win.recording && win.page === "files"; sequence: "Ctrl+Shift+F"; onActivated: if (expertLoader.item) expertLoader.item.focusSearch() }
    Shortcut { enabled: !win.recording; sequence: "Ctrl+,"; onActivated: win.navigate("appLook") }
    Shortcut { enabled: !win.recording; sequence: "Alt+Left"; onActivated: { if (win.history.length) win.goBack(); } }
    header: TitleBar {
        canGoBack: win.history.length > 0
        sectionTitle: win.currentSection.title
        maximized: win.visibility === Window.Maximized
        hideOnMinimize: win.hideOnMinimize
        onBack: win.goBack()
        onMoveRequested: win.startSystemMove()
        onMinimizeRequested: win.minimizeWindow()
        onMaximizeToggled: win.toggleMaximized()
        onCloseRequested: win.close()
    }
    RowLayout {
        anchors.fill: parent
        spacing: 0
        Sidebar {
            id: sidebar
            narrow: win.narrow
            page: win.page
            currentHall: win.currentHall
            groups: win.navigationGroups
            expandedGroups: win.expandedGroups
            account: win.account
            avatarSource: win.avatarSource
            displayName: win.get("profile", "displayName", win.account.login)
            onNavigateTo: id => win.navigate(id)
            onGroupToggled: (group, expanded) => win.setGroupExpanded(group, expanded)
            onQueryEdited: query => win.query = query
            onFilesSearch: query => win.searchFiles(query)
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0
            PageHeader {
                Layout.fillWidth: true
                Layout.margins: 22 * Theme.density
                page: win.page
                hall: win.currentHall
                title: win.currentSection.title
                resetAvailable: win.resetAvailable
                onResetRequested: resetDialog.open()
            }
            ExternalChangeBanner {
                Layout.fillWidth: true
                Layout.leftMargin: 22
                Layout.rightMargin: 22
                onReloadRequested: { win.closing = false; discard.open(); }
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
            RelatedPages {
                Layout.fillWidth: true
                Layout.leftMargin: 22; Layout.rightMargin: 22
                page: win.page
                sections: win.sections
                onNavigateTo: id => win.navigate(id)
            }
            SaveBar {
                Layout.fillWidth: true
                saveFailed: win.saveFailed
                onReviewRequested: changesReview.open()
                onDiscardRequested: { win.closing = false; discard.open(); win.saveFailed = false; }
                onSaveRequested: { if (win.activeFocusItem) win.activeFocusItem.focus = false; win.saveFailed = !Store.apply(); }
            }
        }
    }
    Component { id: homePage; HomePage {} }
    Component { id: setupPage; SetupPage {} }
    Component { id: systemPage; SystemPage { pageId: win.page } }
    Component { id: displaysPage; DisplaysPage {} }
    Component { id: desktopPage; DesktopPage { pageId: win.page } }
    Component { id: appLook; AppLook {} }
    Component { id: appearance; ThemePage {} }
    Component {
        id: wallpaper
        WallpaperPage {
            output: win.output
            screens: win.get("wallpaper", "screens", {})
            transitionProfiles: win.transitionProfiles
            onOutputPicked: output => win.output = output
        }
    }
    Component { id: panels; PanelsPage {} }
    Component { id: keybinds; ShortcutsPage { onRecordingChanged: win.recording = recording } }
    Component {
        id: files
        ConfigFilesPage {
            documentId: win.documentId
            onDocumentIdChanged: win.documentId = documentId
        }
    }
    Component { id: rulesPage; WindowRulesPage { onEditSource: path => { win.expertSearch = path; win.navigate("files"); } } }
    Component { id: updates; UpdatesPage { managers: win.caps.managers || [] } }
    Component { id: notifications; NotificationsPage {} }
    Component { id: idle; IdlePage {} }
    Component { id: accountPage; AccountPage { account: win.account; avatarSource: win.avatarSource } }
    Component { id: autostart; StartupPage {} }
}
