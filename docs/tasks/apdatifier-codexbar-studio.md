# Task: Apdatifier Updates, CodexBar AI Tracker & Panel/Theme Studio

Three layers built one at a time, each reviewed visually before implementation.

## Order

1. **Layer 1: Apdatifier-classic Updates Integration** (done — verified via Python + QML UI tests)
   - Mock-up: `settings/docs/design/ApdatifierUpdates.svg`
   - High-density aligned version-diff table (`PACKAGE | CURRENT | NEW | REPO`) in Drowned Archive style (ocean backdrop, light shaft, corner brackets, lit-edge rows, zero hardcoded colours) with sortable columns, package/category icons, search, source/important filter tabs, compact/extended toggle, expandable row details (single-package upgrade + ignore/unignore), per-source upgrade split button, and `fwupdmgr` firmware support.
   - Panel widget styles (`compact`, `badge`, `dot`) + configurable left/middle/right click actions + Drowned Archive hover summary card + right-click quick source menu.
   - Verified: 31 Python tests (`test_updates.py` + suite), 20 QML offscreen UI tests (`tests/run-ui`), zero hardcoded hex colors in new/modified QML.
2. **Layer 2: CodexBar-style Universal AI Tracker** (done — verified via Python + QML UI tests + live Quickshell)
   - Mock-up: `settings/docs/design/CodexBarAiTracker.svg`
   - Universal provider engine (`scripts/ai-usage`, `services/AiUsage.qml`) with built-in catalog (Claude, Codex, Gemini, OpenRouter, Ollama, Copilot, Cursor, DeepSeek, Kimi, Mistral) and custom provider builder (`http_json`, `command`, `json_file`, `status_only`, env-var auth, dot-path extraction, live test probe).
   - Drowned Archive popover (`panels/AiUsagePanel.qml`, `components/AiProviderCard.qml`, `components/AiProviderEditor.qml`) with Overview + per-provider tabs, pace ticks, credit/spend bars, local Ollama VRAM readout, and inline `+ Add` drawer.
   - CodexBar bar widget (`widgets/AiUsage.qml`, `panels/AiUsagePopups.qml`) with switchable `merged` and `individual` modes and Drowned Archive hover summary card.
   - Verified: 39/39 Python tests (`test_ai_usage.py` + suite), 25/25 Qt Quick UI tests (`tst_AiUsage.qml` + suite), zero hardcoded hex colors.
3. **Layer 3: Unified Live Edit Mode, Panels & Theme Studio** (done, verified via CTest + Python + QML UI tests + live Quickshell)
   - Mock-ups: `settings/docs/design/PanelThemeStudio.svg`, `settings/docs/design/UnifiedEditMode.svg`
   - Unified Live Edit Mode workbench (`edit/PanelSettings.qml`, `components/ArchiveColorPicker.qml`, `edit/EditPill.qml`, `shell.qml`) replacing the 3 separate edit overlays with one centered Drowned Archive editor: panel switcher, visual 6-shape picker (`fill`, `fit`, `islands`, `dock`, `capsules`, `custom`), inline HSV colour selector for panel tint & border (Theme roles or custom `#hex`), fixed Theme picker, built-in 2-column Add widgets catalog, and Selected widget inspector.
   - Per-panel style overrides (`bgColor`, `borderColor`, `borderWidth`, `opacity`, `radius`, `margin`) in `services/PanelLayout.qml` and `bar/Panel.qml` inheriting `Theme.*` tokens when unset.
   - Abyssal Settings parity (`settings/qml/PanelsPage.qml`, `PanelPreview.qml`, `ThemePage.qml`, `ThemePreview.qml`): clickable live panel preview, inline `ColourEditor` for panel tint/border, 13-token seed/harmony/depth Palette Generator, and one-click AA contrast auto-fix.
   - Verified: 3/3 `abyssal-settings` CTests (`settings-store`, `settings-ui`, `settings-depth`), 45/45 Python tests, 28/28 QML offscreen UI tests, live Quickshell reload clean.

## Verification plan (Layer 1)

- Python unit tests: `python3 -m unittest tests/test_updates.py` (new tests for `fwupdmgr`, icon categories, ignore/unignore validation, single-package upgrade commands).
- QML / UI tests: `tests/run-ui` (table rendering, search/filter, density toggle, click action dispatch, ignore/unignore).
- Static checks: `qmllint` on modified QML files.
- Live/nested verification: test on a throwaway config/home without modifying live user files.
