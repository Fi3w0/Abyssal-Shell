import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: root
    property string selectedRole: "accent"
    property color seedColor: Theme.accent
    property string harmony: "analogous"   // analogous | complementary | split | triadic | mono
    property string depthMode: "abyssal"   // abyssal | slate | highcontrast | light

    function focusSetting() { if (Navigation.target.startsWith("theme.colors.")) { selectedRole = Navigation.target.slice(13); Qt.callLater(() => Navigation.reveal(editor)); } }
    Component.onCompleted: {
        seedColor = Theme.accent;
        Qt.callLater(focusSetting);
    }
    Connections { target: Navigation; function onTargetChanged() { Qt.callLater(root.focusSetting); } }
    readonly property bool selectedModified: { Theme.revision; return Store.settingModified("theme.colors." + selectedRole); }
    readonly property bool wide: width >= 760
    readonly property var roles: [
        {key:"crust",hint:"deepest · bars, edges",group:"SURFACES"}, {key:"base",hint:"window background",group:""},
        {key:"surface0",hint:"cards, popups",group:""}, {key:"surface1",hint:"hover, inputs",group:""}, {key:"overlay",hint:"muted icons",group:""},
        {key:"text",hint:"main text",group:"TEXT"}, {key:"subtext",hint:"hints, labels",group:""},
        {key:"accent",hint:"buttons, focus & glow",group:"ACCENTS"}, {key:"cyan",hint:"information",group:""}, {key:"rose",hint:"highlights",group:""},
        {key:"warn",hint:"warnings, caution",group:"STATES"}, {key:"danger",hint:"errors, delete",group:""}, {key:"success",hint:"saved, connected",group:""}]

    function roleColor(key) { return Theme.colors[key] || Theme[key] || Theme.text; }
    function luminance(color) {
        const c = Qt.color(color);
        function linear(v) { return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4); }
        return 0.2126 * linear(c.r) + 0.7152 * linear(c.g) + 0.0722 * linear(c.b);
    }
    function contrast(a, b) { const x = luminance(a), y = luminance(b); return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05); }
    function toHex(c) {
        const ch = v => Math.max(0, Math.min(255, Math.round(v * 255))).toString(16).padStart(2, "0");
        return "#" + ch(c.r) + ch(c.g) + ch(c.b);
    }
    function wrapHue(h) { return ((h % 1) + 1) % 1; }
    function hsl(h, s, l) { return Qt.hsla(wrapHue(h), Math.max(0, Math.min(1, s)), Math.max(0, Math.min(1, l)), 1); }

    readonly property var generatedPalette: {
        const c = Qt.color(seedColor);
        const h = c.hslHue >= 0 ? c.hslHue : 0.68;
        const sat = Math.max(0.35, Math.min(0.92, c.hslSaturation));
        const offsets = {
            analogous: [0.08, -0.09],
            complementary: [0.5, 0.08],
            split: [0.42, 0.58],
            triadic: [0.33, 0.67],
            mono: [0.02, -0.02]
        }[harmony] || [0.08, -0.09];
        const isLight = depthMode === "light";
        const isHC = depthMode === "highcontrast";
        const surfSat = depthMode === "slate" ? 0.14 : isHC ? 0.18 : 0.34;
        const accL = isLight ? 0.42 : isHC ? 0.72 : 0.68;
        return {
            crust:    toHex(hsl(h, surfSat, isLight ? 0.90 : isHC ? 0.03 : 0.05)),
            base:     toHex(hsl(h, surfSat, isLight ? 0.95 : isHC ? 0.06 : 0.09)),
            surface0: toHex(hsl(h, surfSat * 0.95, isLight ? 0.98 : isHC ? 0.11 : 0.14)),
            surface1: toHex(hsl(h, surfSat * 0.9, isLight ? 0.87 : isHC ? 0.17 : 0.20)),
            overlay:  toHex(hsl(h, surfSat * 0.6, isLight ? 0.48 : 0.46)),
            text:     toHex(hsl(h, 0.24, isLight ? 0.11 : isHC ? 0.97 : 0.91)),
            subtext:  toHex(hsl(h, 0.22, isLight ? 0.32 : isHC ? 0.76 : 0.68)),
            accent:   toHex(hsl(h, sat, accL)),
            cyan:     toHex(hsl(h + offsets[0], Math.max(0.45, sat * 0.92), isLight ? 0.38 : 0.68)),
            rose:     toHex(hsl(h + offsets[1], Math.max(0.45, sat * 0.9), isLight ? 0.44 : 0.70)),
            warn:     toHex(hsl(0.10, 0.80, isLight ? 0.40 : 0.70)),
            danger:   toHex(hsl(0.97, 0.84, isLight ? 0.44 : 0.68)),
            success:  toHex(hsl(0.41, 0.62, isLight ? 0.34 : 0.66))
        };
    }

    function applyGeneratedPalette() {
        const pal = generatedPalette;
        Store.beginEdit("Generate palette");
        for (const key in pal) Store.setThemeColor(key, pal[key]);
        Store.endEdit();
    }

    readonly property var contrastPairs: [
        {label:"Text on background", key:"text", fg:Theme.text, bg:Theme.base},
        {label:"Hints on background", key:"subtext", fg:Theme.subtext, bg:Theme.base},
        {label:"Text on accent buttons", key:"accent", fg:Theme.crust, bg:Theme.accent},
        {label:"Focus on cards", key:"accent", fg:Theme.accent, bg:Theme.surface0}
    ]
    readonly property bool hasLowContrast: contrastPairs.some(p => contrast(p.fg, p.bg) < 4.5)

    function fixLowContrast() {
        const baseLum = luminance(Theme.base);
        const darkBg = baseLum < 0.5;
        function nudge(fgColor, bgColor, targetRatio) {
            let c = Qt.color(fgColor);
            let h = c.hslHue >= 0 ? c.hslHue : 0.65;
            let s = c.hslSaturation;
            let l = c.hslLightness;
            const bgLight = luminance(bgColor) > 0.5;
            for (let step = 0; step < 30 && contrast(c, bgColor) < targetRatio; step++) {
                l = bgLight ? Math.max(0.05, l - 0.03) : Math.min(0.96, l + 0.03);
                c = hsl(h, s, l);
            }
            return toHex(c);
        }
        Store.beginEdit("Fix low contrast");
        if (contrast(Theme.text, Theme.base) < 7.0)
            Store.setThemeColor("text", nudge(Theme.text, Theme.base, 7.0));
        if (contrast(Theme.subtext, Theme.base) < 4.5)
            Store.setThemeColor("subtext", nudge(Theme.subtext, Theme.base, 4.8));
        if (contrast(Theme.accent, Theme.surface0) < 4.5 || contrast(Theme.crust, Theme.accent) < 4.5) {
            let acc = Qt.color(Theme.accent);
            let h = acc.hslHue >= 0 ? acc.hslHue : 0.65;
            let s = Math.max(0.45, acc.hslSaturation);
            let l = darkBg ? 0.72 : 0.38;
            Store.setThemeColor("accent", toHex(hsl(h, s, l)));
        }
        Store.endEdit();
    }

    spacing: 14
    Label { text: "Choose a theme or make it yours. Changes preview here before you save."; color: Theme.subtext; font.pixelSize: Theme.captionSize; wrapMode: Text.WordWrap; Layout.fillWidth: true }
    Flow {
        id: cards
        Layout.fillWidth: true
        spacing: 8
        Repeater {
            model: Store.themes
            ArchiveButton {
                id: themeCard
                required property var modelData
                objectName: "themeCard-" + modelData.id
                width: root.wide ? (cards.width-24)/4 : (cards.width-8)/2
                height: 65
                Accessible.name: "Load theme " + modelData.name
                checked: Theme.themeId === modelData.id
                onClicked: { Store.setValue("appearance", "theme", modelData.id); Store.setValue("appearance", "fromWallpaper", false); }
                contentItem: ColumnLayout {
                    spacing: 6
                    RowLayout {
                        Layout.fillWidth: true; spacing: 0
                        Repeater { model: ["crust","base","surface0","surface1","accent","cyan","rose"]; Rectangle { required property string modelData; Layout.fillWidth: true; height: 21; color: themeCard.modelData.colors[modelData] || Theme[modelData] } }
                    }
                    Label { text: (Theme.themeId === modelData.id ? "• " : "") + modelData.name; color: Theme.themeId === modelData.id ? Theme.glow : Theme.text; font.pixelSize: Theme.captionSize; Layout.fillWidth: true; elide: Text.ElideRight }
                }
            }
        }
    }
    PresetActions { kind: "theme"; Layout.fillWidth: true }

    GridLayout {
        Layout.fillWidth: true
        columns: root.wide ? 2 : 1
        columnSpacing: 14; rowSpacing: 14
        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            spacing: 14

            SettingGroup {
                title: "Generate palette"
                headerAccessory: Component {
                    ArchiveButton {
                        objectName: "applyGeneratedPalette"
                        text: "Apply palette"
                        onClicked: root.applyGeneratedPalette()
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 4
                    spacing: 8
                    Label { text: "Seed colour"; color: Theme.text; font.pixelSize: Theme.bodySize; font.weight: Font.Medium; Layout.fillWidth: true }
                    Rectangle { width: 24; height: 24; radius: 5; color: root.seedColor; border.color: Theme.edge }
                    ArchiveTextField {
                        objectName: "seedHex"
                        Layout.preferredWidth: 88
                        text: root.toHex(root.seedColor)
                        maximumLength: 7
                        validator: RegularExpressionValidator { regularExpression: /#[0-9a-fA-F]{6}/ }
                        onEditingFinished: { if (acceptableInput) root.seedColor = Qt.color(text); }
                    }
                    ArchiveButton {
                        objectName: "randomSeed"
                        text: "Random"
                        onClicked: root.seedColor = root.hsl(Math.random(), 0.65 + Math.random() * 0.25, 0.62)
                    }
                }
                Field {
                    title: "Harmony"
                    kind: "choice"
                    value: root.harmony
                    choices: [
                        {value:"analogous", label:"Analogous"},
                        {value:"complementary", label:"Complementary"},
                        {value:"split", label:"Split complementary"},
                        {value:"triadic", label:"Triadic"},
                        {value:"mono", label:"Monochrome"}
                    ]
                    onEdited: next => root.harmony = next
                }
                Field {
                    title: "Surface depth"
                    kind: "choice"
                    value: root.depthMode
                    choices: [
                        {value:"abyssal", label:"Abyssal dark"},
                        {value:"slate", label:"Slate dark"},
                        {value:"highcontrast", label:"High contrast"},
                        {value:"light", label:"Daylight"}
                    ]
                    onEdited: next => root.depthMode = next
                }
                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 8
                    spacing: 3
                    Repeater {
                        model: ["crust","base","surface0","surface1","overlay","text","subtext","accent","cyan","rose","warn","danger","success"]
                        Rectangle {
                            required property string modelData
                            Layout.fillWidth: true
                            height: 22
                            radius: 4
                            color: root.generatedPalette[modelData]
                            border.color: Theme.edge
                            ToolTip.visible: swHover.hovered
                            ToolTip.text: modelData + " · " + root.generatedPalette[modelData]
                            HoverHandler { id: swHover }
                        }
                    }
                }
                Label { text: "Applies all 13 tokens as one undoable step. Fine-tune individual tokens below."; color: Theme.subtext; font.pixelSize: Theme.captionSize; wrapMode: Text.WordWrap; Layout.fillWidth: true; Layout.topMargin: 6 }
            }

            SettingGroup {
                title: "Colour editor"
                ArchiveComboBox {
                    objectName: "colourRole"
                    Layout.fillWidth: true
                    model: root.roles
                    textRole: "key"; valueRole: "key"
                    currentIndex: model.findIndex(r => r.key === root.selectedRole)
                    Accessible.name: "Palette colour to edit"
                    onActivated: root.selectedRole = currentValue
                }
                Label { text: (root.roles.find(r => r.key === root.selectedRole) || {}).hint || ""; color: Theme.subtext; font.pixelSize: Theme.captionSize; Layout.topMargin: 5; Layout.bottomMargin: 8 }
                ArchiveButton { visible: root.selectedModified; text: "Revert this colour"; onClicked: Store.revertSetting("theme.colors." + root.selectedRole) }
                ColourEditor { id: editor; Layout.fillWidth: true; valueColor: root.roleColor(root.selectedRole); onEdited: next => Store.setThemeColor(root.selectedRole, next.toString()) }
                Label { text: "Editing a shipped or wallpaper theme creates your own copy."; color: Theme.subtext; font.pixelSize: Theme.captionSize; wrapMode: Text.WordWrap; Layout.fillWidth: true; Layout.topMargin: 8 }
            }

            SettingGroup {
                title: "Palette"
                Label { text: Theme.theme.name || Theme.themeId; color: Theme.subtext; font.pixelSize: Theme.captionSize; Layout.fillWidth: true; elide: Text.ElideRight }
                Repeater {
                    model: ["SURFACES", "TEXT", "ACCENTS", "STATES"]
                    ColumnLayout {
                        required property string modelData
                        Layout.fillWidth: true
                        Layout.topMargin: 9
                        spacing: 5
                        Label { text: modelData; color: Theme.subtext; font.pixelSize: 9 * Theme.textScale; font.letterSpacing: 1 }
                        GridLayout {
                            Layout.fillWidth: true
                            columns: 2; columnSpacing: 5; rowSpacing: 4
                            Repeater {
                                model: { let group=""; return root.roles.filter(r => { if (r.group) group=r.group; return group===modelData; }); }
                                ArchiveButton {
                                    required property var modelData
                                    objectName: "colourToken-" + modelData.key
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 1
                                    implicitHeight: 43
                                    padding: 5
                                    checked: root.selectedRole === modelData.key
                                    Accessible.name: "Edit " + modelData.key + " colour"
                                    onClicked: root.selectedRole = modelData.key
                                    contentItem: RowLayout {
                                        spacing: 7
                                        Rectangle { width: 21; height: 27; radius: 4; color: root.roleColor(modelData.key); border.color: Theme.edge }
                                        ColumnLayout {
                                            Layout.fillWidth: true; spacing: 2
                                            Label { text: modelData.key; color: Theme.text; font.pixelSize: Theme.captionSize }
                                            Label { text: root.roleColor(modelData.key).toString(); color: Theme.subtext; font.pixelSize: 9 * Theme.textScale }
                                        }
                                    }
                                    ToolTip.visible: hovered
                                    ToolTip.text: modelData.hint
                                }
                            }
                        }
                    }
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            spacing: 14
            ThemePreview { Layout.fillWidth: true }
            SettingGroup {
                title: "Contrast"
                headerAccessory: Component {
                    ArchiveButton {
                        objectName: "fixLowContrast"
                        text: "Fix low contrast"
                        enabled: root.hasLowContrast
                        onClicked: root.fixLowContrast()
                    }
                }
                Repeater {
                    model: root.contrastPairs
                    RowLayout {
                        required property var modelData
                        readonly property real ratio: root.contrast(modelData.fg, modelData.bg)
                        Layout.fillWidth: true
                        Layout.topMargin: 6
                        Rectangle { width: 26; height: 19; radius: 3; color: modelData.bg; Label { anchors.centerIn: parent; text: "Aa"; color: modelData.fg; font.pixelSize: Theme.captionSize } }
                        Label { text: modelData.label; color: Theme.subtext; font.pixelSize: Theme.captionSize; Layout.fillWidth: true; wrapMode: Text.WordWrap }
                        Label { text: ratio.toFixed(1) + ":1"; color: Theme.text; font.pixelSize: Theme.captionSize }
                        Label { text: ratio >= 7 ? "AAA" : ratio >= 4.5 ? "AA" : "Low"; color: ratio >= 4.5 ? Theme.success : Theme.warn; font.pixelSize: Theme.captionSize }
                    }
                }
                Label { text: "AA ≥ 4.5:1 · AAA ≥ 7:1 for normal text"; color: Theme.subtext; font.pixelSize: 9 * Theme.textScale; wrapMode: Text.WordWrap; Layout.fillWidth: true; Layout.topMargin: 10 }
            }
            SettingGroup {
                title: "Shape & surfaces"
                Field { settingId: "theme.shape"; title: "Shape"; kind: "choice"; value: { Theme.revision; return Store.value("theme:"+Theme.themeId,"shape","pill"); } choices: [{value:"pill",label:"Rounded"},{value:"square",label:"Square"}]; onEdited: next => Store.setThemeOption("shape",next) }
                Field { settingId: "theme.glass"; title: "Panel opacity"; kind: "slider"; minimum: 10; maximum: 100; unit: "%"; value: { Theme.revision; return Store.value("theme:"+Theme.themeId,"glass",.72)*100; } onEdited: next => Store.setThemeOption("glass",next/100) }
                Field { settingId: "theme.glassStrong"; title: "Popup opacity"; kind: "slider"; minimum: 10; maximum: 100; unit: "%"; value: { Theme.revision; return Store.value("theme:"+Theme.themeId,"glassStrong",.88)*100; } onEdited: next => Store.setThemeOption("glassStrong",next/100) }
                Field { settingId: "theme.radius.popup"; title: "Popup corners"; kind: "slider"; minimum: 0; maximum: 40; unit: " px"; value: { Theme.revision; return Store.value("theme:"+Theme.themeId,"radius.popup",22); } onEdited: next => Store.setThemeOption("radius.popup",next) }
                Field { settingId: "theme.radius.control"; title: "Control corners"; kind: "slider"; minimum: 0; maximum: 30; unit: " px"; value: { Theme.revision; return Store.value("theme:"+Theme.themeId,"radius.control",16); } onEdited: next => Store.setThemeOption("radius.control",next) }
                Field { settingId: "appearance.fromWallpaper"; title: "Colours from wallpaper"; kind: "bool"; value: { Theme.revision; return Store.value("appearance","fromWallpaper",false); } onEdited: next => Store.setValue("appearance","fromWallpaper",next) }
                Field { settingId: "appearance.mono"; title: "Monochrome icons"; kind: "bool"; value: { Theme.revision; return Store.value("appearance","mono",false); } onEdited: next => Store.setValue("appearance","mono",next) }
            }
            Label { text: "Saving updates Abyssal, this app, the lock screen and TideWM’s included theme. GTK, Qt and terminal theme matching are still to be implemented."; color: Theme.subtext; font.pixelSize: Theme.captionSize; wrapMode: Text.WordWrap; Layout.fillWidth: true }
        }
    }
}
