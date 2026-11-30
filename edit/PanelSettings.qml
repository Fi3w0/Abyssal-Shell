import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Wayland
import "../components"
import "../services"

// Unified Live Edit Mode workbench: merges panel layout, visual style & HSV
// colour picker, widget catalog, selected widget options, presets, and panel
// switching into one centered Drowned Archive window. Leaves all four screen
// edges unobstructed for live bar preview and direct drag-and-drop.
PanelWindow {
    id: root
    required property var panelWindow
    required property var config
    required property string output

    readonly property string edge: config.edge
    readonly property bool vertical: edge === "left" || edge === "right"
    readonly property var names: ({ top: "Top", bottom: "Bottom", left: "Left", right: "Right" })
    readonly property var monitorPanels: PanelLayout.panelsFor(output)
    readonly property var freeEdges: PanelLayout.freeEdges(output)
    readonly property var otherScreens: Quickshell.screens.map(s => s.name).filter(n => n !== output)
    readonly property var moveChoices: otherScreens.filter(n => PanelLayout.freeEdges(n).length > 0)
        .map(n => ({ value: n, label: n }))
    readonly property var widgetSelection: Shell.widgetTarget && Shell.widgetTarget.output === output
        && Shell.widgetTarget.edge === edge ? Shell.widgetTarget : null
    readonly property string widgetKey: widgetSelection
        ? [widgetSelection.output, widgetSelection.edge, widgetSelection.index, widgetSelection.id].join("|") : ""
    readonly property bool undoAvailable: Shell.removedPanel !== null && Shell.removedPanel.output === output

    property string tab: "layout"        // layout | style | widgets | widget
    property string activeColorField: "" // "" | bgColor | borderColor
    property bool presetsOpen: false
    property string widgetCategory: "all"
    property string widgetQuery: ""
    property string addedFlash: ""

    readonly property var shownWidgetIds: Object.keys(Widgets.registry).filter(id => {
        const w = Widgets.registry[id]
        if (widgetCategory !== "all" && w.cat !== widgetCategory) return false
        const q = widgetQuery.trim().toLowerCase()
        return q === "" || w.name.toLowerCase().includes(q) || w.desc.toLowerCase().includes(q)
    })

    readonly property var themeOptions: {
        const list = Themes.ids.map(id => ({ value: id, label: Themes.name(id) }))
        if (Appearance.fromWallpaper && Themes.themes.wallpaper)
            list.unshift({ value: "wallpaper", label: "Wallpaper colours" })
        return list
    }

    function set(key, value) { PanelLayout.setPanel(output, edge, key, value) }

    function resolvePreviewColor(spec, fallback) {
        if (!spec || spec === "") return fallback
        if (spec === "crust") return Theme.crust
        if (spec === "base") return Theme.base
        if (spec === "surface0") return Theme.surface0
        if (spec === "surface1") return Theme.surface1
        if (spec === "accent") return Theme.accent
        if (spec === "cyan") return Theme.cyan
        if (spec === "rose") return Theme.rose
        if (spec === "hairline") return Theme.hairline
        return Qt.color(spec)
    }

    function colorLabel(spec, fallbackLabel) {
        if (!spec || spec === "") return fallbackLabel
        const map = { crust: "Crust", base: "Base", surface0: "Surface", surface1: "Surface 1", accent: "Accent", cyan: "Cyan", rose: "Rose", hairline: "Hairline" }
        return map[spec] || spec.toUpperCase()
    }

    function loadWidget() {
        widgetLoader.source = ""
        if (widgetSelection)
            widgetLoader.setSource(Qt.resolvedUrl("WidgetSettings.qml"), { selection: widgetSelection, identityKey: widgetKey })
    }

    onWidgetKeyChanged: {
        if (widgetKey && tab !== "widgets") tab = "widget"
        else if (!widgetKey && tab === "widget") tab = "layout"
        Qt.callLater(loadWidget)
    }
    Component.onCompleted: loadWidget()

    Connections {
        target: Shell
        function onSidebarOpenChanged() {
            if (Shell.sidebarOpen) {
                root.tab = "widgets"
                Shell.sidebarOpen = false
            }
        }
    }

    Timer { id: flashTimer; interval: 1800; onTriggered: root.addedFlash = "" }

    screen: panelWindow.screen
    WlrLayershell.namespace: "abyssal-panel-settings"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    exclusiveZone: 0
    color: "transparent"
    implicitWidth: Math.min(760, Math.max(520, screen.width - 64))
    implicitHeight: Math.min(548, Math.max(380, screen.height - 140))

    Item {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: Shell.setEditing(false)

        ArchiveFrame {
            anchors.fill: parent
            ocean: true
            corners: true
            cornerLength: 12
            cornerColor: Theme.accent
            border.color: Theme.archiveGlowEdge
        }

        ColumnLayout {
            anchors { fill: parent; margins: 16 }
            spacing: 10

            // ── Unified Top Header: Monitor, Panel Tabs, Add/Presets, ONE Done ──
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Rectangle {
                    Layout.alignment: Qt.AlignVCenter
                    width: 7; height: 7; radius: 4
                    color: Theme.cyan
                }
                Text {
                    Layout.alignment: Qt.AlignVCenter
                    text: root.output
                    color: Theme.subtext
                    font { family: Theme.monoFont; pixelSize: 11 }
                }

                // Switch panels on this monitor directly.
                Repeater {
                    model: root.monitorPanels
                    delegate: ArchiveActionButton {
                        required property var modelData
                        text: (root.names[modelData.edge] || modelData.edge) + " panel"
                        checked: modelData.edge === root.edge
                        implicitHeight: 26
                        horizontalPadding: 9
                        onClicked: Shell.selectPanel(root.output, modelData.edge)
                    }
                }

                ArchiveActionButton {
                    visible: root.freeEdges.length > 0
                    icon: "plus"
                    iconSize: 12
                    text: "Add panel"
                    implicitHeight: 26
                    horizontalPadding: 8
                    onClicked: {
                        const e = root.freeEdges[0]
                        PanelLayout.addPanel(root.output, e)
                        Shell.selectPanel(root.output, e)
                    }
                }

                ArchiveActionButton {
                    icon: "layout"
                    iconSize: 12
                    text: "Presets"
                    checked: root.presetsOpen
                    implicitHeight: 26
                    horizontalPadding: 8
                    onClicked: root.presetsOpen = !root.presetsOpen
                }

                ArchiveActionButton {
                    visible: root.undoAvailable
                    icon: "reboot"
                    iconSize: 12
                    text: "Undo delete"
                    edgeColor: Theme.warn
                    implicitHeight: 26
                    horizontalPadding: 8
                    onClicked: Shell.undoRemove()
                }

                Item { Layout.fillWidth: true }

                Text {
                    visible: root.addedFlash !== ""
                    Layout.alignment: Qt.AlignVCenter
                    text: root.addedFlash
                    color: Theme.success
                    font { family: Theme.monoFont; pixelSize: 10; bold: true }
                }

                ArchiveActionButton {
                    icon: "arrows"
                    iconSize: 12
                    text: "Move edge"
                    implicitHeight: 26
                    horizontalPadding: 8
                    onClicked: Shell.pickingPosition = true
                }

                ArchiveActionButton {
                    icon: "check"
                    iconSize: 13
                    text: "Done"
                    highlighted: true
                    implicitHeight: 26
                    horizontalPadding: 11
                    onClicked: Shell.setEditing(false)
                }
            }

            // Optional inline Presets chooser strip.
            Rectangle {
                visible: root.presetsOpen
                Layout.fillWidth: true
                implicitHeight: 38
                radius: Theme.archiveRadius
                color: Theme.archiveDeep
                border.width: 1
                border.color: Theme.hairline

                RowLayout {
                    anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                    spacing: 6
                    Text {
                        text: "APPLY PRESET:"
                        color: Theme.overlay
                        font { family: Theme.monoFont; pixelSize: 9; bold: true; letterSpacing: 1.0 }
                    }
                    Repeater {
                        model: Object.keys(PanelLayout.presets)
                        delegate: ArchiveActionButton {
                            required property string modelData
                            text: PanelLayout.presets[modelData].name
                            implicitHeight: 24
                            horizontalPadding: 9
                            onClicked: {
                                PanelLayout.applyPreset(root.output, modelData)
                                const list = PanelLayout.panelsFor(root.output)
                                if (list.length) Shell.selectPanel(root.output, list[0].edge)
                                root.presetsOpen = false
                            }
                        }
                    }
                    Item { Layout.fillWidth: true }
                    ArchiveActionButton {
                        icon: "x"
                        iconSize: 11
                        implicitWidth: 24
                        implicitHeight: 24
                        onClicked: root.presetsOpen = false
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }

            // ── Body: Left Navigation Rail + Right Live Workspace ───────
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 14

                // Left rail.
                Rectangle {
                    Layout.preferredWidth: 162
                    Layout.fillHeight: true
                    radius: Theme.archiveRadius
                    color: Theme.archiveDeep
                    border.width: 1
                    border.color: Theme.hairline

                    ColumnLayout {
                        anchors { fill: parent; margins: 8 }
                        spacing: 4

                        Text {
                            Layout.leftMargin: 6
                            Layout.topMargin: 2
                            Layout.bottomMargin: 2
                            text: "EDIT PANEL"
                            color: Theme.overlay
                            font { family: Theme.monoFont; pixelSize: 9; bold: true; letterSpacing: 1.1 }
                        }

                        NavButton {
                            label: "Layout & size"
                            iconName: "layout"
                            active: root.tab === "layout"
                            onClicked: root.tab = "layout"
                        }
                        NavButton {
                            label: "Style & colours"
                            iconName: "palette"
                            active: root.tab === "style"
                            onClicked: root.tab = "style"
                        }
                        NavButton {
                            label: "Add widgets"
                            iconName: "grid"
                            badge: String(Object.keys(Widgets.registry).length)
                            active: root.tab === "widgets"
                            onClicked: root.tab = "widgets"
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.topMargin: 6
                            Layout.bottomMargin: 4
                            height: 1
                            color: Theme.hairline
                        }

                        Text {
                            Layout.leftMargin: 6
                            text: "SELECTED WIDGET"
                            color: Theme.overlay
                            font { family: Theme.monoFont; pixelSize: 9; bold: true; letterSpacing: 1.1 }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 46
                            radius: Theme.archiveRadius - 1
                            color: root.tab === "widget" ? Theme.accentSoft : selArea.containsMouse && root.widgetSelection ? Theme.hover : Theme.alpha(Theme.text, 0.03)
                            border.width: 1
                            border.color: root.tab === "widget" ? Theme.archiveGlowEdge : Theme.hairline
                            opacity: root.widgetSelection ? 1 : 0.6

                            Rectangle {
                                visible: root.tab === "widget"
                                anchors { left: parent.left; top: parent.top; bottom: parent.bottom; topMargin: 6; bottomMargin: 6 }
                                width: 2; radius: 1; color: Theme.accent
                            }

                            Column {
                                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 10; rightMargin: 8 }
                                spacing: 2
                                Text {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: root.widgetSelection ? Widgets.name(root.widgetSelection.id) : "None selected"
                                    color: root.widgetSelection ? Theme.text : Theme.overlay
                                    font { family: Theme.monoFont; pixelSize: 11; bold: !!root.widgetSelection }
                                }
                                Text {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: root.widgetSelection ? "Click to configure" : "Click a widget on bar"
                                    color: Theme.subtext
                                    font { family: Theme.monoFont; pixelSize: 9 }
                                }
                            }

                            MouseArea {
                                id: selArea
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: !!root.widgetSelection
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: root.tab = "widget"
                            }
                        }

                        Item { Layout.fillHeight: true }

                        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }

                        ArchiveActionButton {
                            Layout.fillWidth: true
                            Layout.topMargin: 4
                            icon: "spacer"
                            iconSize: 12
                            text: "Add spacer"
                            implicitHeight: 28
                            onClicked: {
                                Shell.addWidget("spacer")
                                root.addedFlash = "+ Spacer"
                                flashTimer.restart()
                            }
                        }

                        ArchiveActionButton {
                            Layout.fillWidth: true
                            icon: "trash"
                            iconSize: 12
                            text: root.tab === "widget" && root.widgetSelection ? "Remove widget" : "Delete panel"
                            edgeColor: Theme.danger
                            implicitHeight: 28
                            onClicked: {
                                if (root.tab === "widget" && root.widgetSelection)
                                    PanelLayout.removeItem(root.output, root.edge, root.widgetSelection.index)
                                else Shell.removeTarget()
                            }
                        }
                    }
                }

                // Right live content pane.
                Flickable {
                    id: scroll
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    contentWidth: width
                    contentHeight: paneStack.implicitHeight + 8
                    boundsBehavior: Flickable.StopAtBounds
                    Controls.ScrollBar.vertical: Controls.ScrollBar { policy: Controls.ScrollBar.AsNeeded }

                    ColumnLayout {
                        id: paneStack
                        width: scroll.width
                        spacing: 12

                        // ═══════════════════════════════════════════════
                        // TAB 1: LAYOUT & SIZE
                        // ═══════════════════════════════════════════════
                        ColumnLayout {
                            visible: root.tab === "layout"
                            Layout.fillWidth: true
                            spacing: 12

                            SectionHeader { title: "Bar shape" }

                            GridLayout {
                                Layout.fillWidth: true
                                columns: 3
                                columnSpacing: 8
                                rowSpacing: 8

                                Repeater {
                                    model: [
                                        { id: "fill", label: "Fill strip" },
                                        { id: "fit", label: "Fit pill" },
                                        { id: "islands", label: "Islands" },
                                        { id: "dock", label: "Dock" },
                                        { id: "capsules", label: "Capsules" },
                                        { id: "custom", label: "Custom %" }
                                    ]
                                    delegate: Rectangle {
                                        id: scard
                                        required property var modelData
                                        readonly property bool on: root.config.width === modelData.id
                                        Layout.fillWidth: true
                                        implicitHeight: 52
                                        radius: Theme.archiveRadius
                                        color: on ? Theme.accentSoft : sArea.containsMouse ? Theme.hover : Theme.archiveDeep
                                        border.width: 1
                                        border.color: on ? Theme.accent : Theme.hairline

                                        // Miniature bar silhouette.
                                        Item {
                                            anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 10 }
                                            width: 68; height: 14

                                            Rectangle {
                                                visible: scard.modelData.id === "fill"
                                                anchors.centerIn: parent
                                                width: 64; height: 8; radius: 2
                                                color: scard.on ? Theme.accent : Theme.overlay
                                            }
                                            Rectangle {
                                                visible: scard.modelData.id === "fit"
                                                anchors.centerIn: parent
                                                width: 42; height: 9; radius: 4
                                                color: scard.on ? Theme.accent : Theme.overlay
                                            }
                                            Row {
                                                visible: scard.modelData.id === "islands"
                                                anchors.centerIn: parent; spacing: 4
                                                Repeater { model: 3; Rectangle { width: 17; height: 9; radius: 4; color: scard.on ? Theme.accent : Theme.overlay } }
                                            }
                                            Item {
                                                visible: scard.modelData.id === "dock"
                                                anchors.centerIn: parent; width: 52; height: 12
                                                Rectangle { width: 52; height: 10; radius: 4; color: scard.on ? Theme.accent : Theme.overlay }
                                                Rectangle { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom } width: 32; height: 2; radius: 1; color: scard.on ? Theme.cyan : Theme.subtext }
                                            }
                                            Row {
                                                visible: scard.modelData.id === "capsules"
                                                anchors.centerIn: parent; spacing: 3
                                                Repeater { model: 4; Rectangle { width: 12; height: 9; radius: 4; color: scard.on ? Theme.accent : Theme.overlay } }
                                            }
                                            Rectangle {
                                                visible: scard.modelData.id === "custom"
                                                anchors.centerIn: parent
                                                width: 48; height: 9; radius: 3
                                                color: Theme.alpha(scard.on ? Theme.accent : Theme.overlay, 0.35)
                                                border.width: 1; border.color: scard.on ? Theme.accent : Theme.overlay
                                            }
                                        }

                                        Text {
                                            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 7 }
                                            text: scard.modelData.label
                                            color: scard.on ? Theme.text : Theme.subtext
                                            font { family: Theme.monoFont; pixelSize: 10; bold: scard.on }
                                        }

                                        MouseArea {
                                            id: sArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.set("width", scard.modelData.id)
                                        }
                                    }
                                }
                            }

                            SectionHeader { title: "Placement & geometry" }

                            GridLayout {
                                Layout.fillWidth: true
                                columns: 2
                                columnSpacing: 12
                                rowSpacing: 9

                                FieldLabel { text: "Align" }
                                Segmented {
                                    Layout.fillWidth: true
                                    uniform: true
                                    readonly property bool usable: root.config.width === "fit" || root.config.width === "dock"
                                        || root.config.width === "custom" || !root.config.items.some(i => i.id === "spacer")
                                    options: (root.vertical ? [["start", "Top"], ["center", "Center"], ["end", "Bottom"]]
                                        : [["start", "Left"], ["center", "Center"], ["end", "Right"]])
                                        .map(o => ({ value: o[0], label: o[1], enabled: usable }))
                                    value: root.config.align
                                    onPicked: v => root.set("align", v)
                                }

                                FieldLabel { text: "Length"; visible: root.config.width === "custom" }
                                RowLayout {
                                    visible: root.config.width === "custom"
                                    Layout.fillWidth: true
                                    spacing: 8
                                    Slider {
                                        Layout.fillWidth: true
                                        value: (root.config.length - 10) / 90
                                        onMoved: v => root.set("length", Math.round(10 + v * 90))
                                    }
                                    NumberInput {
                                        Layout.preferredWidth: 82
                                        value: root.config.length; minimum: 10; maximum: 100; suffix: "%"
                                        label: "Panel length percent"
                                        onCommitted: v => root.set("length", v)
                                    }
                                }

                                FieldLabel { text: "Visibility" }
                                Segmented {
                                    Layout.fillWidth: true
                                    uniform: true
                                    options: [{ value: "always", label: "Always" }, { value: "autohide", label: "Auto-hide" }, { value: "below", label: "Below" }]
                                    value: root.config.visibility
                                    onPicked: v => root.set("visibility", v)
                                }

                                FieldLabel { text: root.vertical ? "Width" : "Height" }
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8
                                    Slider {
                                        Layout.fillWidth: true
                                        value: (root.config.size - PanelLayout.minSize) / (PanelLayout.maxSize - PanelLayout.minSize)
                                        onMoved: v => root.set("size", Math.round(PanelLayout.minSize + v * (PanelLayout.maxSize - PanelLayout.minSize)))
                                    }
                                    NumberInput {
                                        Layout.preferredWidth: 82
                                        value: root.config.size; minimum: PanelLayout.minSize; maximum: PanelLayout.maxSize; suffix: "px"
                                        label: root.vertical ? "Panel width" : "Panel height"
                                        onCommitted: v => root.set("size", v)
                                    }
                                }

                                FieldLabel { text: "Spacing" }
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8
                                    Slider {
                                        Layout.fillWidth: true
                                        value: (root.config.spacing + 16) / 32
                                        onMoved: v => root.set("spacing", Math.round(v * 32 - 16))
                                    }
                                    NumberInput {
                                        Layout.preferredWidth: 82
                                        value: root.config.spacing; minimum: -16; maximum: 16; suffix: "px"
                                        label: "Widget spacing"
                                        onCommitted: v => root.set("spacing", v)
                                    }
                                }

                                FieldLabel { text: "Monitor"; visible: root.otherScreens.length > 0 }
                                RowLayout {
                                    visible: root.otherScreens.length > 0
                                    Layout.fillWidth: true
                                    spacing: 8
                                    OptionPicker {
                                        Layout.fillWidth: true
                                        options: [{ value: "", label: "Move to monitor…" }].concat(root.moveChoices)
                                        selectedValue: ""
                                        enabled: root.moveChoices.length > 0
                                        onPicked: v => {
                                            if (!v) return
                                            const free = PanelLayout.freeEdges(v)
                                            if (free.length) Shell.moveTargetTo(v, free.includes(root.edge) ? root.edge : free[0])
                                        }
                                    }
                                    OptionPicker {
                                        Layout.fillWidth: true
                                        options: [{ value: "", label: "Copy to monitor…" }].concat(root.moveChoices)
                                        selectedValue: ""
                                        enabled: root.moveChoices.length > 0
                                        onPicked: v => { if (v) PanelLayout.clonePanel(root.output, root.edge, v) }
                                    }
                                }
                            }
                        }

                        // ═══════════════════════════════════════════════
                        // TAB 2: STYLE & COLOURS (WITH HSV COLOR PICKER)
                        // ═══════════════════════════════════════════════
                        ColumnLayout {
                            visible: root.tab === "style"
                            Layout.fillWidth: true
                            spacing: 11

                            SectionHeader { title: "Theme & typography" }

                            GridLayout {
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
                                        options: root.themeOptions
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

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8
                                Text {
                                    text: "PANEL SURFACE & COLOURS"
                                    color: Theme.accent
                                    font { family: Theme.monoFont; pixelSize: 10; bold: true; letterSpacing: 1.2 }
                                }
                                Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }
                                ArchiveActionButton {
                                    text: "Reset to theme"
                                    implicitHeight: 22
                                    horizontalPadding: 8
                                    onClicked: {
                                        PanelLayout.resetPanelStyle(root.output, root.edge)
                                        root.activeColorField = ""
                                    }
                                }
                            }

                            GridLayout {
                                Layout.fillWidth: true
                                columns: 2
                                columnSpacing: 12
                                rowSpacing: 9

                                FieldLabel { text: "Surface" }
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8
                                    Segmented {
                                        Layout.fillWidth: true
                                        uniform: true
                                        options: [{ value: "glass", label: "Glass" }, { value: "solid", label: "Solid" }]
                                        value: root.config.look
                                        onPicked: v => root.set("look", v)
                                    }
                                    Segmented {
                                        Layout.fillWidth: true
                                        uniform: true
                                        options: [{ value: "floating", label: "Float" }, { value: "flush", label: "Flush" }]
                                        value: root.config.floating ? "floating" : "flush"
                                        onPicked: v => root.set("floating", v === "floating")
                                    }
                                }

                                FieldLabel { text: "Colours" }
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    // Panel surface tint trigger.
                                    ColorSwatchButton {
                                        Layout.fillWidth: true
                                        label: "Tint: " + root.colorLabel(root.config.bgColor, "Theme")
                                        swatchColor: root.resolvePreviewColor(root.config.bgColor, Theme.base)
                                        active: root.activeColorField === "bgColor"
                                        onClicked: root.activeColorField = (root.activeColorField === "bgColor" ? "" : "bgColor")
                                    }

                                    // Panel border colour trigger.
                                    ColorSwatchButton {
                                        Layout.fillWidth: true
                                        label: "Border: " + root.colorLabel(root.config.borderColor, "Hairline")
                                        swatchColor: root.resolvePreviewColor(root.config.borderColor, Theme.hairline)
                                        active: root.activeColorField === "borderColor"
                                        onClicked: root.activeColorField = (root.activeColorField === "borderColor" ? "" : "borderColor")
                                    }
                                }
                            }

                            // Expandable HSV Color Selector (exact feel of Settings' ColourEditor).
                            Rectangle {
                                visible: root.activeColorField !== ""
                                Layout.fillWidth: true
                                implicitHeight: colorPickerCol.implicitHeight + 20
                                radius: Theme.archiveRadius
                                color: Theme.archiveDeep
                                border.width: 1
                                border.color: Theme.archiveGlowEdge

                                ColumnLayout {
                                    id: colorPickerCol
                                    anchors { fill: parent; margins: 10 }
                                    spacing: 8

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text {
                                            text: root.activeColorField === "borderColor" ? "BORDER COLOUR SELECTOR" : "PANEL TINT COLOUR SELECTOR"
                                            color: Theme.accent
                                            font { family: Theme.monoFont; pixelSize: 10; bold: true; letterSpacing: 1.0 }
                                        }
                                        Item { Layout.fillWidth: true }
                                        ArchiveActionButton {
                                            icon: "x"
                                            iconSize: 11
                                            implicitWidth: 22
                                            implicitHeight: 22
                                            onClicked: root.activeColorField = ""
                                        }
                                    }

                                    ArchiveColorPicker {
                                        Layout.fillWidth: true
                                        valueSpec: root.activeColorField === "borderColor"
                                            ? (root.config.borderColor || "") : (root.config.bgColor || "")
                                        fallbackColor: root.activeColorField === "borderColor" ? Theme.hairline : Theme.base
                                        tokenChoices: root.activeColorField === "borderColor"
                                            ? [
                                                { value: "", label: "Hairline" },
                                                { value: "accent", label: "Accent" },
                                                { value: "cyan", label: "Cyan" },
                                                { value: "rose", label: "Rose" }
                                              ]
                                            : [
                                                { value: "", label: "Theme" },
                                                { value: "crust", label: "Crust" },
                                                { value: "base", label: "Base" },
                                                { value: "surface0", label: "Surface" },
                                                { value: "accent", label: "Accent" }
                                              ]
                                        onPicked: spec => root.set(root.activeColorField, spec)
                                    }
                                }
                            }

                            GridLayout {
                                Layout.fillWidth: true
                                columns: 2
                                columnSpacing: 12
                                rowSpacing: 9

                                FieldLabel { text: "Opacity" }
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8
                                    readonly property int pct: root.config.opacity !== null && root.config.opacity !== undefined
                                        ? Math.round(root.config.opacity * 100)
                                        : Math.round((root.config.look === "solid" ? 1.0 : Theme.glass.a) * 100)
                                    Slider {
                                        Layout.fillWidth: true
                                        value: parent.pct / 100
                                        onMoved: v => root.set("opacity", Math.round(v * 100) / 100)
                                    }
                                    NumberInput {
                                        Layout.preferredWidth: 82
                                        value: parent.pct; minimum: 0; maximum: 100; suffix: "%"
                                        label: "Panel opacity percent"
                                        onCommitted: v => root.set("opacity", v / 100)
                                    }
                                }

                                FieldLabel { text: "Corners" }
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8
                                    readonly property int rad: root.config.radius !== null && root.config.radius !== undefined
                                        ? Math.round(root.config.radius)
                                        : (root.config.floating || root.config.width === "islands" || root.config.width === "capsules" || root.config.width === "dock" ? 14 : 0)
                                    Slider {
                                        Layout.fillWidth: true
                                        value: parent.rad / 32
                                        onMoved: v => root.set("radius", Math.round(v * 32))
                                    }
                                    NumberInput {
                                        Layout.preferredWidth: 82
                                        value: parent.rad; minimum: 0; maximum: 32; suffix: "px"
                                        label: "Panel corner radius"
                                        onCommitted: v => root.set("radius", v)
                                    }
                                }

                                FieldLabel { text: "Margin" }
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8
                                    readonly property int mar: root.config.margin !== null && root.config.margin !== undefined
                                        ? Math.round(root.config.margin) : (root.config.floating ? 6 : 0)
                                    Slider {
                                        Layout.fillWidth: true
                                        value: parent.mar / 24
                                        onMoved: v => root.set("margin", Math.round(v * 24))
                                    }
                                    NumberInput {
                                        Layout.preferredWidth: 82
                                        value: parent.mar; minimum: 0; maximum: 24; suffix: "px"
                                        label: "Panel edge margin"
                                        onCommitted: v => root.set("margin", v)
                                    }
                                }

                                FieldLabel { text: "Border" }
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8
                                    readonly property int bw: root.config.borderWidth !== null && root.config.borderWidth !== undefined
                                        ? Math.round(root.config.borderWidth) : 1
                                    Slider {
                                        Layout.fillWidth: true
                                        value: parent.bw / 4
                                        onMoved: v => root.set("borderWidth", Math.round(v * 4))
                                    }
                                    NumberInput {
                                        Layout.preferredWidth: 82
                                        value: parent.bw; minimum: 0; maximum: 4; suffix: "px"
                                        label: "Panel border width"
                                        onCommitted: v => root.set("borderWidth", v)
                                    }
                                }
                            }
                        }

                        // ═══════════════════════════════════════════════
                        // TAB 3: ADD WIDGETS (BUILT-IN 2-COLUMN CATALOG)
                        // ═══════════════════════════════════════════════
                        ColumnLayout {
                            visible: root.tab === "widgets"
                            Layout.fillWidth: true
                            spacing: 10

                            // Search bar.
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 32
                                radius: Theme.archiveRadius
                                color: Theme.archiveDeep
                                border.width: widgetSearch.activeFocus ? 2 : 1
                                border.color: widgetSearch.activeFocus ? Theme.accent : Theme.hairline

                                RowLayout {
                                    anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                    spacing: 8
                                    Item {
                                        Layout.preferredWidth: 16; Layout.preferredHeight: 16
                                        Icon { anchors.centerIn: parent; name: "search"; size: 13; color: Theme.subtext }
                                    }
                                    TextInput {
                                        id: widgetSearch
                                        Layout.fillWidth: true
                                        color: Theme.text
                                        font { family: Theme.monoFont; pixelSize: 11 }
                                        clip: true
                                        onTextChanged: root.widgetQuery = text
                                        Text {
                                            visible: widgetSearch.text === ""
                                            text: "Search widgets to add…"
                                            color: Theme.overlay
                                            font: widgetSearch.font
                                        }
                                    }
                                    ArchiveActionButton {
                                        visible: widgetSearch.text !== ""
                                        icon: "x"
                                        iconSize: 11
                                        implicitWidth: 20
                                        implicitHeight: 20
                                        onClicked: widgetSearch.text = ""
                                    }
                                }
                            }

                            // Category filter chips.
                            Flow {
                                Layout.fillWidth: true
                                spacing: 5
                                Repeater {
                                    model: Widgets.categories
                                    delegate: ArchiveActionButton {
                                        required property var modelData
                                        text: modelData[1]
                                        checked: root.widgetCategory === modelData[0]
                                        implicitHeight: 24
                                        horizontalPadding: 9
                                        onClicked: root.widgetCategory = modelData[0]
                                    }
                                }
                            }

                            // 2-column widget grid (stays open for comfortable multi-add).
                            GridLayout {
                                Layout.fillWidth: true
                                columns: 2
                                columnSpacing: 8
                                rowSpacing: 8

                                Repeater {
                                    model: root.shownWidgetIds
                                    delegate: Rectangle {
                                        id: wcard
                                        required property string modelData
                                        readonly property var info: Widgets.registry[modelData]
                                        readonly property bool usable: Widgets.available(modelData)
                                        Layout.fillWidth: true
                                        implicitHeight: 54
                                        radius: Theme.archiveRadius
                                        color: wArea.containsMouse && usable ? Theme.hover : Theme.archiveDeep
                                        border.width: 1
                                        border.color: wArea.containsMouse && usable ? Theme.archiveGlowEdge : Theme.hairline
                                        opacity: usable ? 1 : 0.45

                                        RowLayout {
                                            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                            spacing: 10

                                            Rectangle {
                                                Layout.preferredWidth: 30; Layout.preferredHeight: 30
                                                radius: Theme.archiveRadius - 1
                                                color: Theme.alpha(Theme.accent, 0.10)
                                                border.width: 1; border.color: Theme.hairline
                                                Icon {
                                                    anchors.centerIn: parent
                                                    name: wcard.info.icon || "app"
                                                    size: 16
                                                    color: wcard.usable ? Theme.accent : Theme.overlay
                                                }
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 1
                                                Text {
                                                    Layout.fillWidth: true
                                                    elide: Text.ElideRight
                                                    text: wcard.info.name
                                                    color: Theme.text
                                                    font { family: Theme.monoFont; pixelSize: 11; bold: true }
                                                }
                                                Text {
                                                    Layout.fillWidth: true
                                                    elide: Text.ElideRight
                                                    text: wcard.usable ? wcard.info.desc : "Not available on this machine"
                                                    color: Theme.subtext
                                                    font { family: Theme.monoFont; pixelSize: 9 }
                                                }
                                            }

                                            Item {
                                                visible: wcard.usable
                                                Layout.preferredWidth: 18; Layout.preferredHeight: 18
                                                Icon {
                                                    anchors.centerIn: parent
                                                    name: "plus"
                                                    size: 12
                                                    color: wArea.containsMouse ? Theme.accent : Theme.overlay
                                                }
                                            }
                                        }

                                        MouseArea {
                                            id: wArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: wcard.usable ? Qt.PointingHandCursor : Qt.ArrowCursor
                                            onClicked: {
                                                if (!wcard.usable) return
                                                Shell.addWidget(wcard.modelData)
                                                root.addedFlash = "+ " + wcard.info.name
                                                flashTimer.restart()
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ═══════════════════════════════════════════════
                        // TAB 4: SELECTED WIDGET OPTIONS
                        // ═══════════════════════════════════════════════
                        Loader {
                            id: widgetLoader
                            visible: root.tab === "widget"
                            Layout.fillWidth: true
                        }
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "Drag widgets on any panel to reorder · Click a widget to configure · Esc closes"
                    color: Theme.overlay
                    font { family: Theme.monoFont; pixelSize: 10 }
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: PanelLayout.hasOwnLayout(root.output) ? "Own display layout" : "Shared defaults"
                    color: Theme.cyan
                    font { family: Theme.monoFont; pixelSize: 10 }
                }
            }
        }
    }

    component SectionHeader: RowLayout {
        property string title: ""
        Layout.fillWidth: true
        spacing: 8
        Text {
            text: title.toUpperCase()
            color: Theme.accent
            font { family: Theme.monoFont; pixelSize: 10; bold: true; letterSpacing: 1.2 }
        }
        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }
    }

    component FieldLabel: Text {
        color: Theme.subtext
        font { family: Theme.monoFont; pixelSize: 11 }
        Layout.preferredWidth: 82
    }

    component NavButton: Rectangle {
        id: nb
        property string label: ""
        property string iconName: "square"
        property string badge: ""
        property bool active: false
        signal clicked()

        Layout.fillWidth: true
        implicitHeight: 32
        radius: Theme.archiveRadius - 1
        color: active ? Theme.accentSoft : nbArea.containsMouse ? Theme.hover : "transparent"
        border.width: active ? 1 : 0
        border.color: Theme.archiveGlowEdge

        Rectangle {
            visible: nb.active
            anchors { left: parent.left; top: parent.top; bottom: parent.bottom; topMargin: 6; bottomMargin: 6 }
            width: 2; radius: 1; color: Theme.accent
        }

        RowLayout {
            anchors { fill: parent; leftMargin: 10; rightMargin: 8 }
            spacing: 8
            Item {
                Layout.preferredWidth: 16; Layout.preferredHeight: 16
                Icon { anchors.centerIn: parent; name: nb.iconName; size: 13; color: nb.active ? Theme.accent : Theme.subtext }
            }
            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: nb.label
                color: nb.active ? Theme.text : Theme.subtext
                font { family: Theme.monoFont; pixelSize: 11; bold: nb.active }
            }
            Text {
                visible: nb.badge !== ""
                text: nb.badge
                color: Theme.overlay
                font { family: Theme.monoFont; pixelSize: 9 }
            }
        }

        MouseArea {
            id: nbArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: nb.clicked()
        }
    }

    component ColorSwatchButton: Rectangle {
        id: csb
        property string label: ""
        property color swatchColor: Theme.base
        property bool active: false
        signal clicked()

        implicitHeight: 30
        radius: Theme.archiveRadius - 1
        color: active ? Theme.accentSoft : csbArea.containsMouse ? Theme.hover : Theme.archiveDeep
        border.width: 1
        border.color: active ? Theme.accent : Theme.hairline

        RowLayout {
            anchors { fill: parent; leftMargin: 9; rightMargin: 9 }
            spacing: 7
            Rectangle {
                Layout.preferredWidth: 14; Layout.preferredHeight: 14
                radius: 3
                color: csb.swatchColor
                border.width: 1; border.color: Theme.hairline
            }
            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: csb.label
                color: csb.active ? Theme.text : Theme.subtext
                font { family: Theme.monoFont; pixelSize: 10; bold: csb.active }
            }
            Item {
                Layout.preferredWidth: 12; Layout.preferredHeight: 12
                Icon { anchors.centerIn: parent; name: "chevron-down"; size: 10; color: Theme.overlay }
            }
        }

        MouseArea {
            id: csbArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: csb.clicked()
        }
    }
}
