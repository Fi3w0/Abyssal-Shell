import QtQuick
import QtQuick.Layouts
import "../components"
import "../services"

// Panel opacity, corner radius, edge margin and border width, each a slider
// paired with a number field.
GridLayout {
    id: sliders
    required property var config
    signal edited(string key, var value)

    Layout.fillWidth: true
    columns: 2
    columnSpacing: 12
    rowSpacing: 9

    FieldLabel { text: "Opacity" }
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        readonly property int pct: sliders.config.opacity !== null && sliders.config.opacity !== undefined
            ? Math.round(sliders.config.opacity * 100)
            : Math.round((sliders.config.look === "solid" ? 1.0 : Theme.glass.a) * 100)
        Slider {
            Layout.fillWidth: true
            value: parent.pct / 100
            onMoved: v => sliders.edited("opacity", Math.round(v * 100) / 100)
        }
        NumberInput {
            Layout.preferredWidth: 82
            value: parent.pct; minimum: 0; maximum: 100; suffix: "%"
            label: "Panel opacity percent"
            onCommitted: v => sliders.edited("opacity", v / 100)
        }
    }

    FieldLabel { text: "Corners" }
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        readonly property int rad: sliders.config.radius !== null && sliders.config.radius !== undefined
            ? Math.round(sliders.config.radius)
            : (sliders.config.floating || sliders.config.width === "islands" || sliders.config.width === "capsules" || sliders.config.width === "dock" ? 14 : 0)
        Slider {
            Layout.fillWidth: true
            value: parent.rad / 32
            onMoved: v => sliders.edited("radius", Math.round(v * 32))
        }
        NumberInput {
            Layout.preferredWidth: 82
            value: parent.rad; minimum: 0; maximum: 32; suffix: "px"
            label: "Panel corner radius"
            onCommitted: v => sliders.edited("radius", v)
        }
    }

    FieldLabel { text: "Margin" }
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        readonly property int mar: sliders.config.margin !== null && sliders.config.margin !== undefined
            ? Math.round(sliders.config.margin) : (sliders.config.floating ? 6 : 0)
        Slider {
            Layout.fillWidth: true
            value: parent.mar / 24
            onMoved: v => sliders.edited("margin", Math.round(v * 24))
        }
        NumberInput {
            Layout.preferredWidth: 82
            value: parent.mar; minimum: 0; maximum: 24; suffix: "px"
            label: "Panel edge margin"
            onCommitted: v => sliders.edited("margin", v)
        }
    }

    FieldLabel { text: "Border" }
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        readonly property int bw: sliders.config.borderWidth !== null && sliders.config.borderWidth !== undefined
            ? Math.round(sliders.config.borderWidth) : 1
        Slider {
            Layout.fillWidth: true
            value: parent.bw / 4
            onMoved: v => sliders.edited("borderWidth", Math.round(v * 4))
        }
        NumberInput {
            Layout.preferredWidth: 82
            value: parent.bw; minimum: 0; maximum: 4; suffix: "px"
            label: "Panel border width"
            onCommitted: v => sliders.edited("borderWidth", v)
        }
    }
}
