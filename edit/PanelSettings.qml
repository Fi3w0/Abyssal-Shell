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
// Composition root: each section lives in its own file in edit/.
PanelWindow {
    id: root
    required property var panelWindow
    required property var config
    required property string output

    readonly property string edge: config.edge
    readonly property var widgetSelection: Shell.widgetTarget && Shell.widgetTarget.output === output
        && Shell.widgetTarget.edge === edge ? Shell.widgetTarget : null
    readonly property string widgetKey: widgetSelection
        ? [widgetSelection.output, widgetSelection.edge, widgetSelection.index, widgetSelection.id].join("|") : ""

    property string tab: "layout"        // layout | style | widgets | widget
    property bool presetsOpen: false
    property string addedFlash: ""

    function set(key, value) { PanelLayout.setPanel(output, edge, key, value) }

    function flash(text) {
        addedFlash = text
        flashTimer.restart()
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
            PanelEditHeader {
                Layout.fillWidth: true
                output: root.output
                edge: root.edge
                presetsOpen: root.presetsOpen
                addedFlash: root.addedFlash
                onPresetsToggled: root.presetsOpen = !root.presetsOpen
            }

            // Optional inline Presets chooser strip.
            PresetStrip {
                visible: root.presetsOpen
                Layout.fillWidth: true
                output: root.output
                onClosed: root.presetsOpen = false
            }

            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }

            // ── Body: Left Navigation Rail + Right Live Workspace ───────
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 14

                EditNavRail {
                    Layout.preferredWidth: 162
                    Layout.fillHeight: true
                    tab: root.tab
                    widgetSelection: root.widgetSelection
                    output: root.output
                    edge: root.edge
                    onTabPicked: t => root.tab = t
                    onFlash: t => root.flash(t)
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

                        // TAB 1: LAYOUT & SIZE
                        ColumnLayout {
                            visible: root.tab === "layout"
                            Layout.fillWidth: true
                            spacing: 12

                            SectionHeader { title: "Bar shape" }
                            PanelShapePicker {
                                config: root.config
                                onEdited: (key, value) => root.set(key, value)
                            }
                            SectionHeader { title: "Placement & geometry" }
                            PanelPlacement {
                                config: root.config
                                output: root.output
                                edge: root.edge
                                onEdited: (key, value) => root.set(key, value)
                            }
                        }

                        // TAB 2: STYLE & COLOURS (WITH HSV COLOR PICKER)
                        ColumnLayout {
                            visible: root.tab === "style"
                            Layout.fillWidth: true
                            spacing: 11

                            SectionHeader { title: "Theme & typography" }
                            ThemePicker {}
                            PanelColorEditor {
                                Layout.fillWidth: true
                                config: root.config
                                output: root.output
                                edge: root.edge
                                onEdited: (key, value) => root.set(key, value)
                            }
                            PanelStyleSliders {
                                config: root.config
                                onEdited: (key, value) => root.set(key, value)
                            }
                        }

                        // TAB 3: ADD WIDGETS (BUILT-IN 2-COLUMN CATALOG)
                        WidgetCatalog {
                            visible: root.tab === "widgets"
                            Layout.fillWidth: true
                            onFlash: t => root.flash(t)
                        }

                        // TAB 4: SELECTED WIDGET OPTIONS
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
}
