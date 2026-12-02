import QtQuick
import QtQuick.Layouts
import "../services"

// Fixed-width label column for the workbench's two-column option grids.
Text {
    color: Theme.subtext
    font { family: Theme.monoFont; pixelSize: 11 }
    Layout.preferredWidth: 82
}
