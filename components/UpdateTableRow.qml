import QtQuick
import QtQuick.Layouts
import "../services"

// One Apdatifier-classic table row with aligned monospace version diff,
// centered category icon, lit-edge important/expanded states, and an inline
// action drawer for single-package upgrade and ignore. Zero hardcoded colours.
Item {
    id: root

    required property var entry
    property bool extended: false
    property bool expanded: false
    property bool alternating: false
    property int currentColWidth: 84
    property int newColWidth: 96
    property int repoColWidth: 66
    property bool upgrading: false

    signal toggleExpand()
    signal upgradeRequested(string source, string pkgId, string repo)
    signal ignoreRequested(string pkgName)

    readonly property string pkgName: entry.name || ""
    readonly property string pkgId: entry.pkgId || pkgName
    readonly property bool important: entry.important === true
    readonly property bool isDep: entry.reason === "dependency"
    readonly property string category: pkgName.includes("/") ? pkgName.replace(/\/.*$/, "/") : ""
    readonly property string shortName: pkgName.includes("/") ? pkgName.replace(/^.*\//, "") : pkgName
    readonly property string subId: entry.source === "flatpak" && pkgId !== pkgName ? pkgId : ""
    readonly property string iconName: entry.icon || "package"
    readonly property color iconColor: important ? Theme.rose
        : entry.source === "firmware" ? Theme.warn
        : entry.source === "flatpak" ? Theme.success
        : iconName === "globe" || iconName === "terminal" ? Theme.cyan
        : isDep ? Theme.overlay
        : Theme.accent
    readonly property color repoColor: entry.source === "firmware" ? Theme.warn
        : entry.source === "flatpak" ? Theme.success
        : entry.repo === "aur" ? Theme.cyan
        : root.expanded ? Theme.accent
        : Theme.subtext
    readonly property color litEdgeColor: root.expanded ? Theme.accent
        : root.important ? Theme.rose
        : root.extended ? root.iconColor
        : "transparent"

    // Split new version against old at separator boundaries so only changed
    // segments glow (e.g. "6.13.4 -> 6.13.[8]").
    readonly property var verParts: {
        const oldV = String(entry.old || "")
        const newV = String(entry.new || "")
        let i = 0
        while (i < oldV.length && i < newV.length && oldV[i] === newV[i]) i++
        while (i > 0 && !".-_:+~".includes(newV[i - 1])) i--
        return [newV.slice(0, i), newV.slice(i)]
    }

    function esc(s) {
        return String(s || "").replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
    }

    implicitHeight: contentCol.implicitHeight + (root.extended ? 16 : 8)
    activeFocusOnTab: true
    Accessible.role: Accessible.ListItem
    Accessible.name: pkgName + " " + (entry.old || "") + " to " + (entry.new || "")

    Keys.onReturnPressed: root.toggleExpand()
    Keys.onSpacePressed: root.toggleExpand()

    Rectangle {
        anchors.fill: parent
        radius: root.expanded || root.extended ? Theme.archiveRadius : 5
        color: root.expanded ? Theme.archiveDeep
            : rowArea.containsMouse ? Theme.hover
            : root.important ? Theme.alpha(Theme.rose, 0.06)
            : root.extended ? Theme.alpha(Theme.crust, 0.56)
            : root.alternating ? Theme.alpha(Theme.text, 0.025)
            : "transparent"
        border.width: root.expanded || root.extended || root.activeFocus ? 1 : 0
        border.color: root.activeFocus ? Theme.accent
            : root.expanded ? Theme.archiveGlowEdge
            : Theme.hairline
        Behavior on color { ColorAnimation { duration: 110 } }
    }

    // Lit left-edge bar for important, expanded, or extended rows.
    Rectangle {
        visible: root.litEdgeColor.a > 0
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom; topMargin: root.expanded ? 0 : 4; bottomMargin: root.expanded ? 0 : 4 }
        width: root.expanded ? 3 : 2
        radius: 1
        color: root.litEdgeColor
    }

    ColumnLayout {
        id: contentCol
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 8; rightMargin: 8 }
        spacing: 6

        // Primary table row (aligned columns).
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            // Fixed-size box so every category icon is dead-center.
            Item {
                Layout.preferredWidth: 18
                Layout.preferredHeight: 18
                Layout.alignment: Qt.AlignVCenter
                Icon {
                    anchors.centerIn: parent
                    name: root.iconName
                    size: 13
                    color: root.iconColor
                }
            }

            // Package name + optional dep/appId tag.
            RowLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 100
                spacing: 5

                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideMiddle
                    textFormat: Text.StyledText
                    text: "<font color='" + Theme.overlay + "'>" + root.esc(root.category) + "</font>"
                        + "<font color='" + (root.important ? Theme.rose : root.isDep ? Theme.subtext : Theme.text) + "'><b>" + root.esc(root.shortName) + "</b></font>"
                        + (root.subId !== "" ? " <font color='" + Theme.overlay + "'>" + root.esc(root.subId) + "</font>" : "")
                    font { family: Theme.monoFont; pixelSize: 12 }
                }

                Rectangle {
                    visible: root.isDep
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: depLabel.implicitWidth + 8
                    implicitHeight: 15
                    radius: 3
                    color: Theme.archiveDeep
                    border.width: 1
                    border.color: Theme.hairline
                    Text {
                        id: depLabel
                        anchors.centerIn: parent
                        text: qsTr("dep")
                        color: Theme.overlay
                        font { family: Theme.monoFont; pixelSize: 9 }
                    }
                }
            }

            // CURRENT column (right-aligned monospace).
            Text {
                Layout.preferredWidth: root.currentColWidth
                Layout.alignment: Qt.AlignVCenter
                horizontalAlignment: Text.AlignRight
                elide: Text.ElideLeft
                text: root.entry.old || "?"
                color: Theme.overlay
                font { family: Theme.monoFont; pixelSize: 11 }
            }

            // Arrow separator.
            Text {
                Layout.alignment: Qt.AlignVCenter
                text: "→"
                color: Theme.overlay
                font { family: Theme.monoFont; pixelSize: 11 }
            }

            // NEW column (left-aligned monospace, changed part lit).
            Text {
                Layout.preferredWidth: root.newColWidth
                Layout.alignment: Qt.AlignVCenter
                elide: Text.ElideRight
                textFormat: Text.StyledText
                text: "<font color='" + Theme.subtext + "'>" + root.esc(root.verParts[0]) + "</font>"
                    + "<font color='" + (root.important ? Theme.rose : Theme.accent) + "'><b>" + root.esc(root.verParts[1]) + "</b></font>"
                font { family: Theme.monoFont; pixelSize: 11 }
            }

            // REPO badge column.
            Rectangle {
                Layout.preferredWidth: root.repoColWidth
                Layout.preferredHeight: 17
                Layout.alignment: Qt.AlignVCenter
                radius: 4
                color: root.entry.source === "firmware" ? Theme.alpha(Theme.warn, 0.12)
                    : root.entry.source === "flatpak" ? Theme.alpha(Theme.success, 0.11)
                    : root.expanded ? Theme.accentSoft
                    : Theme.archiveDeep
                border.width: 1
                border.color: root.entry.source === "firmware" ? Theme.alpha(Theme.warn, 0.30)
                    : root.entry.source === "flatpak" ? Theme.alpha(Theme.success, 0.28)
                    : root.expanded ? Theme.archiveGlowEdge
                    : Theme.hairline

                Text {
                    anchors.centerIn: parent
                    width: parent.width - 6
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: root.entry.repo || root.entry.source || ""
                    color: root.repoColor
                    font { family: Theme.monoFont; pixelSize: 10 }
                }
            }
        }

        // Extended mode inline description (when not expanded).
        Text {
            visible: root.extended && !root.expanded
            Layout.fillWidth: true
            Layout.leftMargin: 24
            elide: Text.ElideRight
            text: [root.entry.desc, root.entry.reason === "explicit" ? qsTr("selected") : root.entry.reason, root.entry.repo]
                .filter(s => s).join(" · ") || qsTr("Package update")
            color: Theme.overlay
            font { family: Theme.monoFont; pixelSize: 10 }
        }

        // Expanded inline drawer (full details + single-package actions).
        ColumnLayout {
            visible: root.expanded
            Layout.fillWidth: true
            Layout.leftMargin: 4
            Layout.rightMargin: 2
            Layout.bottomMargin: 4
            spacing: 6

            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }

            Text {
                visible: !!(root.entry.desc && root.entry.desc !== "")
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
                text: root.entry.desc || ""
                color: Theme.subtext
                font { family: Theme.monoFont; pixelSize: 11 }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: [
                        root.entry.reason ? (root.entry.reason === "explicit" ? qsTr("SELECTED") : qsTr("DEP")) : "",
                        root.entry.source ? root.entry.source.toUpperCase() : "",
                        root.entry.repo || "",
                        root.entry.size || "",
                        root.entry.buildDate ? qsTr("built %1").arg(root.entry.buildDate) : ""
                    ].filter(s => s).join(" · ")
                    color: Theme.overlay
                    font { family: Theme.monoFont; pixelSize: 10; letterSpacing: 0.6 }
                }

                ArchiveActionButton {
                    visible: !!(root.entry.homepage && /^https?:\/\//.test(root.entry.homepage))
                    icon: "globe"
                    iconSize: 12
                    implicitWidth: 26
                    implicitHeight: 26
                    Accessible.name: qsTr("Open package homepage")
                    onClicked: Qt.openUrlExternally(root.entry.homepage)
                }

                ArchiveActionButton {
                    text: root.upgrading ? qsTr("Updating…") : qsTr("Upgrade pkg")
                    icon: "package"
                    iconSize: 12
                    checked: true
                    enabled: !root.upgrading
                    implicitHeight: 26
                    horizontalPadding: 10
                    onClicked: root.upgradeRequested(root.entry.source, root.pkgId, root.entry.repo || "")
                }

                ArchiveActionButton {
                    text: qsTr("Ignore")
                    implicitHeight: 26
                    horizontalPadding: 10
                    onClicked: root.ignoreRequested(root.pkgName)
                }
            }
        }
    }

    MouseArea {
        id: rowArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        z: -1
        onClicked: root.toggleExpand()
    }
}
