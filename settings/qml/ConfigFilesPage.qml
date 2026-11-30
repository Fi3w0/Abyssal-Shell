import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: root
    objectName: "configFilesPage"
    property string documentId: "layout"
    property bool ready: false
    property bool loading: false
    property var searchResults: ({results: [], total: 0, truncated: false})
    readonly property var documents: Store.documents.slice().sort((a, b) => fileRank(a) - fileRank(b) || a.label.localeCompare(b.label))
    readonly property var selectedDocument: documents.find(d => d.id === documentId) || {}
    readonly property var lineOffsets: {
        const offsets = [0];
        let at = editor.text.indexOf("\n");
        while (at >= 0) { offsets.push(at + 1); at = editor.text.indexOf("\n", at + 1); }
        return offsets;
    }
    readonly property var matches: {
        if (!find.text.length) return [];
        const expression = new RegExp(find.text.replace(/[.*+?^${}()|[\]\\]/g, "\\$&"), matchCase.checked ? "g" : "gi");
        const positions = [];
        let match;
        while ((match = expression.exec(editor.text)) !== null) positions.push(match.index);
        return positions;
    }
    readonly property int currentMatch: matches.indexOf(editor.selectionStart)
    readonly property int cursorLine: editor.text.slice(0, editor.cursorPosition).split("\n").length
    readonly property int cursorColumn: editor.cursorPosition - (lineOffsets[cursorLine - 1] || 0) + 1
    spacing: 10

    function fileRank(document) {
        if (document.id.startsWith("wave:")) return document.path.endsWith("/config.wave") ? 0 : 1;
        if (document.id.startsWith("theme:")) return 3;
        if (document.id.startsWith("panel-preset:")) return 4;
        return 2;
    }
    function showSelectedFile() {
        if (!ready || allSearch.text.length) return;
        const index = documents.findIndex(d => d.id === documentId);
        if (index < 0) return;
        fileList.currentIndex = index;
        Qt.callLater(() => fileList.positionViewAtIndex(index, ListView.Contain));
    }
    function sync() {
        if (!ready) return;
        loading = true;
        const contents = Store.text(documentId);
        if (editor.text !== contents) {
            const cursor = editor.cursorPosition;
            editor.text = contents;
            editor.cursorPosition = Math.min(cursor, editor.length);
        }
        loading = false;
    }
    function reveal(position, length) {
        const at = Math.max(0, Math.min(position, editor.length));
        editor.select(at, Math.min(at + length, editor.length));
        const rect = editor.positionToRectangle(at);
        const view = editorScroll;
        const margin = 24;
        if (rect.y < view.contentY + margin || rect.y + rect.height > view.contentY + editorScroll.height - margin)
            view.contentY = Math.max(0, Math.min(rect.y - editorScroll.height / 3, view.contentHeight - view.height));
        if (!wrap.checked && (rect.x < view.contentX || rect.x > view.contentX + editorScroll.width - margin))
            view.contentX = Math.max(0, Math.min(rect.x - margin, view.contentWidth - view.width));
    }
    function openDocument(id, position, length) {
        documentId = id;
        sync();
        editor.forceActiveFocus();
        Qt.callLater(() => reveal(position || 0, length || 0));
    }
    function focusFind() {
        if (editor.selectedText && !editor.selectedText.includes("\n")) find.text = editor.selectedText;
        find.forceActiveFocus();
        find.selectAll();
    }
    function searchAll(query) { allSearch.text = query; }
    function focusSearch() { allSearch.forceActiveFocus(); allSearch.selectAll(); }
    function nextMatch(backwards) {
        if (!matches.length) return;
        let index = currentMatch;
        if (index >= 0)
            index = (index + (backwards ? -1 : 1) + matches.length) % matches.length;
        else {
            index = matches.findIndex(position => position >= editor.cursorPosition);
            if (index < 0) index = 0;
            if (backwards) index = (index - 1 + matches.length) % matches.length;
        }
        reveal(matches[index], find.text.length);
    }
    function goToLine() {
        const line = Number(lineInput.text);
        if (!Number.isInteger(line) || line < 1 || line > lineOffsets.length) return;
        editor.forceActiveFocus();
        reveal(lineOffsets[line - 1], 0);
    }
    onDocumentIdChanged: { sync(); showSelectedFile(); }
    onDocumentsChanged: showSelectedFile()
    Component.onCompleted: {
        ready = true;
        if (!selectedDocument.id && documents.length) documentId = documents[0].id;
        sync();
        showSelectedFile();
    }
    Connections {
        target: Store
        function onChanged() { root.sync(); if (allSearch.text.length) searchDelay.restart(); }
    }
    Timer {
        id: searchDelay
        interval: 180
        onTriggered: root.searchResults = Store.searchDocuments(allSearch.text)
    }
    Shortcut { sequence: "F3"; onActivated: root.nextMatch(false) }
    Shortcut { sequence: "Shift+F3"; onActivated: root.nextMatch(true) }
    Shortcut { sequence: "Ctrl+G"; onActivated: { lineInput.forceActiveFocus(); lineInput.selectAll(); } }

    ArchiveTextField {
        id: allSearch
        objectName: "configSearch"
        Layout.fillWidth: true
        placeholderText: "Search file names and contents…  Ctrl+Shift+F"
        Accessible.name: "Search all config files"
        onTextChanged: {
            if (text.length) searchDelay.restart();
            else { searchDelay.stop(); root.searchResults = {results: [], total: 0, truncated: false}; root.showSelectedFile(); }
        }
        onAccepted: {
            searchDelay.stop();
            root.searchResults = Store.searchDocuments(text);
            const hit = root.searchResults.results[0];
            if (hit) root.openDocument(hit.id, hit.offset, hit.line ? hit.length : 0);
        }
        Keys.onDownPressed: {
            searchDelay.stop();
            root.searchResults = Store.searchDocuments(text);
            fileList.forceActiveFocus();
            fileList.currentIndex = 0;
        }
    }
    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 0
        spacing: 12
        Rectangle {
            Layout.preferredWidth: root.width < 800 ? 190 : 240
            Layout.fillHeight: true
            color: Theme.side
            border.color: Theme.edge
            radius: Theme.radius
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 8
                spacing: 8
                Label {
                    Layout.fillWidth: true
                    text: allSearch.text.length ? root.searchResults.total + " results" + (root.searchResults.truncated ? " · first 200 shown" : "") : root.documents.length + " config files"
                    color: Theme.subtext; font.pixelSize: Theme.captionSize
                    wrapMode: Text.WordWrap
                }
                ListView {
                    id: fileList
                    objectName: "configFileList"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 0
                    clip: true
                    spacing: 3
                    model: allSearch.text.length ? root.searchResults.results : root.documents
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded; active: size < 1 }
                    Keys.onReturnPressed: {
                        const hit = model[currentIndex];
                        if (hit) root.openDocument(hit.id, hit.offset, hit.line ? hit.length : 0);
                    }
                    delegate: ArchiveButton {
                        id: fileButton
                        required property var modelData
                        required property int index
                        objectName: "configFile-" + index
                        width: fileList.width
                        height: modelData.line ? 76 : 60
                        checked: root.documentId === modelData.id
                        Accessible.name: modelData.label + (modelData.line ? ", line " + modelData.line : "")
                        onClicked: {
                            fileList.currentIndex = index;
                            root.openDocument(modelData.id, modelData.offset, modelData.line ? modelData.length : 0);
                        }
                        ToolTip.visible: hovered
                        ToolTip.text: modelData.path + (modelData.line ? ":" + modelData.line : "")
                        background: Rectangle {
                            radius: Theme.radius
                            color: fileButton.checked ? Theme.glowSoft : fileButton.hovered ? Theme.glass : "transparent"
                            border.color: fileButton.visualFocus ? Theme.glow : "transparent"
                            Rectangle { width: 2; height: parent.height - 12; y: 6; visible: fileButton.checked; color: Theme.glow }
                        }
                        contentItem: ColumnLayout {
                            spacing: 3
                            RowLayout {
                                Layout.fillWidth: true
                                Label { Layout.fillWidth: true; text: modelData.label; textFormat: Text.PlainText; color: fileButton.checked ? Theme.glow : Theme.text; font.pixelSize: Theme.captionSize; elide: Text.ElideRight }
                                Label { visible: !!modelData.dirty; text: "•"; color: Theme.warn }
                            }
                            Label { Layout.fillWidth: true; text: (modelData.path || "").split("/").pop() + (modelData.readOnly ? " · read only" : ""); textFormat: Text.PlainText; color: Theme.subtext; font.pixelSize: Theme.captionSize; elide: Text.ElideMiddle }
                            Label { visible: !!modelData.line; Layout.fillWidth: true; text: modelData.line + ": " + (modelData.snippet || ""); textFormat: Text.PlainText; color: Theme.subtext; font.pixelSize: Theme.captionSize; elide: Text.ElideRight }
                        }
                    }
                    Label { anchors.centerIn: parent; width: parent.width - 16; visible: fileList.count === 0; text: "No matching files or settings.\nTry part of a name or option."; color: Theme.subtext; font.pixelSize: Theme.captionSize; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter }
                }
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: 0
            Layout.minimumHeight: 0
            spacing: 6
            RowLayout {
                Layout.fillWidth: true
                Label { Layout.fillWidth: true; text: (root.selectedDocument.path || "No file selected").split("/").pop(); textFormat: Text.PlainText; font.bold: true; color: Theme.text; elide: Text.ElideMiddle }
                Label { text: root.selectedDocument.readOnly ? "Read only" : root.selectedDocument.dirty ? "Unsaved draft" : "Saved"; color: root.selectedDocument.dirty ? Theme.warn : Theme.subtext; font.pixelSize: Theme.captionSize }
            }
            Label { Layout.fillWidth: true; text: root.selectedDocument.path || ""; textFormat: Text.PlainText; color: Theme.subtext; font.pixelSize: Theme.captionSize; elide: Text.ElideMiddle; ToolTip.visible: pathHover.hovered; ToolTip.text: text; HoverHandler { id: pathHover } }
            RowLayout {
                Layout.fillWidth: true
                spacing: 5
                ArchiveTextField {
                    id: find
                    objectName: "configFind"
                    Layout.fillWidth: true
                    Layout.minimumWidth: 60
                    placeholderText: "Find in file…  Ctrl+F"
                    Accessible.name: "Find in current config file"
                    onTextEdited: if (root.matches.length) {
                        const at = root.matches.find(position => position >= editor.selectionStart);
                        root.reveal(at === undefined ? root.matches[0] : at, text.length);
                    }
                    onAccepted: root.nextMatch(false)
                    Keys.onEscapePressed: { text = ""; editor.forceActiveFocus(); }
                }
                Label { objectName: "configMatchCount"; text: !find.text.length ? "" : !root.matches.length ? "No matches" : (root.currentMatch < 0 ? "–" : root.currentMatch + 1) + "/" + root.matches.length; color: find.text.length && !root.matches.length ? Theme.warn : Theme.subtext; font.pixelSize: Theme.captionSize }
                ArchiveButton { id: matchCase; objectName: "configMatchCase"; text: "Aa"; checkable: true; Accessible.name: "Case-sensitive search"; ToolTip.visible: hovered; ToolTip.text: "Match case" }
                ArchiveButton { objectName: "configPrevious"; text: "↑"; enabled: root.matches.length > 0; Accessible.name: "Previous match"; onClicked: root.nextMatch(true); ToolTip.visible: hovered; ToolTip.text: "Previous match · Shift+F3" }
                ArchiveButton { objectName: "configNext"; text: "↓"; enabled: root.matches.length > 0; Accessible.name: "Next match"; onClicked: root.nextMatch(false); ToolTip.visible: hovered; ToolTip.text: "Next match · F3" }
                ArchiveButton { id: wrap; objectName: "configWrap"; text: "Wrap"; checkable: true; Accessible.name: "Wrap long lines" }
            }
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 80
                color: Theme.deep
                border.color: editor.activeFocus ? Theme.glowEdge : Theme.edge
                radius: Theme.radius
                Item {
                    id: gutter
                    width: 48
                    anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.left: parent.left
                    anchors.margins: 1
                    clip: true
                    readonly property var lines: {
                        if (root.loading) return [];
                        root.lineOffsets; editor.width; editor.height; wrap.checked;
                        const top = editorScroll.contentY;
                        const bottom = top + editorScroll.height;
                        const start = editor.positionAt(0, top);
                        let low = 0, high = root.lineOffsets.length;
                        while (low < high) {
                            const mid = (low + high) >> 1;
                            if (root.lineOffsets[mid] <= start) low = mid + 1; else high = mid;
                        }
                        const visible = [];
                        for (let i = Math.max(0, low - 1); i < root.lineOffsets.length && visible.length < 200; i++) {
                            if (root.lineOffsets[i] > editor.length) break;
                            const rect = editor.positionToRectangle(root.lineOffsets[i]);
                            if (rect.y > bottom) break;
                            visible.push({number: i + 1, y: rect.y - top, height: rect.height});
                        }
                        return visible;
                    }
                    Repeater {
                        model: gutter.lines
                        Label {
                            required property var modelData
                            x: 2; y: modelData.y
                            width: gutter.width - 10; height: modelData.height
                            horizontalAlignment: Text.AlignRight; verticalAlignment: Text.AlignVCenter
                            text: modelData.number
                            color: modelData.number === root.cursorLine ? Theme.glow : Theme.subtext
                            font.family: editor.font.family; font.pixelSize: editor.font.pixelSize
                        }
                    }
                    Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Theme.edge }
                }
                Flickable {
                    id: editorScroll
                    objectName: "configEditorScroll"
                    anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.right: parent.right; anchors.left: gutter.right
                    anchors.margins: 1
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    contentWidth: wrap.checked ? width : Math.max(width, editor.implicitWidth)
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded; active: size < 1 }
                    ScrollBar.horizontal: ScrollBar { policy: wrap.checked ? ScrollBar.AlwaysOff : ScrollBar.AsNeeded; active: !wrap.checked && size < 1 }
                    TextArea.flickable: TextArea {
                        id: editor
                        objectName: "configEditor"
                        padding: 12
                        readOnly: !root.selectedDocument.id || !!root.selectedDocument.readOnly
                        textFormat: TextEdit.PlainText
                        wrapMode: wrap.checked ? TextEdit.Wrap : TextEdit.NoWrap
                        font.family: Theme.monoFont
                        font.pixelSize: Theme.bodySize
                        color: Theme.text
                        selectionColor: Theme.glowSoft
                        selectedTextColor: Theme.text
                        selectByMouse: true
                        persistentSelection: true
                        Accessible.name: "Config file editor"
                        onTextChanged: if (root.ready && !root.loading && !readOnly) Store.setText(root.documentId, text)
                        background: null
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Label { objectName: "configCursorStatus"; text: "Ln " + root.cursorLine + ", Col " + root.cursorColumn; color: Theme.subtext; font.pixelSize: Theme.captionSize; Layout.fillWidth: true }
                Label { text: root.lineOffsets.length + " lines"; color: Theme.subtext; font.pixelSize: Theme.captionSize; visible: root.width >= 720 }
                ArchiveTextField { id: lineInput; objectName: "configGoToLine"; Layout.preferredWidth: 78; placeholderText: "Line… ^G"; Accessible.name: "Go to line"; validator: IntValidator { bottom: 1; top: root.lineOffsets.length } onAccepted: root.goToLine() }
            }
        }
    }
    Label {
        Layout.fillWidth: true
        text: "Draft edits · Save changes validates files and creates backups."
        color: Theme.subtext; font.pixelSize: Theme.captionSize; wrapMode: Text.WordWrap
    }
}
