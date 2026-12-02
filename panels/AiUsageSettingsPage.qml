import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import "../components"
import "../services"

// Dedicated Drowned Archive settings page for the CodexBar AI tracker:
//   1. Providers        toggle built-ins (Claude, Codex, OpenCode, Gemini, ...) & custom items
//   2. Custom Endpoints add/edit/test openai_compat, http_json, command, json_file, status_only
//   3. Display          cost, tokens, limits, pace, sparkline, window, currency, alerts, bar widget
//   4. Pricing          user price overrides for the API-cost estimate
// Expanding a provider row shows its overrides (billing, visibility, name, order).
// Pure QtQuick, zero hardcoded colours, centered icons.
ColumnLayout {
    id: root

    property bool active: false
    property string section: "providers" // providers | endpoints | display | pricing
    property string expandedId: ""

    // Endpoint builder state
    property string editId: ""
    property string providerName: ""
    property string sourceKind: "openai_compat"
    property string endpointUrl: ""
    property string commandStr: ""
    property string filePath: ""
    property string authEnv: ""
    property string usedPath: ""
    property string remainingPath: ""
    property string limitPath: ""
    property string unit: "$"
    property string statusUrl: ""
    property string keyTargetId: ""
    property string keyTargetName: ""
    property string keyDraft: ""

    spacing: 10

    readonly property var prefs: AiUsage.prefs || ({})
    readonly property bool canSaveEndpoint: providerName.trim().length > 0
        && (sourceKind === "status_only"
            || ((sourceKind === "http_json" || sourceKind === "openai_compat") && endpointUrl.trim().length > 0)
            || (sourceKind === "command" && commandStr.trim().length > 0)
            || (sourceKind === "json_file" && filePath.trim().length > 0))

    function resetForm() {
        editId = ""
        providerName = ""
        sourceKind = "openai_compat"
        endpointUrl = ""
        commandStr = ""
        filePath = ""
        authEnv = ""
        usedPath = ""
        remainingPath = ""
        limitPath = ""
        unit = "$"
        statusUrl = ""
        AiUsage.clearTest()
    }

    function loadForEdit(p) {
        const cfg = (p && p.config) || p || {}
        editId = cfg.id || ""
        providerName = cfg.name || ""
        sourceKind = ["openai_compat", "http_json", "command", "json_file", "status_only"].includes(cfg.kind) ? cfg.kind : "http_json"
        endpointUrl = cfg.url || ""
        commandStr = cfg.command || ""
        filePath = cfg.filePath || ""
        authEnv = cfg.authEnv || ""
        usedPath = cfg.usedPath || ""
        remainingPath = cfg.remainingPath || ""
        limitPath = cfg.limitPath || ""
        unit = cfg.unit || "$"
        statusUrl = cfg.statusUrl || ""
        AiUsage.clearTest()
        section = "endpoints"
    }

    function buildSpec() {
        return {
            id: editId,
            name: providerName.trim(),
            kind: sourceKind,
            enabled: true,
            url: endpointUrl.trim(),
            command: commandStr.trim(),
            filePath: filePath.trim(),
            authEnv: authEnv.trim(),
            usedPath: usedPath.trim(),
            remainingPath: remainingPath.trim(),
            limitPath: limitPath.trim(),
            unit: unit.trim() || "%",
            statusUrl: statusUrl.trim(),
            statusLink: statusUrl.trim()
        }
    }

    onActiveChanged: {
        if (active && AiUsage.pendingEdit) {
            loadForEdit(AiUsage.pendingEdit)
            AiUsage.pendingEdit = null
        }
    }
    Component.onCompleted: {
        if (AiUsage.pendingEdit) {
            loadForEdit(AiUsage.pendingEdit)
            AiUsage.pendingEdit = null
        }
    }

    component FieldInput: Rectangle {
        id: fi
        property string placeholder: ""
        property alias text: input.text
        Layout.fillWidth: true
        implicitHeight: 30
        radius: Theme.archiveRadius
        color: Theme.archiveDeep
        border.width: input.activeFocus ? 2 : 1
        border.color: input.activeFocus ? Theme.accent : Theme.hairline

        TextInput {
            id: input
            anchors { fill: parent; leftMargin: 9; rightMargin: 9 }
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.text
            selectionColor: Theme.accentSoft
            selectedTextColor: Theme.text
            font { family: Theme.monoFont; pixelSize: 11 }
            clip: true

            Text {
                visible: input.text === ""
                anchors.verticalCenter: parent.verticalCenter
                text: fi.placeholder
                color: Theme.overlay
                font: input.font
            }
        }
    }

    // ── Header ──────────────────────────────────────────────────────────
    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        ArchiveActionButton {
            objectName: "backToAiUsage"
            icon: "chevron-left"
            iconSize: 14
            implicitWidth: 28
            implicitHeight: 26
            Accessible.name: qsTr("Back to AI usage")
            onClicked: Shell.openPage("usage")
        }

        Item {
            Layout.preferredWidth: 20
            Layout.preferredHeight: 20
            Layout.alignment: Qt.AlignVCenter
            Icon { anchors.centerIn: parent; name: "sliders"; size: 15; color: Theme.accent }
        }

        Text {
            Layout.fillWidth: true
            text: qsTr("AI USAGE SETTINGS")
            color: Theme.text
            font { family: Theme.monoFont; pixelSize: 13; bold: true; letterSpacing: 1.4 }
        }
    }

    Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }

    // ── Section Switcher Tabs ───────────────────────────────────────────
    RowLayout {
        Layout.fillWidth: true
        spacing: 6

        ArchiveActionButton {
            objectName: "settingsTabProviders"
            Layout.fillWidth: true
            text: qsTr("Providers")
            checked: root.section === "providers"
            implicitHeight: 28
            onClicked: root.section = "providers"
        }
        ArchiveActionButton {
            objectName: "settingsTabEndpoints"
            Layout.fillWidth: true
            text: qsTr("Custom")
            checked: root.section === "endpoints"
            implicitHeight: 28
            onClicked: root.section = "endpoints"
        }
        ArchiveActionButton {
            objectName: "settingsTabDisplay"
            Layout.fillWidth: true
            text: qsTr("Display")
            checked: root.section === "display"
            implicitHeight: 28
            onClicked: root.section = "display"
        }
        ArchiveActionButton {
            objectName: "settingsTabPricing"
            Layout.fillWidth: true
            text: qsTr("Pricing")
            checked: root.section === "pricing"
            implicitHeight: 28
            onClicked: root.section = "pricing"
        }
    }

    // ── Tab 1: Providers List ───────────────────────────────────────────
    ArchiveFrame {
        visible: root.section === "providers" && root.keyTargetId !== ""
        Layout.fillWidth: true
        implicitHeight: keyCol.implicitHeight + 18
        cornerLength: 8
        cornerColor: Theme.success

        ColumnLayout {
            id: keyCol
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 9 }
            spacing: 7

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Text {
                    text: qsTr("API KEY · %1 (0600 LOCAL SECRET)").arg(root.keyTargetName.toUpperCase())
                    color: Theme.success
                    font { family: Theme.monoFont; pixelSize: 10; bold: true; letterSpacing: 1.0 }
                }
                Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }
                ArchiveActionButton {
                    icon: "x"; iconSize: 10; implicitWidth: 22; implicitHeight: 22
                    onClicked: { root.keyTargetId = ""; root.keyDraft = "" }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 30
                radius: Theme.archiveRadius
                color: Theme.archiveDeep
                border.width: keyInput.activeFocus ? 2 : 1
                border.color: keyInput.activeFocus ? Theme.success : Theme.hairline

                TextInput {
                    id: keyInput
                    objectName: "apiKeyInput"
                    anchors { fill: parent; leftMargin: 9; rightMargin: 9 }
                    verticalAlignment: TextInput.AlignVCenter
                    echoMode: TextInput.Password
                    text: root.keyDraft
                    onTextChanged: root.keyDraft = text
                    color: Theme.text
                    font { family: Theme.monoFont; pixelSize: 11 }
                    clip: true
                    Text {
                        visible: keyInput.text === ""
                        anchors.verticalCenter: parent.verticalCenter
                        text: qsTr("Paste API key (saved to ~/.config/abyssal/secrets/%1.key)").arg(root.keyTargetId)
                        color: Theme.overlay
                        font: keyInput.font
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                ArchiveActionButton {
                    text: qsTr("Clear key")
                    implicitHeight: 26
                    horizontalPadding: 9
                    onClicked: {
                        AiUsage.saveApiKey(root.keyTargetId, "")
                        root.keyTargetId = ""
                        root.keyDraft = ""
                    }
                }
                Item { Layout.fillWidth: true }
                ArchiveActionButton {
                    objectName: "saveApiKeyBtn"
                    text: qsTr("Save key")
                    highlighted: true
                    enabled: root.keyDraft.trim().length > 0
                    implicitHeight: 26
                    horizontalPadding: 11
                    onClicked: {
                        AiUsage.saveApiKey(root.keyTargetId, root.keyDraft.trim())
                        root.keyTargetId = ""
                        root.keyDraft = ""
                    }
                }
            }
        }
    }

    Flickable {
        visible: root.section === "providers"
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(460, Math.max(220, providersCol.implicitHeight))
        contentHeight: providersCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Controls.ScrollBar.vertical: Controls.ScrollBar { policy: Controls.ScrollBar.AsNeeded }

        ColumnLayout {
            id: providersCol
            width: parent.width
            spacing: 6

            Repeater {
                model: AiUsage.catalog
                delegate: Rectangle {
                    id: prow
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: prowLayout.implicitHeight + 14
                    radius: Theme.archiveRadius
                    color: Theme.archiveDeep
                    border.width: 1
                    border.color: modelData.enabled ? Theme.archiveGlowEdge : Theme.hairline

                    Rectangle {
                        visible: !!prow.modelData.enabled
                        anchors { left: parent.left; top: parent.top; bottom: parent.bottom; topMargin: 5; bottomMargin: 5 }
                        width: 2; radius: 1
                        color: Theme.accent
                    }

                    readonly property bool expanded: root.expandedId === modelData.id

                    ColumnLayout {
                        id: prowLayout
                        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 10; rightMargin: 10 }
                        spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 9

                        Rectangle {
                            Layout.preferredWidth: 26
                            Layout.preferredHeight: 26
                            Layout.alignment: Qt.AlignVCenter
                            radius: Theme.archiveRadius - 1
                            color: prow.modelData.enabled ? Theme.alpha(Theme.accent, 0.14) : Theme.alpha(Theme.text, 0.04)
                            border.width: 1
                            border.color: prow.modelData.enabled ? Theme.alpha(Theme.accent, 0.32) : Theme.hairline
                            Icon {
                                anchors.centerIn: parent
                                name: prow.modelData.icon || "gauge"
                                size: 16
                                color: prow.modelData.enabled ? Theme.accent : Theme.overlay
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            RowLayout {
                                spacing: 6
                                Text {
                                    text: prow.modelData.name
                                    color: Theme.text
                                    font { family: Theme.monoFont; pixelSize: 12; bold: true }
                                }
                                Text {
                                    visible: !!prow.modelData.derived
                                    text: qsTr("VIA OPENCODE")
                                    color: Theme.overlay
                                    font { family: Theme.monoFont; pixelSize: 9; bold: true }
                                }
                                Rectangle {
                                    visible: !prow.modelData.builtin
                                    implicitWidth: customTag.implicitWidth + 8
                                    implicitHeight: 15
                                    radius: 3
                                    color: Theme.alpha(Theme.cyan, 0.14)
                                    border.width: 1
                                    border.color: Theme.alpha(Theme.cyan, 0.34)
                                    Text {
                                        id: customTag
                                        anchors.centerIn: parent
                                        text: qsTr("CUSTOM")
                                        color: Theme.cyan
                                        font { family: Theme.monoFont; pixelSize: 9; bold: true }
                                    }
                                }
                            }
                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: prow.modelData.hint || prow.modelData.kind
                                color: Theme.overlay
                                font { family: Theme.monoFont; pixelSize: 10 }
                            }
                        }

                        ArchiveActionButton {
                            visible: ["deepseek", "openrouter"].includes(prow.modelData.id) || !prow.modelData.builtin
                            objectName: "apiKeyBtn-" + prow.modelData.id
                            text: prow.modelData.hasKey ? qsTr("Key ✓") : qsTr("API key")
                            checked: !!prow.modelData.hasKey
                            edgeColor: prow.modelData.hasKey ? Theme.success : "transparent"
                            implicitHeight: 24
                            horizontalPadding: 8
                            onClicked: {
                                root.keyTargetId = prow.modelData.id
                                root.keyTargetName = prow.modelData.name
                                root.keyDraft = ""
                            }
                        }

                        ArchiveActionButton {
                            visible: !prow.modelData.builtin
                            icon: "pencil"
                            iconSize: 11
                            implicitWidth: 24; implicitHeight: 24
                            Accessible.name: qsTr("Edit custom endpoint")
                            onClicked: root.loadForEdit(prow.modelData)
                        }

                        ArchiveActionButton {
                            visible: !prow.modelData.builtin
                            icon: "trash"
                            iconSize: 11
                            implicitWidth: 24; implicitHeight: 24
                            Accessible.name: qsTr("Delete custom endpoint")
                            onClicked: AiUsage.deleteProvider(prow.modelData.id)
                        }

                        ArchiveActionButton {
                            // OpenCode is a source split into upstream cards, so it has no card of its own.
                            visible: prow.modelData.id !== "opencode" && !!prow.modelData.enabled
                            objectName: "expandProvider-" + prow.modelData.id
                            icon: prow.expanded ? "chevron-down" : "chevron-right"
                            iconSize: 11
                            checked: prow.expanded || Object.keys(prow.modelData.override || {}).length > 0
                            implicitWidth: 24; implicitHeight: 24
                            Accessible.name: qsTr("Provider options")
                            onClicked: root.expandedId = prow.expanded ? "" : prow.modelData.id
                        }

                        Switch {
                            objectName: "providerSwitch-" + prow.modelData.id
                            checked: !!prow.modelData.enabled
                            onToggled: AiUsage.toggleProvider(prow.modelData.id, !prow.modelData.enabled)
                        }
                    }

                    Loader {
                        active: prow.expanded && !!prow.modelData.enabled
                        visible: active
                        Layout.fillWidth: true
                        Layout.leftMargin: 35
                        sourceComponent: AiProviderOverrides { entry: prow.modelData }
                    }
                    }
                }
            }
        }
    }

    // ── Tab 2: Custom Endpoints Builder ─────────────────────────────────
    ArchiveFrame {
        visible: root.section === "endpoints"
        Layout.fillWidth: true
        implicitHeight: endpointCol.implicitHeight + 22
        cornerLength: 10
        cornerColor: Theme.cyan

        ColumnLayout {
            id: endpointCol
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 11 }
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Text {
                    text: root.editId ? qsTr("EDIT CUSTOM ENDPOINT") : qsTr("ADD CUSTOM ENDPOINT")
                    color: Theme.cyan
                    font { family: Theme.monoFont; pixelSize: 10; bold: true; letterSpacing: 1.2 }
                }
                Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }
                ArchiveActionButton {
                    visible: root.editId !== ""
                    text: qsTr("New")
                    implicitHeight: 22
                    horizontalPadding: 8
                    onClicked: root.resetForm()
                }
            }

            FieldInput {
                objectName: "endpointName"
                placeholder: qsTr("Display name (e.g. LiteLLM Proxy, vLLM Home, Z.ai…)")
                text: root.providerName
                onTextChanged: root.providerName = text
            }

            Flow {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: [
                        { id: "openai_compat", label: "OpenAI API" },
                        { id: "http_json", label: "HTTP JSON" },
                        { id: "command", label: "Command" },
                        { id: "json_file", label: "JSON file" },
                        { id: "status_only", label: "Status only" }
                    ]
                    delegate: ArchiveActionButton {
                        required property var modelData
                        objectName: "endpointKind-" + modelData.id
                        text: modelData.label
                        checked: root.sourceKind === modelData.id
                        edgeColor: root.sourceKind === modelData.id ? Theme.cyan : "transparent"
                        implicitHeight: 25
                        horizontalPadding: 9
                        onClicked: root.sourceKind = modelData.id
                    }
                }
            }

            FieldInput {
                visible: root.sourceKind === "openai_compat" || root.sourceKind === "http_json"
                objectName: "endpointUrl"
                placeholder: root.sourceKind === "openai_compat"
                    ? qsTr("Base URL (e.g. http://127.0.0.1:4000/v1 or https://api.groq.com/openai/v1)")
                    : qsTr("Usage/balance JSON URL (https://api.example.com/v1/usage)")
                text: root.endpointUrl
                onTextChanged: root.endpointUrl = text
            }

            FieldInput {
                visible: root.sourceKind === "command"
                objectName: "endpointCommand"
                placeholder: qsTr("Command returning JSON ({windows, credits, tokens, estCostUsd})")
                text: root.commandStr
                onTextChanged: root.commandStr = text
            }

            FieldInput {
                visible: root.sourceKind === "json_file"
                objectName: "endpointFile"
                placeholder: qsTr("Local JSON/JSONL file path (~/.local/state/my-ai.json)")
                text: root.filePath
                onTextChanged: root.filePath = text
            }

            RowLayout {
                visible: root.sourceKind === "openai_compat" || root.sourceKind === "http_json"
                Layout.fillWidth: true
                spacing: 6
                FieldInput {
                    placeholder: qsTr("Auth env var name (optional, e.g. GROQ_API_KEY)")
                    text: root.authEnv
                    onTextChanged: root.authEnv = text
                }
                FieldInput {
                    visible: root.sourceKind === "http_json"
                    Layout.preferredWidth: 74
                    Layout.fillWidth: false
                    placeholder: qsTr("Unit")
                    text: root.unit
                    onTextChanged: root.unit = text
                }
            }

            RowLayout {
                visible: root.sourceKind === "http_json" || root.sourceKind === "json_file"
                Layout.fillWidth: true
                spacing: 6
                FieldInput {
                    placeholder: qsTr("Used path (e.g. info.spend)")
                    text: root.usedPath
                    onTextChanged: root.usedPath = text
                }
                FieldInput {
                    placeholder: qsTr("Remaining path")
                    text: root.remainingPath
                    onTextChanged: root.remainingPath = text
                }
                FieldInput {
                    placeholder: qsTr("Limit path")
                    text: root.limitPath
                    onTextChanged: root.limitPath = text
                }
            }

            FieldInput {
                placeholder: qsTr("Statuspage JSON URL (optional)")
                text: root.statusUrl
                onTextChanged: root.statusUrl = text
            }

            Text {
                visible: AiUsage.testError !== "" || AiUsage.error !== ""
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: AiUsage.testError !== "" ? AiUsage.testError : AiUsage.error
                color: Theme.danger
                font { family: Theme.monoFont; pixelSize: 10 }
            }

            Rectangle {
                visible: AiUsage.testResult !== null
                Layout.fillWidth: true
                implicitHeight: probeSummary.implicitHeight + 10
                radius: Theme.archiveRadius
                color: Theme.alpha(AiUsage.testResult && AiUsage.testResult.available ? Theme.success : Theme.warn, 0.1)
                border.width: 1
                border.color: Theme.alpha(AiUsage.testResult && AiUsage.testResult.available ? Theme.success : Theme.warn, 0.34)
                Text {
                    id: probeSummary
                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 8 }
                    wrapMode: Text.WordWrap
                    text: {
                        const r = AiUsage.testResult
                        if (!r) return ""
                        if (r.error) return qsTr("Probe failed: %1").arg(r.error)
                        const parts = [r.name]
                        if (r.model) parts.push(r.model)
                        if (r.primaryUsed !== null && r.primaryUsed !== undefined) parts.push(Math.round(r.primaryUsed) + "%")
                        if (r.detail) parts.push(r.detail)
                        return qsTr("Probe OK: %1").arg(parts.join(" · "))
                    }
                    color: AiUsage.testResult && AiUsage.testResult.available ? Theme.success : Theme.warn
                    font { family: Theme.monoFont; pixelSize: 10 }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                ArchiveActionButton {
                    text: AiUsage.testing ? qsTr("Probing…") : qsTr("Test endpoint")
                    enabled: root.canSaveEndpoint && !AiUsage.testing
                    implicitHeight: 28
                    horizontalPadding: 10
                    onClicked: AiUsage.testProvider(root.buildSpec())
                }
                Item { Layout.fillWidth: true }
                ArchiveActionButton {
                    objectName: "saveEndpointBtn"
                    text: AiUsage.saving ? qsTr("Saving…") : qsTr("Save endpoint")
                    highlighted: true
                    enabled: root.canSaveEndpoint && !AiUsage.saving
                    implicitHeight: 28
                    horizontalPadding: 12
                    onClicked: {
                        AiUsage.saveProvider(root.buildSpec())
                        root.resetForm()
                        root.section = "providers"
                    }
                }
            }
        }
    }

    // ── Tab 3: Display & Metrics Preferences ────────────────────────────
    Flickable {
        id: displayFlick
        objectName: "displayFlick"
        visible: root.section === "display"
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(460, displayFrame.implicitHeight)
        contentHeight: displayFrame.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Controls.ScrollBar.vertical: Controls.ScrollBar { policy: Controls.ScrollBar.AsNeeded }

    ArchiveFrame {
        id: displayFrame
        width: displayFlick.width
        implicitHeight: displayCol.implicitHeight + 22
        cornerLength: 10

        ColumnLayout {
            id: displayCol
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Text {
                    text: qsTr("TELEMETRY & VISUALS")
                    color: Theme.accent
                    font { family: Theme.monoFont; pixelSize: 10; bold: true; letterSpacing: 1.2 }
                }
                Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }
            }

            component ToggleRow: RowLayout {
                property string label: ""
                property string hint: ""
                property bool value: true
                signal toggled()
                Layout.fillWidth: true
                spacing: 8
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text { text: label; color: Theme.text; font { family: Theme.monoFont; pixelSize: 11; bold: true } }
                    Text { visible: hint !== ""; text: hint; color: Theme.overlay; font { family: Theme.monoFont; pixelSize: 10 } }
                }
                Switch { checked: value; onToggled: parent.toggled() }
            }

            ToggleRow {
                objectName: "toggleShowCost"
                label: qsTr("Estimated API price")
                hint: qsTr("Show equivalent API spend from local token logs & OpenCode DB")
                value: root.prefs.showCost !== false
                onToggled: AiUsage.savePrefs({ showCost: !(root.prefs.showCost !== false) })
            }
            ToggleRow {
                objectName: "toggleShowTokens"
                label: qsTr("Token counters")
                hint: qsTr("Display total tokens with input / output / cache breakdown")
                value: root.prefs.showTokens !== false
                onToggled: AiUsage.savePrefs({ showTokens: !(root.prefs.showTokens !== false) })
            }
            ToggleRow {
                objectName: "toggleShowLimits"
                label: qsTr("5-hour & weekly limits")
                hint: qsTr("Visual progress bars and reset countdowns")
                value: root.prefs.showLimits !== false
                onToggled: AiUsage.savePrefs({ showLimits: !(root.prefs.showLimits !== false) })
            }
            ToggleRow {
                label: qsTr("Pace marker tick")
                hint: qsTr("Show expected elapsed-time tick along each quota bar")
                value: root.prefs.showPace !== false
                onToggled: AiUsage.savePrefs({ showPace: !(root.prefs.showPace !== false) })
            }
            ToggleRow {
                objectName: "toggleHideUnavailable"
                label: qsTr("Hide providers with no data")
                hint: qsTr("Enabled tools that are not installed stay out of the panel and bar")
                value: root.prefs.hideUnavailable !== false
                onToggled: AiUsage.savePrefs({ hideUnavailable: !(root.prefs.hideUnavailable !== false) })
            }
            ToggleRow {
                label: qsTr("7-day activity sparkline")
                hint: qsTr("Compact daily burn bars inside each provider card")
                value: root.prefs.showSparkline !== false
                onToggled: AiUsage.savePrefs({ showSparkline: !(root.prefs.showSparkline !== false) })
            }

            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }

            RowLayout {
                Layout.fillWidth: true
                Text { Layout.fillWidth: true; text: qsTr("Cost & token window"); color: Theme.text; font { family: Theme.monoFont; pixelSize: 11; bold: true } }
                Repeater {
                    model: [{ id: "today", label: "24h" }, { id: "7d", label: "7 days" }, { id: "30d", label: "30 days" }]
                    delegate: ArchiveActionButton {
                        required property var modelData
                        text: modelData.label
                        checked: (root.prefs.costWindow || "7d") === modelData.id
                        implicitHeight: 25
                        horizontalPadding: 9
                        onClicked: AiUsage.savePrefs({ costWindow: modelData.id })
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Text { Layout.fillWidth: true; text: qsTr("Currency symbol"); color: Theme.text; font { family: Theme.monoFont; pixelSize: 11; bold: true } }
                Repeater {
                    model: ["$", "€", "£"]
                    delegate: ArchiveActionButton {
                        required property string modelData
                        text: modelData
                        checked: (root.prefs.currency || "$") === modelData
                        implicitWidth: 32; implicitHeight: 25
                        onClicked: AiUsage.savePrefs({ currency: modelData })
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Text { Layout.fillWidth: true; text: qsTr("Auto-refresh"); color: Theme.text; font { family: Theme.monoFont; pixelSize: 11; bold: true } }
                Repeater {
                    model: [1, 2, 5, 15]
                    delegate: ArchiveActionButton {
                        required property int modelData
                        text: modelData + "m"
                        checked: Number(root.prefs.refreshMinutes || 2) === modelData
                        implicitWidth: 38; implicitHeight: 25
                        onClicked: AiUsage.savePrefs({ refreshMinutes: modelData })
                    }
                }
            }

            component Heading: RowLayout {
                property string title: ""
                Layout.fillWidth: true
                Layout.topMargin: 6
                spacing: 8
                Text { text: parent.title; color: Theme.accent; font { family: Theme.monoFont; pixelSize: 10; bold: true; letterSpacing: 1.2 } }
                Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }
            }

            component Stepper: RowLayout {
                property string label: ""
                property string key: ""
                property int step: 5
                readonly property int value: Number(root.prefs[key] || 0)
                Layout.fillWidth: true
                spacing: 4
                Text { Layout.fillWidth: true; text: parent.label; color: Theme.text; font { family: Theme.monoFont; pixelSize: 11; bold: true } }
                ArchiveActionButton {
                    icon: "minus"; iconSize: 11; implicitWidth: 26; implicitHeight: 24
                    onClicked: AiUsage.savePrefs({ [parent.key]: Math.max(5, parent.value - parent.step) })
                }
                Text {
                    Layout.preferredWidth: 40
                    horizontalAlignment: Text.AlignHCenter
                    text: parent.value + "%"
                    color: Theme.text
                    font { family: Theme.monoFont; pixelSize: 12; bold: true }
                }
                ArchiveActionButton {
                    icon: "plus"; iconSize: 11; implicitWidth: 26; implicitHeight: 24
                    onClicked: AiUsage.savePrefs({ [parent.key]: Math.min(100, parent.value + parent.step) })
                }
            }

            Heading { title: qsTr("LIMIT ALERTS") }
            Stepper { objectName: "warnAt"; label: qsTr("Warning at"); key: "warnAt" }
            Stepper { objectName: "critAt"; label: qsTr("Critical at"); key: "critAt" }
            ToggleRow {
                objectName: "toggleNotify"
                label: qsTr("Notify when crossed")
                hint: qsTr("One notification per 5h or weekly window and level")
                value: root.prefs.notify === true
                onToggled: AiUsage.savePrefs({ notify: root.prefs.notify !== true })
            }

            Heading { title: qsTr("BAR WIDGET") }
            RowLayout {
                Layout.fillWidth: true
                spacing: 4
                Text { Layout.fillWidth: true; text: qsTr("Style"); color: Theme.text; font { family: Theme.monoFont; pixelSize: 11; bold: true } }
                Repeater {
                    model: [{ id: "individual", label: qsTr("Meters") }, { id: "merged", label: qsTr("Gauge") }, { id: "percent", label: qsTr("Percent") }]
                    delegate: ArchiveActionButton {
                        required property var modelData
                        objectName: "widgetStyle-" + modelData.id
                        text: modelData.label
                        checked: (root.prefs.widgetStyle || "individual") === modelData.id
                        implicitHeight: 25
                        horizontalPadding: 9
                        onClicked: AiUsage.savePrefs({ widgetStyle: modelData.id })
                    }
                }
            }
            Flow {
                Layout.fillWidth: true
                spacing: 4
                Text {
                    width: 70
                    height: 25
                    verticalAlignment: Text.AlignVCenter
                    text: qsTr("Shows")
                    color: Theme.text
                    font { family: Theme.monoFont; pixelSize: 11; bold: true }
                }
                Repeater {
                    model: [{ id: "auto", name: qsTr("With limits") }, { id: "all", name: qsTr("All") }]
                        .concat(AiUsage.shown.map(p => ({ id: p.id, name: p.name })))
                    delegate: ArchiveActionButton {
                        required property var modelData
                        objectName: "widgetSource-" + modelData.id
                        text: modelData.name
                        checked: (root.prefs.widgetSource || "auto") === modelData.id
                        implicitHeight: 25
                        horizontalPadding: 9
                        onClicked: AiUsage.savePrefs({ widgetSource: modelData.id })
                    }
                }
            }

        }
    }

    }

    // ── Tab 4: Pricing ──────────────────────────────────────────────────
    ArchiveFrame {
        visible: root.section === "pricing"
        Layout.fillWidth: true
        implicitHeight: pricing.implicitHeight + 24
        cornerLength: 10

        AiPricingEditor {
            id: pricing
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
        }
    }
}
