import QtQuick
import QtQuick.Layouts
import Quickshell
import "../components"
import "../services"

// Placement and geometry: align, custom length, visibility, size, spacing,
// and move or copy the panel to another monitor.
GridLayout {
    id: placement
    required property var config
    required property string output
    required property string edge
    signal edited(string key, var value)

    readonly property bool vertical: edge === "left" || edge === "right"
    readonly property var otherScreens: Quickshell.screens.map(s => s.name).filter(n => n !== output)
    readonly property var moveChoices: otherScreens.filter(n => PanelLayout.freeEdges(n).length > 0)
        .map(n => ({ value: n, label: n }))

    Layout.fillWidth: true
    columns: 2
    columnSpacing: 12
    rowSpacing: 9

    FieldLabel { text: "Align" }
    Segmented {
        Layout.fillWidth: true
        uniform: true
        readonly property bool usable: placement.config.width === "fit" || placement.config.width === "dock"
            || placement.config.width === "custom" || !placement.config.items.some(i => i.id === "spacer")
        options: (placement.vertical ? [["start", "Top"], ["center", "Center"], ["end", "Bottom"]]
            : [["start", "Left"], ["center", "Center"], ["end", "Right"]])
            .map(o => ({ value: o[0], label: o[1], enabled: usable }))
        value: placement.config.align
        onPicked: v => placement.edited("align", v)
    }

    FieldLabel { text: "Length"; visible: placement.config.width === "custom" }
    RowLayout {
        visible: placement.config.width === "custom"
        Layout.fillWidth: true
        spacing: 8
        Slider {
            Layout.fillWidth: true
            value: (placement.config.length - 10) / 90
            onMoved: v => placement.edited("length", Math.round(10 + v * 90))
        }
        NumberInput {
            Layout.preferredWidth: 82
            value: placement.config.length; minimum: 10; maximum: 100; suffix: "%"
            label: "Panel length percent"
            onCommitted: v => placement.edited("length", v)
        }
    }

    FieldLabel { text: "Visibility" }
    Segmented {
        Layout.fillWidth: true
        uniform: true
        options: [{ value: "always", label: "Always" }, { value: "autohide", label: "Auto-hide" }, { value: "below", label: "Below" }]
        value: placement.config.visibility
        onPicked: v => placement.edited("visibility", v)
    }

    FieldLabel { text: placement.vertical ? "Width" : "Height" }
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Slider {
            Layout.fillWidth: true
            value: (placement.config.size - PanelLayout.minSize) / (PanelLayout.maxSize - PanelLayout.minSize)
            onMoved: v => placement.edited("size", Math.round(PanelLayout.minSize + v * (PanelLayout.maxSize - PanelLayout.minSize)))
        }
        NumberInput {
            Layout.preferredWidth: 82
            value: placement.config.size; minimum: PanelLayout.minSize; maximum: PanelLayout.maxSize; suffix: "px"
            label: placement.vertical ? "Panel width" : "Panel height"
            onCommitted: v => placement.edited("size", v)
        }
    }

    FieldLabel { text: "Spacing" }
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Slider {
            Layout.fillWidth: true
            value: (placement.config.spacing + 16) / 32
            onMoved: v => placement.edited("spacing", Math.round(v * 32 - 16))
        }
        NumberInput {
            Layout.preferredWidth: 82
            value: placement.config.spacing; minimum: -16; maximum: 16; suffix: "px"
            label: "Widget spacing"
            onCommitted: v => placement.edited("spacing", v)
        }
    }

    FieldLabel { text: "Monitor"; visible: placement.otherScreens.length > 0 }
    RowLayout {
        visible: placement.otherScreens.length > 0
        Layout.fillWidth: true
        spacing: 8
        OptionPicker {
            Layout.fillWidth: true
            options: [{ value: "", label: "Move to monitor…" }].concat(placement.moveChoices)
            selectedValue: ""
            enabled: placement.moveChoices.length > 0
            onPicked: v => {
                if (!v) return
                const free = PanelLayout.freeEdges(v)
                if (free.length) Shell.moveTargetTo(v, free.includes(placement.edge) ? placement.edge : free[0])
            }
        }
        OptionPicker {
            Layout.fillWidth: true
            options: [{ value: "", label: "Copy to monitor…" }].concat(placement.moveChoices)
            selectedValue: ""
            enabled: placement.moveChoices.length > 0
            onPicked: v => { if (v) PanelLayout.clonePanel(placement.output, placement.edge, v) }
        }
    }
}
