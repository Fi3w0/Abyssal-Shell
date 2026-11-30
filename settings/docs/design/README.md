# Drowned archive reference

The approved direction is J (Grotto), with the user's manual edits and the later
lit-edge sidebar and adjustable background changes. J2 (Colors) and J3 (AppLook)
show the palette and the settings window's own appearance controls. Map is the
proposed expanded inventory. These are archived design-canvas sources; their
`support.js` and canvas runtime belong to Claude's private artifact service.
They are reference material, not standalone web pages or application code.

Expert.svg is the 2026-10-23 redesign proposal for the config workspace: a
searchable file browser, an independently scrolling editor, in-file find,
line numbers, wrapping and go-to-line. Fiw selected file-name and content search.
The native implementation uses the active theme and the existing draft/save
pipeline; the sample values and colours in the proposal are illustrative.

ShortcutPicker.svg proposes the 2026-10-23 keybind picker redesign: a bounded
modal with separate searchable desktop/application lists and custom Bash/TideWM
action editors, replacing the oversized combined dropdown.

SPEC.md preserves the final handoff verbatim. Its backend keys, existing-feature
claims and estimates must be checked against the real source. Its live-apply
pipeline and settings.wave include are later phases; the first implementation
retains the existing protected Draft/Apply pipeline, with live visual previews.
Do not interpret the sample status text, keybinds or monitor counts as real data.

Implementation proceeds in stages: theme and controls, registry/navigation,
compositor integration, palette editor, detected system backends, then remaining
pages. The first stage includes This app so the visual foundation is adjustable
and reviewable immediately. See ../STATUS.md for implemented scope and evidence.

SettingsExpansion.svg records the 2026-10-23 proposal for focused pages, setting
search, scoped reset/history, inline previews and embedded widget editing. The
implementation retains the active theme and explicit Save changes workflow.

VisualRefinement.svg records Fiw's approved 2026-10-23 refinement: larger primary
text/hints (14/12px), a compact expandable Windows preview and collapsible
navigation categories. The Window rules list/editor, condition/action groups and
explicit Do not change states were approved in the following design round.
Rendered implementation evidence is in the local visual-refinement review cache.
