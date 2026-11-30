# AngelOS settings comparison — 2026-10-23

Reviewed source commit `79add8bf5a4c0fb8fb9acdf47607f973edfa6e02` from MixaDoDs/AngelOS-Dotfiles. This is a source inspection, not a runtime validation of AngelOS. Compared with the current Abyssal worktree, including the new Expert workspace and shortcut picker.

The recommendations below are for Abyssal. They do not imply copying AngelOS’s visual themes, Niri integration or distro-specific setup. No application or compositor behavior changed during this review.

## 1. Search individual settings

Observed: AngelOS indexes pages, groups and rows, supplies synonyms, remembers searches and opens/scrolls/flashes the matched control.

Recommendation: Abyssal’s sidebar currently filters page titles/keywords and desktop registry labels. Expert search searches raw files separately. Build one setting index with stable row IDs, synonyms, current values and jump targets; include configurable controls beyond Desktop. Keep raw-file search as an explicit fallback.

Source: [SettingsSearch.qml](https://github.com/MixaDoDs/AngelOS-Dotfiles/blob/79add8bf5a4c0fb8fb9acdf47607f973edfa6e02/.config/quickshell/angelos/services/SettingsSearch.qml), [SettingsView.qml](https://github.com/MixaDoDs/AngelOS-Dotfiles/blob/79add8bf5a4c0fb8fb9acdf47607f973edfa6e02/.config/quickshell/angelos/modules/settings/SettingsView.qml).

## 2. Short pages with advanced sections

Observed: A two-level category/page tree composes groups, folds uncommon groups under More and loads them on demand. Search can open those groups.

Recommendation: Apply the existing 47-page coverage map incrementally. Split Windows/workspaces, input and panel/widget groups into coherent pages; keep commonly used controls visible and put rare tuning under Advanced. Add related-page links. Avoid empty pages that imply integrations work.

Source: [tree.json](https://github.com/MixaDoDs/AngelOS-Dotfiles/blob/79add8bf5a4c0fb8fb9acdf47607f973edfa6e02/.config/quickshell/angelos/modules/settings/tree.json), [ComposedPage.qml](https://github.com/MixaDoDs/AngelOS-Dotfiles/blob/79add8bf5a4c0fb8fb9acdf47607f973edfa6e02/.config/quickshell/angelos/modules/settings/ComposedPage.qml).

## 3. Undo, scoped reset and change feedback

Observed: AngelOS exposes undo and per-page reset using a setting-key registry; changed-page counts are visible.

Recommendation: Keep Abyssal’s explicit Save changes model. Add per-row revert to saved value, page reset to documented defaults, undo/redo of drafts and a review of pending changes. Make saved vs draft vs default values distinguishable. Reset must preserve unknown keys, comments and unrelated documents.

Source: [PxPage.qml](https://github.com/MixaDoDs/AngelOS-Dotfiles/blob/79add8bf5a4c0fb8fb9acdf47607f973edfa6e02/.config/quickshell/angelos/widgets/PxPage.qml), [SettingsKeys.qml](https://github.com/MixaDoDs/AngelOS-Dotfiles/blob/79add8bf5a4c0fb8fb9acdf47607f973edfa6e02/.config/quickshell/angelos/services/SettingsKeys.qml), [SettingsView.qml](https://github.com/MixaDoDs/AngelOS-Dotfiles/blob/79add8bf5a4c0fb8fb9acdf47607f973edfa6e02/.config/quickshell/angelos/modules/settings/SettingsView.qml).

## 4. Inline behavior previews

Observed: SettingRow can open an inline animated preview; WindowsPage and composed pages wire previews to current options.

Recommendation: Extend the current theme/panel previews to workspace/window motion, Scroll widths/centering, notification timeout and OSD position. Preview each setting using representative local scenes; do not move or restart the native compositor to demonstrate an option.

Source: [SettingRow.qml](https://github.com/MixaDoDs/AngelOS-Dotfiles/blob/79add8bf5a4c0fb8fb9acdf47607f973edfa6e02/.config/quickshell/angelos/widgets/SettingRow.qml), [WindowsPage.qml](https://github.com/MixaDoDs/AngelOS-Dotfiles/blob/79add8bf5a4c0fb8fb9acdf47607f973edfa6e02/.config/quickshell/angelos/modules/settings/pages/WindowsPage.qml).

## 5. Panel and widget editing in Settings

Observed: BarLayoutEditor supports drag-and-drop placement and hidden widgets inside the settings app.

Recommendation: Abyssal currently sends Arrange widgets to the shell’s live editor. Embed equivalent controls for add/remove/reorder, spacers and widget options beside the panel preview. Preserve Abyssal’s single ordered row and spacer semantics; do not replace them with AngelOS’s fixed left/center/right storage model.

Source: [BarLayoutEditor.qml](https://github.com/MixaDoDs/AngelOS-Dotfiles/blob/79add8bf5a4c0fb8fb9acdf47607f973edfa6e02/.config/quickshell/angelos/modules/settings/BarLayoutEditor.qml).

## 6. Refine shortcuts further

Observed: AngelOS provides modifier buttons, a manually typed key name and a conflict hint before applying a combination.

Recommendation: The new Abyssal picker already covers custom Bash, apps and arbitrary actions. Next add manual key-name/modifier entry for compositor-intercepted keys, inline conflict identification before Add/Update, source/include labels, removal and scoped conflict handling. Preserve submaps; do not claim the existing single-line parser understands arbitrary Lua.

Source: [ShortcutsPage.qml](https://github.com/MixaDoDs/AngelOS-Dotfiles/blob/79add8bf5a4c0fb8fb9acdf47607f973edfa6e02/.config/quickshell/angelos/modules/settings/pages/ShortcutsPage.qml).

## 7. Consistent control behavior

Observed: PxCombo caps popup height and constrains it to the window. WheelGate lets scrolling continue through sliders/spinners until the user intentionally engages the control.

Recommendation: Apply bounded popups and consistent keyboard/search behavior to remaining selectors, such as startup apps and presets. Audit actual Qt wheel handling before adding a guard; do not assume Abyssal currently has AngelOS’s historical wheel bug. Improve editable numeric values, inline validation, text scaling and contrast on wallpaper backgrounds.

Source: [PxCombo.qml](https://github.com/MixaDoDs/AngelOS-Dotfiles/blob/79add8bf5a4c0fb8fb9acdf47607f973edfa6e02/.config/quickshell/angelos/widgets/PxCombo.qml), [WheelGate.qml](https://github.com/MixaDoDs/AngelOS-Dotfiles/blob/79add8bf5a4c0fb8fb9acdf47607f973edfa6e02/.config/quickshell/angelos/widgets/WheelGate.qml), [SettingRow.qml](https://github.com/MixaDoDs/AngelOS-Dotfiles/blob/79add8bf5a4c0fb8fb9acdf47607f973edfa6e02/.config/quickshell/angelos/widgets/SettingRow.qml).

## 8. Real system pages, starting with displays

Observed: MonitorPage offers a display arrangement editor and a keep/revert flow; Outputs reverts risky changes after 15 seconds. DefaultsPage reads compatible applications and updates defaults through a backend.

Recommendation: Prioritize graphical display arrangement/mode/scale controls with capability checks and rollback, then fonts/cursors, sound and default apps. Confirm TideWM supports each operation before exposing it. Missing compositor features go in TideWM’s own TODO. Show whether changes are session-specific or desktop-wide; protect the separate Plasma session.

Source: [MonitorPage.qml](https://github.com/MixaDoDs/AngelOS-Dotfiles/blob/79add8bf5a4c0fb8fb9acdf47607f973edfa6e02/.config/quickshell/angelos/modules/settings/pages/MonitorPage.qml), [Outputs.qml](https://github.com/MixaDoDs/AngelOS-Dotfiles/blob/79add8bf5a4c0fb8fb9acdf47607f973edfa6e02/.config/quickshell/angelos/services/Outputs.qml), [DefaultsPage.qml](https://github.com/MixaDoDs/AngelOS-Dotfiles/blob/79add8bf5a4c0fb8fb9acdf47607f973edfa6e02/.config/quickshell/angelos/modules/settings/pages/DefaultsPage.qml).

## 9. Home and whole-setup presets

Observed: AngelOS has a home with everyday shortcuts/frequently used pages and whole-setup presets with a change plan and undo.

Recommendation: Add a compact home for system/backend status and recent changes. Expand beyond Abyssal’s existing theme/panel snapshots to named whole-setup presets with a change summary before loading. Keep profiles portable and output assignments explicit.

Source: [DlcHomePage.qml](https://github.com/MixaDoDs/AngelOS-Dotfiles/blob/79add8bf5a4c0fb8fb9acdf47607f973edfa6e02/.config/quickshell/angelos/modules/settings/pages/DlcHomePage.qml), [PresetsPage.qml](https://github.com/MixaDoDs/AngelOS-Dotfiles/blob/79add8bf5a4c0fb8fb9acdf47607f973edfa6e02/.config/quickshell/angelos/modules/settings/pages/PresetsPage.qml).

## Implementation follow-through — 2026-10-23

The nine recommendations now have implementations within the capabilities of the
existing backends. See [STATUS.md](STATUS.md) for delivered controls, validation
and explicit limitations. Display modes/disable remain a TideWM TODO item, and
font controls currently affect Settings itself. The larger inventory remains a
separate roadmap.

## Original suggested next pass

Build the common row/navigation foundation first: setting-level search and jump targets, scoped reset/undo, advanced groups and consistent selector behavior. Then embed panel/widget editing and add contextual previews. Ship display forms and additional system pages in separate validated passes.

Use Abyssal’s active theme and protected draft/save backend. Propose new UI with a mock-up before implementing it, as required by TODO.md. Do not install AngelOS or alter native desktop configuration as part of this comparison.
