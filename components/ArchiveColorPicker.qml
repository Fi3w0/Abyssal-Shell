import QtQuick
import QtQuick.Layouts
import "../services"

// Interactive HSV colour selector for live shell editing, matching Abyssal
// Settings' ColourEditor. Supports binding to a Theme role (empty = inherit,
// or "crust", "base", "surface0", "surface1", "accent", "cyan", "rose") OR
// picking any custom #rrggbb colour on the 2D HSV plane + sliders + hex field.
// Pure QtQuick, integer pixelSizes, theme-driven chrome.
ColumnLayout {
    id: root

    property string valueSpec: ""
    property color fallbackColor: Theme.base
    property var tokenChoices: [
        { value: "", label: "Theme" },
        { value: "crust", label: "Crust" },
        { value: "base", label: "Base" },
        { value: "surface0", label: "Surface" },
        { value: "accent", label: "Accent" },
        { value: "cyan", label: "Cyan" }
    ]

    signal picked(string spec)

    function resolveColor(spec) {
        if (!spec || spec === "") return root.fallbackColor
        const tok = ({
            crust: Theme.crust, base: Theme.base, surface0: Theme.surface0,
            surface1: Theme.surface1, accent: Theme.accent, cyan: Theme.cyan,
            rose: Theme.rose, hairline: Theme.hairline
        })[spec]
        if (tok !== undefined) return tok
        return String(spec).startsWith("#") ? Qt.color(spec) : root.fallbackColor
    }

    function toHex6(c) {
        const ch = v => Math.max(0, Math.min(255, Math.round(v * 255))).toString(16).padStart(2, "0")
        return "#" + ch(c.r) + ch(c.g) + ch(c.b)
    }

    readonly property color resolvedColor: resolveColor(valueSpec)
    property real hue: resolvedColor.hsvHue >= 0 ? resolvedColor.hsvHue : 0.65
    readonly property real sat: resolvedColor.hsvSaturation
    readonly property real val: resolvedColor.hsvValue

    onResolvedColorChanged: {
        if (resolvedColor.hsvHue >= 0) hue = resolvedColor.hsvHue
    }

    function emitHsv(h, s, v) {
        hue = Math.max(0, Math.min(1, h))
        const c = Qt.hsva(hue, Math.max(0, Math.min(1, s)), Math.max(0, Math.min(1, v)), 1)
        picked(toHex6(c))
    }

    spacing: 8

    // Quick theme-token chips (keeps themes dynamic when bound to a role).
    Flow {
        Layout.fillWidth: true
        spacing: 5
        Repeater {
            model: root.tokenChoices
            delegate: Rectangle {
                id: chip
                required property var modelData
                readonly property bool selected: root.valueSpec === modelData.value
                implicitWidth: chipRow.implicitWidth + 14
                implicitHeight: 24
                radius: Theme.archiveRadius - 1
                color: selected ? Theme.accentSoft : chipArea.containsMouse ? Theme.hover : Theme.archiveDeep
                border.width: 1
                border.color: selected ? Theme.archiveGlowEdge : Theme.hairline

                Row {
                    id: chipRow
                    anchors.centerIn: parent
                    spacing: 5
                    Rectangle {
                        visible: chip.modelData.value !== ""
                        anchors.verticalCenter: parent.verticalCenter
                        width: 10; height: 10; radius: 3
                        color: root.resolveColor(chip.modelData.value)
                        border.width: 1
                        border.color: Theme.hairline
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: chip.modelData.label
                        color: chip.selected ? Theme.text : Theme.subtext
                        font { family: Theme.monoFont; pixelSize: 10; bold: chip.selected }
                    }
                }
                MouseArea {
                    id: chipArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.picked(chip.modelData.value)
                }
            }
        }
    }

    // 2D Saturation / Brightness plane.
    Rectangle {
        id: plane
        objectName: "colorPlane"
        Layout.fillWidth: true
        implicitHeight: 112
        radius: Theme.archiveRadius - 1
        clip: true
        color: Qt.hsva(root.hue, 1, 1, 1)
        border.width: 1
        border.color: Theme.hairline

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 1) }
                GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 0) }
            }
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.rgba(0, 0, 0, 0) }
                GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 1) }
            }
        }
        Rectangle {
            x: Math.max(0, Math.min(parent.width - width, root.sat * parent.width - width / 2))
            y: Math.max(0, Math.min(parent.height - height, (1 - root.val) * parent.height - height / 2))
            width: 12; height: 12; radius: 6
            color: "transparent"
            border.width: 2
            border.color: Qt.rgba(1, 1, 1, 1)
            Rectangle {
                anchors { fill: parent; margins: 2 }
                radius: 4; color: "transparent"
                border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.7)
            }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.CrossCursor
            function pick(m) {
                root.emitHsv(root.hue, Math.max(0, Math.min(1, m.x / width)), 1 - Math.max(0, Math.min(1, m.y / height)))
            }
            onPressed: m => pick(m)
            onPositionChanged: m => { if (pressed) pick(m) }
        }
    }

    // Hue rainbow bar.
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Text {
            text: "H"
            color: Theme.subtext
            font { family: Theme.monoFont; pixelSize: 10 }
            Layout.preferredWidth: 12
        }
        Item {
            Layout.fillWidth: true
            implicitHeight: 16
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width; height: 6; radius: 3
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Qt.hsva(0, 1, 1, 1) }
                    GradientStop { position: 1 / 6; color: Qt.hsva(1 / 6, 1, 1, 1) }
                    GradientStop { position: 2 / 6; color: Qt.hsva(2 / 6, 1, 1, 1) }
                    GradientStop { position: 3 / 6; color: Qt.hsva(3 / 6, 1, 1, 1) }
                    GradientStop { position: 4 / 6; color: Qt.hsva(4 / 6, 1, 1, 1) }
                    GradientStop { position: 5 / 6; color: Qt.hsva(5 / 6, 1, 1, 1) }
                    GradientStop { position: 1; color: Qt.hsva(1, 1, 1, 1) }
                }
            }
            Rectangle {
                x: Math.max(0, Math.min(parent.width - width, root.hue * parent.width - width / 2))
                anchors.verticalCenter: parent.verticalCenter
                width: 12; height: 12; radius: 6
                color: Theme.text
                border.width: 2
                border.color: Theme.crust
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                function pick(m) { root.emitHsv(Math.max(0, Math.min(1, m.x / width)), root.sat, root.val) }
                onPressed: m => pick(m)
                onPositionChanged: m => { if (pressed) pick(m) }
            }
        }
        Text {
            text: Math.round(root.hue * 360) + "°"
            color: Theme.subtext
            font { family: Theme.monoFont; pixelSize: 10 }
            Layout.preferredWidth: 34
            horizontalAlignment: Text.AlignRight
        }
    }

    // Saturation & Brightness thin sliders.
    Repeater {
        model: [
            { tag: "S", val: root.sat, isSat: true },
            { tag: "V", val: root.val, isSat: false }
        ]
        delegate: RowLayout {
            required property var modelData
            Layout.fillWidth: true
            spacing: 8
            Text {
                text: modelData.tag
                color: Theme.subtext
                font { family: Theme.monoFont; pixelSize: 10 }
                Layout.preferredWidth: 12
            }
            Item {
                Layout.fillWidth: true
                implicitHeight: 16
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width; height: 4; radius: 2
                    color: Theme.alpha(Theme.text, 0.14)
                    Rectangle {
                        width: parent.width * modelData.val
                        height: parent.height; radius: 2
                        color: Theme.accent
                    }
                }
                Rectangle {
                    x: Math.max(0, Math.min(parent.width - width, modelData.val * parent.width - width / 2))
                    anchors.verticalCenter: parent.verticalCenter
                    width: 10; height: 10; radius: 5
                    color: Theme.text
                    border.width: 1
                    border.color: Theme.crust
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    function pick(m) {
                        const v = Math.max(0, Math.min(1, m.x / width))
                        root.emitHsv(root.hue, modelData.isSat ? v : root.sat, modelData.isSat ? root.val : v)
                    }
                    onPressed: m => pick(m)
                    onPositionChanged: m => { if (pressed) pick(m) }
                }
            }
            Text {
                text: Math.round(modelData.val * 100) + "%"
                color: Theme.subtext
                font { family: Theme.monoFont; pixelSize: 10 }
                Layout.preferredWidth: 34
                horizontalAlignment: Text.AlignRight
            }
        }
    }

    // Swatch + hex input + RGB summary.
    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Rectangle {
            Layout.preferredWidth: 26; Layout.preferredHeight: 26
            radius: Theme.archiveRadius - 1
            color: root.resolvedColor
            border.width: 1; border.color: Theme.hairline
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 26
            radius: Theme.archiveRadius - 1
            color: Theme.archiveDeep
            border.width: hexIn.activeFocus ? 2 : 1
            border.color: hexIn.activeFocus ? Theme.accent : Theme.hairline

            TextInput {
                id: hexIn
                objectName: "colorHexInput"
                anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                verticalAlignment: TextInput.AlignVCenter
                text: root.toHex6(root.resolvedColor)
                maximumLength: 7
                color: Theme.text
                font { family: Theme.monoFont; pixelSize: 11 }
                validator: RegularExpressionValidator { regularExpression: /#[0-9a-fA-F]{6}/ }
                onEditingFinished: {
                    if (acceptableInput) root.picked(text.toLowerCase())
                }
            }
        }

        Text {
            text: Math.round(root.resolvedColor.r * 255) + "/" + Math.round(root.resolvedColor.g * 255) + "/" + Math.round(root.resolvedColor.b * 255)
            color: Theme.overlay
            font { family: Theme.monoFont; pixelSize: 10 }
        }
    }
}
