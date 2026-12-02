import QtQuick
import QtQuick.Layouts
import "../components"
import "../services"

// Inline "apply preset" chooser shown under the workbench header.
Rectangle {
    id: strip
    required property string output
    signal closed()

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
                    PanelLayout.applyPreset(strip.output, modelData)
                    const list = PanelLayout.panelsFor(strip.output)
                    if (list.length) Shell.selectPanel(strip.output, list[0].edge)
                    strip.closed()
                }
            }
        }
        Item { Layout.fillWidth: true }
        ArchiveActionButton {
            icon: "x"
            iconSize: 11
            implicitWidth: 24
            implicitHeight: 24
            onClicked: strip.closed()
        }
    }
}
