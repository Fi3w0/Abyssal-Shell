import QtQuick
import QtQuick.Layouts
import "../components"
import "../services"

// Volume or mic volume slider tile.
Rectangle {
    id: sl
    // Microphone instead of the output volume.
    required property bool mic
    // 4 wide: shows the percentage and the sound page ›.
    required property bool wide
    signal pageRequested(string page)

    readonly property real value: mic ? (Audio.micMuted ? 0 : Audio.micVolume) : (Audio.muted ? 0 : Audio.volume)
    radius: Theme.archiveRadius
    color: Theme.archiveDeep
    border.width: 1
    border.color: Theme.hairline

    Text {
        x: 46; y: 8
        width: parent.width - 100
        text: sl.mic ? "Microphone" : (Audio.sink ? (Audio.sink.nickname || Audio.sinkName) : "No output")
        color: Theme.overlay
        elide: Text.ElideRight
        font { family: Theme.font; pixelSize: 10 }
    }
    RowLayout {
        anchors { fill: parent; leftMargin: 8; rightMargin: sl.wide && !sl.mic ? 2 : 12; topMargin: 12 }
        spacing: 8
        BarButton {
            implicitWidth: 30; implicitHeight: 30
            icon: sl.mic ? (Audio.micMuted ? "mic-off" : "mic")
                : Audio.muted || Audio.volume === 0 ? "volume-mute" : Audio.volume < 0.5 ? "volume-low" : "volume-high"
            iconSize: 16
            iconColor: Theme.subtext
            onClicked: sl.mic ? Audio.toggleMicMute() : Audio.toggleMute()
        }
        ThinSlider {
            Layout.fillWidth: true
            value: sl.value
            onMoved: v => sl.mic ? Audio.setMicVolume(v) : Audio.setVolume(v)
        }
        Text {
            visible: sl.wide
            text: Math.round(sl.value * 100)
            color: Theme.overlay
            horizontalAlignment: Text.AlignRight
            font { family: Theme.font; pixelSize: 10 }
            Layout.preferredWidth: 24
        }
        BarButton {
            visible: sl.wide && !sl.mic
            implicitWidth: 28; implicitHeight: 28
            icon: "chevron-right"
            iconSize: 13
            iconColor: Theme.overlay
            onClicked: sl.pageRequested("sound")
        }
    }
}
