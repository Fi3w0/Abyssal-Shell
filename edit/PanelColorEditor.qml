import QtQuick
import QtQuick.Layouts
import "../components"
import "../services"

// Panel surface and colours: glass/solid and float/flush, tint and border
// swatches with the expandable HSV picker, and reset to theme.
ColumnLayout {
    id: colours
    required property var config
    required property string output
    required property string edge
    signal edited(string key, var value)

    property string activeColorField: "" // "" | bgColor | borderColor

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

    spacing: 11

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
                PanelLayout.resetPanelStyle(colours.output, colours.edge)
                colours.activeColorField = ""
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
                value: colours.config.look
                onPicked: v => colours.edited("look", v)
            }
            Segmented {
                Layout.fillWidth: true
                uniform: true
                options: [{ value: "floating", label: "Float" }, { value: "flush", label: "Flush" }]
                value: colours.config.floating ? "floating" : "flush"
                onPicked: v => colours.edited("floating", v === "floating")
            }
        }

        FieldLabel { text: "Colours" }
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            // Panel surface tint trigger.
            ColorSwatchButton {
                Layout.fillWidth: true
                label: "Tint: " + colours.colorLabel(colours.config.bgColor, "Theme")
                swatchColor: colours.resolvePreviewColor(colours.config.bgColor, Theme.base)
                active: colours.activeColorField === "bgColor"
                onClicked: colours.activeColorField = (colours.activeColorField === "bgColor" ? "" : "bgColor")
            }

            // Panel border colour trigger.
            ColorSwatchButton {
                Layout.fillWidth: true
                label: "Border: " + colours.colorLabel(colours.config.borderColor, "Hairline")
                swatchColor: colours.resolvePreviewColor(colours.config.borderColor, Theme.hairline)
                active: colours.activeColorField === "borderColor"
                onClicked: colours.activeColorField = (colours.activeColorField === "borderColor" ? "" : "borderColor")
            }
        }
    }

    // Expandable HSV Color Selector (exact feel of Settings' ColourEditor).
    Rectangle {
        visible: colours.activeColorField !== ""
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
                    text: colours.activeColorField === "borderColor" ? "BORDER COLOUR SELECTOR" : "PANEL TINT COLOUR SELECTOR"
                    color: Theme.accent
                    font { family: Theme.monoFont; pixelSize: 10; bold: true; letterSpacing: 1.0 }
                }
                Item { Layout.fillWidth: true }
                ArchiveActionButton {
                    icon: "x"
                    iconSize: 11
                    implicitWidth: 22
                    implicitHeight: 22
                    onClicked: colours.activeColorField = ""
                }
            }

            ArchiveColorPicker {
                Layout.fillWidth: true
                valueSpec: colours.activeColorField === "borderColor"
                    ? (colours.config.borderColor || "") : (colours.config.bgColor || "")
                fallbackColor: colours.activeColorField === "borderColor" ? Theme.hairline : Theme.base
                tokenChoices: colours.activeColorField === "borderColor"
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
                onPicked: spec => colours.edited(colours.activeColorField, spec)
            }
        }
    }
}
