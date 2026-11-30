import QtQuick
import QtTest
import "../components"
import "../services"

Item {
    width: 360
    height: 360

    ArchiveColorPicker {
        id: picker
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
        property string lastPicked: ""
        onPicked: spec => { lastPicked = spec; valueSpec = spec }
    }

    TestCase {
        name: "ArchiveColorPickerTests"
        when: windowShown

        function test_planeDragAndTokenBinding() {
            const plane = findChild(picker, "colorPlane")
            verify(plane !== null)
            // Click near top-right of HSV plane -> vivid hex colour.
            mouseClick(plane, plane.width * 0.85, plane.height * 0.2)
            verify(picker.lastPicked.startsWith("#"))
            compare(picker.lastPicked.length, 7)

            // Picking a token spec resolves dynamically from Theme.
            picker.valueSpec = "accent"
            compare(picker.resolvedColor.toString(), Theme.accent.toString())
            picker.valueSpec = ""
            compare(picker.resolvedColor.toString(), Theme.base.toString())
        }
    }
}
