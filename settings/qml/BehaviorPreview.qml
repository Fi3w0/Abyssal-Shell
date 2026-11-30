import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

SettingGroup {
    id: root
    objectName: "behaviorPreview"
    property string pageId: "windows"
    property int revision: 0
    property real progress: 0
    property bool hasPlayed: false
    property bool expanded: false
    readonly property bool compact: pageId === "windows" && !expanded
    readonly property real previewGap: compact ? Math.min(8, gaps) : gaps
    readonly property bool playing: playback.running
    readonly property bool workspace: pageId === "workspaces"
    readonly property bool motion: pageId === "motion"
    readonly property string engine: { revision; return Store.desktopValue("engine", "classic"); }
    readonly property string classicLayout: { revision; return Store.desktopValue("layout", "bsp"); }
    readonly property string modeLabel: engine === "scroll" ? "Scroll · columns"
        : engine === "ocean" ? "Ocean · open canvas"
        : classicLayout === "floating" ? "Classic · floating"
        : "Classic · tiling"
    readonly property real gaps: { revision; return Math.min(24, Store.desktopValue("gaps", 8)); }
    readonly property real proportion: { revision; return Store.desktopValue("scroll.tile_proportion", .5); }
    readonly property real border: { revision; return Store.desktopValue("border.width", 2); }
    readonly property real corners: { revision; return Store.desktopValue("rounding.radius", 12); }
    readonly property bool animationsEnabled: { revision; return Store.desktopValue("animations.enabled", true) && (!workspace || Store.desktopValue("animations.workspace.enabled", false)); }
    readonly property string workspaceStyle: { revision; return Store.desktopValue("animations.workspace.style", "slide-fade"); }
    readonly property int milliseconds: { revision; return Math.max(1, Store.desktopValue(workspace ? "animations.workspace.duration" : "animations.open.duration", workspace ? 220 : 190) * Store.desktopValue("animations.slowdown", 1)); }
    Connections { target: Store; function onChanged() { root.revision++; } }
    onPageIdChanged: { playback.stop(); progress = 0; hasPlayed = false; }
    function play() { hasPlayed = true; playback.restart(); }
    // User-requested playback is separate from automatic Settings animations.
    SequentialAnimation {
        id: playback
        PropertyAction { target: root; property: "progress"; value: 0 }
        // Give an explicit replay a visible starting frame, even for fast presets.
        PauseAnimation { duration: root.motion && root.animationsEnabled ? 120 : 0 }
        NumberAnimation { target: root; property: "progress"; to: 1; duration: root.animationsEnabled ? root.milliseconds : 0; easing.type: Easing.OutCubic }
    }
    padding: root.compact ? 10 * Theme.density : 14 * Theme.density
    headerAccessory: Component {
        ArchiveButton {
            objectName: "expandBehaviorPreview"
            visible: root.pageId === "windows"
            text: root.expanded ? "Collapse preview" : "Expand preview"
            onClicked: root.expanded = !root.expanded
        }
    }
    title: workspace ? "Workspace transition preview" : motion ? "Window opening preview" : "Layout preview"
    component WindowScene: Item {
        id: scene
        property bool incoming: false
        Row {
            x: root.previewGap
            y: root.previewGap + (root.compact ? 0 : 20)
            spacing: root.previewGap
            Repeater {
                model: root.engine === "ocean" ? 4 : 3
                Rectangle {
                    required property int index
                    objectName: index === 0 && !scene.incoming ? "animatedPreviewWindow" : ""
                    width: root.engine === "scroll" ? (scene.width - 4 * root.previewGap) * root.proportion : Math.max(10, (scene.width - 4 * root.previewGap) / 3)
                    height: Math.max(20, scene.height - 2 * root.previewGap - (root.compact ? 0 : 20) - (root.engine === "ocean" ? index * 12 : 0))
                    y: root.engine === "ocean" ? index * 6 : 0
                    radius: Math.min(24, root.corners)
                    color: index === (scene.incoming ? 1 : 0) ? Theme.glowSoft : Theme.glass
                    border.color: index === (scene.incoming ? 1 : 0) ? Theme.glow : Theme.edge
                    border.width: Math.max(1, root.border)
                    opacity: root.motion && root.hasPlayed && index === 0 ? root.progress : 1
                    scale: root.motion && root.hasPlayed && index === 0 ? .8 + .2 * root.progress : 1
                    Label { anchors.centerIn: parent; text: "Window " + (parent.index + 1); color: Theme.subtext; font.pixelSize: Theme.captionSize }
                }
            }
        }
        Label { visible: !root.compact; x: root.previewGap; y: 6; text: root.workspace ? (scene.incoming ? "Workspace 2" : "Workspace 1") : root.modeLabel; color: Theme.subtext; font.pixelSize: Theme.captionSize }
    }
    Rectangle {
        id: viewport
        objectName: "behaviorPreviewViewport"
        Layout.fillWidth: true
        Layout.preferredHeight: root.compact ? 60 * Theme.textScale : 180
        color: Theme.deep
        radius: Theme.radius
        clip: true
        WindowScene {
            objectName: "outgoingWorkspacePreview"
            width: viewport.width
            height: viewport.height
            x: root.workspace && root.workspaceStyle !== "fade" ? -width * root.progress : 0
            opacity: root.workspace && root.workspaceStyle !== "slide" ? 1 - root.progress : 1
        }
        WindowScene {
            objectName: "incomingWorkspacePreview"
            incoming: true
            visible: root.workspace
            width: viewport.width
            height: viewport.height
            x: root.workspaceStyle === "fade" ? 0 : width * (1 - root.progress)
            opacity: root.workspaceStyle === "slide" ? 1 : root.progress
        }
    }
    Label {
        visible: !root.compact
        text: (root.workspace || root.motion) && !root.animationsEnabled ? "This animation is disabled in the desktop draft; the preview switches instantly." : root.workspace || root.motion ? "Play the current draft locally. Reduce motion still applies to automatic Settings effects." : "Illustration of the current draft"
        color: Theme.subtext
        wrapMode: Text.WordWrap
        Layout.fillWidth: true
        font.pixelSize: Theme.captionSize
    }
    ArchiveButton { objectName: "playBehaviorPreview"; visible: root.motion || root.workspace; text: "Play preview"; onClicked: root.play() }
}
