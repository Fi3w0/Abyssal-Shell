# Inactive-window backgrounds — 2026-10-24

Windows has an Inactive windows group for TideWM's shared depth backgrounds:
enablement, local image/GIF picker and path, first-frame preview, cover/contain,
title visibility and collapsible timing/tier controls. Controls use existing
theme/text/density tokens and the shared Save/Undo/Redo/revert/search/defaults
workflow. Seconds are converted to the compositor's millisecond values.
Configuration is staged through ConfigStore; no live IPC or native desktop
mutation happens while browsing or editing. TideWM 0.90.187+ is required for
custom backgrounds. Client processes are not suspended.

The preview is bounded, static and loads only while this group is visible.
Local-file URLs and literal paths with spaces, Unicode, hash, quotes and
backslashes round-trip safely. Quoted braces no longer look like Wave Lua
blocks to the narrow settings scanner. Missing/unsupported/oversized files
show a preview fallback without erasing the configured path. ConfigStore's
existing file/symlink/external-edit/backup protections remain in force.

An independent settings-depth suite covers path serialization, safe validation,
save/reload/undo/revert and six size/density UI cases with large text. Existing
settings-store/settings-ui suites also pass. Build/test/capture evidence is in
~/.cache/abyssal-settings-depth; a separate build directory avoids the shared
settings build. No TideWM source or fiw-gentoo dotfiles were changed for this UI.

---

# Approved visual refinement and window rules — 2026-10-23

Fiw approved 14px primary labels, 12px hints, a compact expandable Windows
preview and collapsible navigation categories, followed by the window-rule
list/editor design. The reference page is archived as design/VisualRefinement.svg.
Shared text tokens retain font scaling, active-theme colours and JetBrains Mono.
The Windows preview is 120px tall at normal density/text scale and expands on
request; motion/workspace playback retains its full-size scene. Page defaults
share the title row, and advanced focus controls follow the Windows groups.
Navigation auto-opens the target category, accepts keyboard expansion/collapse
and retains the moving lit-edge selection. Deferred selection scrolling yields
when the user moves keyboard focus to another navigation item.

Window rules is an independent workspace: an application-order list and editor
side by side, or list/editor screens at narrow widths. It exposes literal app,
title and initial-identity conditions, PID, startup/X11/urgent/workspace criteria,
and supported scalar placement/appearance/behaviour actions. Unlisted properties
stay unchanged; explicit properties have Do not change; opening actions are
labelled At next opening. Boolean accumulating effects use Do not enable for
false: this does not negate another matching rule. Multiple-rule accumulation is
stated explicitly; there is no misleading winning-rule indicator or reorder.

New rules use the managed abyssal-window-rules.wave include; existing rules are
edited in their original source. Includes are displayed before parent rules,
matching TideWM precedence. A quoted/comment-aware per-rule view and SHA-256
source tokens keep repeated blocks distinct and reject stale edits. Only the
selected assignment changes; comments, unknown keys and nested blocks remain.
Removal of a property removes its assignment instead of writing false. Aliased
symlink includes reuse the existing document. Unreadable/malformed managed files
cannot leave a half-created rule/include draft. Existing backup, external-edit,
symlink and atomic-save protections remain in force. Numeric/enum validation
and matcher/placement constraints run before staging. No saved command executes.

Limits: regex and dynamic expressions remain in Expert because Qt PCRE is not
TideWM's Rust regex validator. Compact/expression rule blocks remain visible but
read-only. Nested decoration overrides and unsupported/aliased values are
preserved and linked to Expert. The form cannot pick a window by clicking it;
that IPC is still TideWM roadmap work. Rules are not yet part of whole-setup
preset snapshots. The broader Settings and TideWM queues remain open.

Validation: full settings-store/settings-ui suites; rule regressions cover
repeated rules, quoted braces/hash/quotes/backslashes, unknown/nested data,
unset/false, stale edits, invalid values, undo/redo, save/external changes,
symlink reuse and malformed managed files. UI cases cover editing, unset/undo,
new-rule dialog and narrow-screen return at both sizes/all densities, plus the
existing four-theme page matrix, navigation, previews and other controls.
The private nested KWin/TideWM harness repeats the visual and six rule-editor
cases and verifies a real Kitty opens floating and pinned after ConfigStore
Save, observed through TideWM IPC. Native compositor/session was not changed.
Captures, harness results and logs:
~/.cache/abyssal-settings-review/visual-refinement.

---

# Task manager window chooser — 2026-10-23

A grouped task manager entry used to cycle windows blindly, with no way to pick
one. Clicking it now opens a bounded popup anchored to the app button with a
titled live thumbnail per window, using the same `ScreencopyView` path as
Alt+Tab (`components/WindowThumbnail.qml`, instantiated only while the popup is
visible). A single window still activates straight away; hovering previews
without pinning, arrows/Tab/Space move and choose, and every card has its own
close button that never activates the window. Choosing unmaps the popup before
activating, as the switcher does.

Open task popups and context menus keep auto-hide panels revealed through a
per-widget `setPopupOpen` hook in the panel context (`bar/Panel.qml`), released
on hide and on widget destruction; captures are freed when the popup closes.

Offscreen regressions (`tests/ui/tst_WindowCards.qml`) cover choosing a specific
window, close-vs-activate, keyboard selection/wrap, selection clamping when a
window disappears and released capture. A live check on the running session
opened two real Kitty windows: both cards reported `hasContent`, choosing focused
the second window, dismissal and the auto-hide hold passed. The isolated nested
compositor cannot screencopy there (no working EGL) and shows the icon fallback,
so capture is verified on the live session instead. Screenshots:
~/.cache/abyssal-settings-review/task-live.

---

# Wide Scroll motion preview fix — 2026-10-23

The reduced-motion correction missed a second failure: Motion animated the third
sample window. With the user's Scroll engine and 0.94 tile proportion, that
window was entirely outside the clipped scene. The running binary was current;
this was a visible-scene bug, not an outdated Settings process.

Motion now animates the first, visible window and holds a 120 ms starting frame
before playing the configured opening duration. A regression using Scroll 0.94,
the Tide animation preset and reduced motion fails on the old implementation
because the target is offscreen, and passes with the fix. It checks the animated
window's viewport intersection, a visible restart, intermediate opacity, repeat
playback and unchanged drafts. All eight existing preview playback cases pass;
the new case also passes in private nested TideWM. Render evidence is under
~/.cache/abyssal-settings-review/preview-scroll-fix.

---

# Explicit preview playback fix — 2026-10-23

The user's reduced-motion preference inadvertently zeroed the duration of
explicitly requested previews. Notification replay only restarted a timer while
an already-visible sample remained static, and the volume sample had no playback.
Earlier coverage loaded these pages but did not click their preview buttons.

Explicit playback now uses restartable timelines independently of decorative
Settings animation preferences. Wallpaper transitions show two distinct local
scenes, window opening fades/scales a sample window, and workspace previews use
the selected slide/fade style. Desktop animation disable switches still produce
an instant transition with an explanatory label. Notification and volume previews
have separate buttons, entrance/hold/exit phases, replay, a changing local volume
bar and the selected OSD edge. They never emit system notifications, change volume
or write settings just by playing.

Regression coverage clicks all four pages with reduced motion on/off, checks
intermediate rendered item properties and replay, notification/OSD disappearance,
volume bar movement, OSD edge changes and unchanged drafts/preferences. Nested
render captures are under ~/.cache/abyssal-settings-review/preview-fix.

---

# Settings expansion — 2026-10-23

Implemented the nine AngelOS review recommendations using Abyssal's own theme
and protected draft/save backend. Proposal: design/SettingsExpansion.svg.

- Search indexes individual desktop/JSON/panel/widget settings, with synonyms,
  recent searches, navigation targets and highlighted rows. Expert remains the
  explicit filename/content fallback.
- Desktop navigation is split into Layout, Windows, Workspaces, Motion, Keyboard,
  Mouse and Touchpad. Advanced groups open for search hits; related links connect
  pages. Home provides integration status, recent saves and resume navigation.
- Drafts have grouped undo/redo, row revert, page defaults and a saved/draft file
  review. Unknown JSON fields and Wave comments remain protected. Panel reset
  keeps output assignments and edges; snapshots preserve explicit output names.
- Panel widgets can be added, removed, reordered and configured in Settings.
  components/WidgetSchema.js is shared with the live shell. GPU choices reuse
  the existing probe, and custom widget images use a file chooser.
- Shortcuts support manual modifier/key entry, source and mode labels, removal
  and proactive conflicts within the same mode. Simple Wave variables are read
  for comparisons; opaque Lua/multiline bindings remain in Expert.
- Selectors are bounded and searchable. Sliders accept typed values, scrolling
  does not change hovered values, and Settings supports font scaling and strong
  contrast. Font choices affect Settings, not other applications' preferences.
- Local scenes preview layout/window/workspace movement, wallpaper timing,
  notification timeout and OSD position. OSD edge changes use notifications.json.
- Displays use wlr-output-management through wlr-randr: arrangement, scale and
  rotation are tested live with a 15-second rollback. Keep stages the draft;
  Save persists it. Closing/discard/undo restores an unsaved live arrangement.
- Cursor preferences are stored in TideWM's environment for the next login.
  Audio uses pactl, applies on Save and rolls back on failure; it affects the
  shared audio session. Default applications use tidewm-mimeapps.list and leave
  generic/Plasma MIME preferences untouched.
- Named setup presets have export/import, a change plan, validation and atomic
  draft loading with undo. They include the theme, shell preferences, panels,
  wallpaper and known desktop options; they do not execute imported commands.

Validation: full settings-store and settings-ui suites pass, including compact
and full-size windows, themes and densities. Shell backend and UI regressions
pass. Live display timeout/keep/save/restore was verified in a private debug
TideWM nested under a virtual KWin host. Captures/logs are in
~/.cache/abyssal-settings-review/settings-expansion. No native compositor restart
or native configuration writes were used for validation.

Capability boundary: TideWM currently advertises only each live output's current
mode and rejects mode changes/disabling outputs. The gap is recorded in its own
ordered TODO; no compositor code or queue order was changed. Full GTK/Qt theme
matching and the remaining 47-page inventory remain separate roadmap work.

---

# Custom shortcuts and action picker — 2026-10-23

Replaced the combined action/application dropdown with one shared, bounded modal
picker. Desktop actions and installed applications have separate searchable,
scrollable lists. Bash command accepts multiline scripts; custom TideWM action
accepts parameterised actions and preserves existing arbitrary spawn invocations.
Selection can be cancelled without modifying the shortcut. Shortcut errors such
as duplicate chords are visible on the page. Script text is included in shortcut
search and in the action button's tooltip.

Scripts are encoded as a single-line `spawn:bash -c` action using POSIX argument
quoting and Bash ANSI-C quoting plus eval to restore and execute the original
script. Settings can decode its own generated actions for subsequent editing;
unrecognised invocations remain raw actions. The compositor handles launching.
Saving only writes the existing protected Wave draft; it never runs the script.

Fixed binding parsing and trailing-comment preservation for quoted commands that
contain braces/hashes, including `} #`. Unknown actions retain their text. The
design proposal is archived in design/ShortcutPicker.svg.

Validation covers command round trips, quotes/backslashes/braces/hashes,
comment retention, protected saves and duplicate chords. GUI checks at both
window sizes and all densities cover filtering, keyboard selection, cancellation,
250 application entries, command editing/reopening, raw action preservation and
no execution on Save. The nested TideWM check explicitly triggers the generated
test action and verifies exact multiline/pipe/variable output. Captures and
execution results are under ~/.cache/abyssal-settings-review/shortcut-picker.

---

# Expert config workspace — 2026-10-23

Replaced the fixed-height raw text box with a viewport-sized workspace. The file
browser and editor scroll independently; TideWM's main config and includes appear
first. The browser searches file names, paths and current draft contents, showing
matching line snippets. Opening a hit selects its literal text and reveals it in
the editor. Results are capped at 200 entries with a visible truncation count.

The editor has visible line numbers, horizontal/vertical scrolling, line wrapping,
case-sensitive literal find, next/previous matches, cursor location and go-to-line.
Ctrl+F searches the current file, Ctrl+Shift+F searches across files, F3/Shift+F3
advance matches and Ctrl+G focuses line navigation. In-file search updates while
typing. Only visible line numbers are instantiated, including when lines wrap.

File switching retains drafts; normal typing and undo update the store without
resetting the editor. Shipped files stay read only. Existing syntax validation,
external-edit protection, backups and explicit Save changes still apply.
The proposal is archived in design/Expert.svg.

Validation: backend search tests cover draft contents, Unicode offsets, included
files, file-name/path matches, empty queries and result caps. The UI regression
exercises both scroll axes, find/case/literal matching, wrapped lines, go-to-line,
undo, file switching without disk writes, cross-file result navigation and
read-only files at 860×560 and 1180×780, in all three densities. The full settings
suite and the same six editor scenarios in isolated nested TideWM pass. Native
review capture: ~/.cache/abyssal-settings-review/expert-redesign/new-files.png.

---

# Panel and sidebar fixes — 2026-10-23

Finished the previous session's pending fixes: the sidebar scrolls to Expert in
small windows, including keyboard focus at all three densities. Panel controls
initially select the window's display or a connected display, distinguish shared
defaults, and only offer free edges for additional panels. Changing displays
resets panel selection; loading a shorter layout clamps it safely.

The live panel check exposed a separate reload bug: PanelLayout disables preload,
so FileView.reload() only invalidated its cached contents after external writes.
The change handler now requests text again. Repeated atomic-save regression
coverage uses the actual service offscreen. An isolated nested TideWM check
verified Settings changing an actual panel from 32px glass to 33px solid while
retaining shared defaults and widget options. Settings store/UI checks pass.

No TideWM source changes or native compositor restart.

---

# Settings revision — 2026-10-22

The graphical desktop revision is implemented. Read AUDIT.md for the option
inventory, backend ownership/precedence, validation and remaining limits.

Added Windows & workspaces, Motion & effects and Keyboard & touchpad pages, with
existing TideWM capabilities exposed through registry-driven controls. Raw Wave
and JSON editors live only in Expert. Shortcuts record keys and choose actions or
installed apps; Startup apps chooses installed applications. Panels now has
native controls and a preview while retaining its graphical widget editor.

Glow uses the shell's actual theme accent. The old glowSource preference is
ignored for compatibility. Wallpaper-derived themes are resolved correctly, and
editing the shared accent also updates the custom theme's active border/shadow.
Header/footer and steppers were restyled, page-width clipping was corrected and
avatars are masked to rounded edges. Notification duration is shown in seconds.
QML object/array serialization is corrected so nested panel/widget and startup
data are retained.

Desktop persistence respects TideWM's parent-over-includes precedence. Selected
parent keys/blocks are updated surgically; other preferences use an owned Wave
include. Existing save protections remain. External config changes reload when
safe and preserve drafts when there is a conflict. The launcher now uses the
configured absolute installed executable path, fixing desktop/portal discovery
when the portal's PATH lacks the user's local bin directory. Running instances
receive page navigation requests.

No TideWM source changes or package installations. No native compositor restart.
Tests use temporary configurations and an isolated nested installed TideWM.

---

# Working handoff — 2026-10-22

The Drowned archive foundation is implemented on top of the existing application.
All eleven original pages remain, plus Look › This app. Theme colours now drive
all settings QML, including the palette, controls, glass groups and background.
The four shipped themes have optional backdrop colours matching the approved J
mock-up. The sidebar has a moving lit-edge indicator and collapses to icons at
narrow widths. There are shared buttons, switches, sliders, steppers, text fields,
dropdowns, group panels, line icons and page fades. JetBrains Mono uses an
installed font with a monospace fallback; no fonts or packages were installed.

This app previews theme/solid/custom/blurred-image backgrounds, window opacity,
shafts, marine snow, drift, glass, glow, selection style, density, font, group
corners and reduced motion. Snow repaints at most every 33 ms, is not instantiated
at zero amount, and stops with reduced motion/disabled drift, when hidden or
minimized, or after ten seconds without focus. Light breathing follows the same
lifecycle. Video wallpaper backgrounds currently fall back to the theme gradient.
The image background uses the first detected output; per-output window matching
is deferred. Window geometry persistence and the pin-on-top action are deferred.

Preferences are drafts in `$XDG_CONFIG_HOME/abyssal/settings.json`, using the
existing validation, atomic writes, external-change checks, symlink protection,
backups and rollback. Live preview does not imply a disk write. Reload discards
the preview with the existing confirmation. Custom themes can store settingsLook;
app overrides win, and reset removes known overrides while retaining unknown
keys. Malformed raw JSON is not replaced by reset. The live-apply/undo backend
and managed settings.wave include have not been implemented yet.

Validation: settings-store covers existing protections plus appearance draft
persistence, invalid values, external edits and reset. settings-ui loads all 12
pages under 4 shipped themes × 3 densities × 2 sizes (860×560 and 1920×1080),
checks live theme changes and discard, and exercises slider, switch, dropdown and
stepper keyboard interactions. Nested TideWM validation uses a private virtual
host and temporary runtime/config directories, with rendered captures of the four
themes and four background modes; no native compositor restart or user config
changes. Captures and logs are kept outside the repo in the local review cache.
The complete expanded settings inventory and registry are still future work.

Approved canvas sources and the full specification are archived in docs/design/.
Do not overwrite the user's unrelated shell changes in this worktree.

---

# Previous handoff — 2026-10-21

First native Qt 6 C++/Quick settings app built and installed locally, with a
.desktop launcher and shell quick-menu gear / app-launcher action / IPC entry.
A running app is reused through a lock and local socket. Native preview was
verified on HDMI-A-2, floating; machine-specific rules stay in the local config.

Implemented: themes/custom copies/colours/opacity/radii, wallpapers/transitions,
panel summary + existing live editor, single-line shortcut addition/editing,
TideWM included-file editor, startup apps, profile name/avatar, passwd terminal,
update settings, notifications and idle. Draft/Apply, JSON checks, wavefmt syntax
validation, external-change and symlink checks, private backups with manifest,
rollback and discard confirmation are present. Tests use temporary configs.
Config tests and all eleven QML pages passed; existing shell regressions pass.

Next: dedicated graphical TideWM display/input/animation/window-rule pages;
embed the panel/widget editor using a shared schema; scope-aware keybind conflict
detection and shortcut recording; default apps and matching GTK/Qt/font settings.
Current keybind matching handles single lines, not a full semantic Wave/Lua AST.

Five wallpaper script recipes: dissolve, undertow, current, bloom, sink. Static
awww images use recipe flags; native image/outgoing video snapshots use the Qt
shader. Incoming videos intentionally bypass overlays: a nested test found a
first-frame callback stall when a video starts under the transition. This remains
a known limitation, documented rather than claimed fixed in the compositor.

No commits or publication were made. The active repo has earlier user/session
changes; do not reset them. Full scope/build instructions are in ../README.md.
