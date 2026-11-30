import QtQuick
import "../services"

// Drowned Archive glass container: crisp hairline, optional ocean gradient and
// subtle diagonal light shaft, plus signature accent corner brackets. Every
// colour derives from Theme tokens so themes and custom palettes apply live.
Rectangle {
    id: root

    property bool corners: true
    property int cornerLength: 10
    property int cornerThickness: 2
    property color cornerColor: Theme.accent
    property bool ocean: false
    property bool shaft: false
    property real oceanOpacity: 0.94

    radius: Theme.archiveGroupRadius
    color: ocean ? "transparent" : Theme.archiveGlass
    border.width: 1
    border.color: Theme.hairline

    // Ocean gradient + diagonal light shaft (only instantiated when enabled).
    Rectangle {
        visible: root.ocean
        anchors.fill: parent
        radius: root.radius
        clip: true
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            radius: root.radius
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.alpha(Theme.backdropTop, root.oceanOpacity) }
                GradientStop { position: 0.38; color: Theme.alpha(Theme.base, root.oceanOpacity) }
                GradientStop { position: 1.0; color: Theme.alpha(Theme.crust, Math.min(1, root.oceanOpacity + 0.04)) }
            }
        }

        Rectangle {
            visible: root.shaft
            x: parent.width * 0.52
            y: -parent.height * 0.35
            width: Math.max(48, parent.width * 0.16)
            height: parent.height * 1.7
            rotation: 14
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Theme.alpha(Theme.accent, 0) }
                GradientStop { position: 0.5; color: Theme.alpha(Theme.accent, 0.055) }
                GradientStop { position: 1.0; color: Theme.alpha(Theme.accent, 0) }
            }
        }
    }

    // Diagonal corner brackets (top-left and bottom-right).
    Repeater {
        model: root.corners ? 2 : 0
        Item {
            required property int index
            x: index === 0 ? 0 : parent.width - root.cornerLength
            y: index === 0 ? 0 : parent.height - root.cornerLength
            width: root.cornerLength
            height: root.cornerLength
            Accessible.ignored: true

            Rectangle {
                width: root.cornerLength
                height: root.cornerThickness
                y: index === 0 ? 0 : root.cornerLength - root.cornerThickness
                color: root.cornerColor
            }
            Rectangle {
                width: root.cornerThickness
                height: root.cornerLength
                x: index === 0 ? 0 : root.cornerLength - root.cornerThickness
                color: root.cornerColor
            }
        }
    }
}
