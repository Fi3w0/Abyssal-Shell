import QtQuick
import QtQuick.Controls

Rectangle {
    id: root
    property var panels: []
    property string displayName: "Shared defaults"
    property int selectedIndex: -1
    signal panelClicked(int index)

    function resolveTokenColor(spec, fallback) {
        if (!spec || spec === "") return fallback
        if (spec === "crust") return Theme.crust
        if (spec === "base") return Theme.base
        if (spec === "surface0") return Theme.surface0
        if (spec === "surface1") return Theme.surface1
        if (spec === "accent") return Theme.accent
        if (spec === "cyan") return Theme.cyan
        if (spec === "rose") return Theme.rose
        if (spec === "hairline") return Theme.edge
        return Qt.color(spec)
    }

    implicitHeight: 226
    radius: Theme.groupRadius
    border.color: Theme.edge
    gradient: Gradient {
        GradientStop { position: 0; color: Theme.backdropTop }
        GradientStop { position: 1; color: Theme.crust }
    }

    Rectangle {
        x: parent.width * 0.18
        y: parent.height * 0.23
        width: parent.width * 0.64
        height: parent.height * 0.48
        radius: Theme.square ? 3 : 7
        color: Theme.base
        border.color: Theme.edge
        Rectangle { x: 10; y: 23; width: parent.width - 20; height: 1; color: Theme.edge }
        Row { x: 10; y: 10; spacing: 4; Repeater { model: 3; Rectangle { width: 4; height: 4; radius: 2; color: Theme.overlay } } }
        Label {
            anchors.centerIn: parent
            text: root.panels.length > 0 ? "Click a panel to edit" : "Your desktop"
            color: Theme.subtext
            font.pixelSize: Theme.captionSize
        }
    }

    Repeater {
        model: root.panels
        Rectangle {
            id: bar
            required property var modelData
            required property int index
            readonly property bool vertical: modelData.edge === "left" || modelData.edge === "right"
            readonly property string mode: modelData.width || "fill"
            readonly property bool segmented: mode === "islands" || mode === "capsules"
            readonly property bool isDock: mode === "dock"
            readonly property bool isSelected: index === root.selectedIndex
            readonly property real inset: modelData.margin !== undefined && modelData.margin !== null
                ? Math.max(1, Math.min(18, Number(modelData.margin)))
                : (modelData.floating || isDock ? 10 : 1)
            readonly property real thickness: Math.max(11, Math.min(30, (modelData.size || 36) * 0.48))
            readonly property real length: (vertical ? root.height : root.width) - 2 * inset
            readonly property real extent: mode === "custom"
                ? (modelData.length || 100) / 100
                : (mode === "fit" || isDock || segmented)
                    ? Math.min(0.84, Math.max(0.28, (modelData.items || []).length * 0.055))
                    : 1
            readonly property real offset: modelData.align === "start" ? inset
                : modelData.align === "end" ? (vertical ? root.height : root.width) - (vertical ? height : width) - inset
                : ((vertical ? root.height : root.width) - (vertical ? height : width)) / 2
            readonly property real surfOpacity: modelData.opacity !== undefined && modelData.opacity !== null
                ? Math.max(0.1, Math.min(1, Number(modelData.opacity)))
                : (modelData.look === "solid" ? 1.0 : 0.82)
            readonly property color surfColor: Theme.alpha(root.resolveTokenColor(modelData.bgColor, modelData.look === "solid" ? Theme.surface0 : Theme.base), surfOpacity)
            readonly property color bdrColor: isSelected ? Theme.glow : root.resolveTokenColor(modelData.borderColor, isDock ? Theme.glowEdge : Theme.edge)
            readonly property int bdrWidth: modelData.borderWidth !== undefined && modelData.borderWidth !== null
                ? Math.max(0, Math.min(3, Math.round(Number(modelData.borderWidth)))) : 1
            readonly property real effRadius: modelData.radius !== undefined && modelData.radius !== null
                ? Math.min(thickness / 2, Number(modelData.radius) * 0.6)
                : (modelData.floating || isDock || segmented ? 6 : 0)

            width: vertical ? thickness : length * extent
            height: vertical ? length * extent : thickness
            x: vertical ? (modelData.edge === "right" ? root.width - width - inset : inset) : offset
            y: vertical ? offset : modelData.edge === "bottom" ? root.height - height - inset : inset
            radius: effRadius
            color: segmented ? "transparent" : surfColor
            border.width: segmented ? 0 : bdrWidth
            border.color: segmented ? "transparent" : bdrColor
            opacity: modelData.visibility === "autohide" ? 0.58 : 1

            // Dock subtle outer accent rim.
            Rectangle {
                visible: bar.isDock
                anchors.horizontalCenter: !bar.vertical ? parent.horizontalCenter : undefined
                anchors.verticalCenter: bar.vertical ? parent.verticalCenter : undefined
                x: bar.modelData.edge === "left" ? 0 : bar.modelData.edge === "right" ? parent.width - 2 : 0
                y: bar.modelData.edge === "top" ? 0 : bar.modelData.edge === "bottom" ? parent.height - 2 : 0
                width: bar.vertical ? 2 : Math.max(16, parent.width - 20)
                height: bar.vertical ? Math.max(16, parent.height - 20) : 2
                radius: 1
                color: Theme.alpha(Theme.accent, 0.55)
            }

            Flow {
                anchors.fill: parent
                anchors.margins: 3
                flow: bar.vertical ? Flow.TopToBottom : Flow.LeftToRight
                spacing: 3
                clip: true
                Repeater {
                    model: bar.modelData.items || []
                    Rectangle {
                        required property var modelData
                        readonly property string widgetId: typeof modelData === "string" ? modelData : modelData.id
                        readonly property bool pillItem: bar.mode === "capsules" || bar.mode === "islands"
                        width: bar.vertical ? bar.width - 6 : widgetId === "spacer" ? 12 : widgetId === "clock" ? 29 : 12
                        height: bar.vertical ? (widgetId === "clock" ? 20 : 12) : bar.height - 6
                        radius: bar.mode === "capsules" ? Math.min(width, height) / 2 : 3
                        color: widgetId === "spacer" ? "transparent" : pillItem ? bar.surfColor : Theme.glowSoft
                        border.width: widgetId === "spacer" || !pillItem ? 0 : Math.max(1, bar.bdrWidth)
                        border.color: bar.bdrColor
                        Label {
                            anchors.centerIn: parent
                            text: parent.widgetId === "clock" ? "21:47" : parent.widgetId === "spacer" ? "" : "•"
                            color: Theme.accent
                            font.pixelSize: parent.widgetId === "clock" ? 7 : 10
                        }
                        ToolTip.visible: hover.hovered
                        ToolTip.text: widgetId
                        HoverHandler { id: hover }
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.panelClicked(bar.index)
            }
        }
    }

    Label {
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 36
        anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width - 30
        horizontalAlignment: Text.AlignHCenter
        text: root.displayName
        color: Theme.subtext
        font.pixelSize: 9 * Theme.textScale
        elide: Text.ElideRight
    }
}
