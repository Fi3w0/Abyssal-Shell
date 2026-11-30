# Abyssal Settings

A standalone Qt 6 / C++ settings application with a Qt Quick interface.
It runs independently of Quickshell. Live panel editing and the wallpaper
picker use the running shell's IPC; configuration edits also work offline.

## Build and install

Requires CMake, a C++17 compiler, Qt 6 Quick, Quick Controls 2 and Network.
Qt Test is needed when BUILD_TESTING is enabled. Runtime QML modules include
QtQuick.Dialogs and QtQuick.Effects. TideWM's `wavefmt` must be on PATH to apply Wave edits;
without it the app refuses those writes. It checks syntax, not action semantics.

```sh
cmake -S settings -B build/settings -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$HOME/.local"
cmake --build build/settings -j 4
ctest --test-dir build/settings --output-on-failure
cmake --install build/settings
```

Launch `scripts/abyssal-settings`, or `qs -c abyssal ipc call shell settings`.
The launcher adds the user's local bin directory to PATH. The shell's quick
menu gear and app launcher also open the app. A lock/socket pair reuses the
existing app instead of opening duplicates. No monitor name is compiled in.

## What works

The Drowned archive interface follows the active theme throughout. **Look › This
app** (Ctrl+,) previews the water gradient or blurred image wallpaper, atmosphere,
glass, glow, density, installed font and selection style. Reduced motion freezes
the atmosphere. App preferences use `abyssal/settings.json`; preview changes
stay in a draft until Apply. Reset preserves unknown keys and custom themes can
store an app look. The original features remain available. Desktop has graphical windows, motion
and input pages; raw configuration editors are in Expert. Panels has controls
and a preview, shortcuts record keys and choose actions/apps, and startup apps
uses an installed-app picker. See docs/AUDIT.md for storage and scope.


- Theme selection, automatic editable copies, inline HSV/hex colour editing,
  named theme presets, JSON import/export, contrast checks and a desktop preview.
  Theme opacity and rounding update the preview and saved theme.
- Wallpaper selection per detected output, transition recipes and duration.
- Panel controls and display previews, named layout snapshots, JSON import/export,
  and preview before loading. Widget options and output names survive round trips.
  Widget arrangement remains in the existing live editor.
- Panel controls initially target the window's display, falling back to a
  connected display. Shared defaults are explicitly labelled for displays without
  their own layout. New panels use an unoccupied edge; saved layouts reload live.
- Record/change single-line shortcuts from config.wave and static Wave includes.
- Shortcut actions use a bounded, searchable picker with Desktop, Applications,
  Bash command and custom TideWM action choices. Bash accepts multiline scripts,
  pipes, variables and redirection; commands stay in the draft until Save changes
  and only run when the shortcut is triggered. Existing custom actions remain
  editable without converting their invocation.
- Expert: a searchable file browser beside an editor that fills the available
  space, with independent scrollbars, line numbers and optional line wrapping.
  Search file names and draft contents (including Wave includes), then open a
  matching line. Ctrl+F finds within the current file, F3/Shift+F3 move between
  matches, Ctrl+Shift+F searches all files, and Ctrl+G jumps to a line.
- Graphical TideWM settings plus Expert file editing, preserving comments and unknown keys.
- Windows → Inactive windows: enable automatic depth, choose PNG/JPEG/WebP/GIF,
  preview its first frame, select fill/crop or whole-image fitting, and toggle
  titles. Timing controls use seconds; maximum tier is under Show timing settings.
  Settings participate in Save changes, Undo/Redo, per-setting revert, search
  and page defaults. Custom backgrounds require TideWM 0.90.187+. They replace
  the window view without suspending applications; GIF costs more than static.
- Startup apps: add, enable/disable and remove. Additional apps are written to
  `abyssal-autostart.wave`, included from config.wave. Existing startup commands
  are preserved; apps launch on the next login, never when applying settings.
- Account display name and avatar, used in the shell's quick menu. Password
  changes run the system passwd program in a terminal; the app handles no passwords.
- Update checks, manager/AUR options, notification limits and idle/lock timers.

Edits stay in memory until Apply. All changed files are checked before writes.
The app refuses external modifications or retargeted symlinks, preserves symlinks
when saving, uses QSaveFile and creates private backups plus a path manifest
under `$XDG_STATE_HOME/abyssal/settings-backups`. If a later write fails, earlier
writes are rolled back when they still match this app's write. Other edits are
not overwritten during rollback. Reload/close asks before discarding drafts.

The user-provided 47-page coverage reference and current scope are recorded in
[docs/SETTINGS-MAP.md](docs/SETTINGS-MAP.md). Preset creation/loading stays in the
draft until Save changes; Export writes the explicitly selected file immediately.

## Expanded controls

Home, setting search/history, focused desktop/input pages, advanced groups and
related links are available. Undo/redo, per-row revert, scoped page defaults and
Review retain the explicit Save changes workflow. Panel/widget controls share
the shell schema. Selectors are bounded and searchable; numeric sliders accept
typing; font scaling and high contrast affect this Settings application.

Display arrangement, scale and rotation use `wlr-randr`; tests revert after 15
seconds. Keep stages a draft, Save persists it. Resolution/disable controls await
TideWM protocol support. Cursor changes apply on the next TideWM login. Sound
uses `pactl` and affects the shared audio session on Save. Default applications
write `tidewm-mimeapps.list`, preserving Plasma's preferences. Setup presets can
be saved/imported/exported and reviewed before loading into the draft.

Ctrl+Z / Ctrl+Shift+Z undo/redo drafts outside text editors. Local previews cover
layout/motion, wallpaper timing, notifications and OSD placement. Settings never
runs a shortcut merely because it was saved. Opaque Wave/Lua bindings remain in
Expert; this is not a complete Wave AST editor.

Window rules has an application-order list with source locations and a responsive
editor for literal conditions and supported placement, appearance and behaviour
properties. Changes stay in the protected draft; Do not change removes an
assignment. Regex/expressions, compact rule syntax and nested decorations are
preserved in Expert. Multiple rules can apply together. New rules live in the
managed abyssal-window-rules.wave include; parent-file rules still apply later.

Primary labels are 14px and hints 12px before text scaling. Navigation categories
collapse and open automatically for page/search navigation. Windows has a compact
preview with an explicit Expand button.

Remaining broader inventory includes advanced window-rule forms, GTK/Qt theme
matching, window geometry persistence and pin-on-top. See docs/STATUS.md for
validation and scope.

The design research is recorded in docs/DESIGN.md. No upstream implementation
was copied into this app.

Incoming videos currently switch when ready, without an overlay transition,
to avoid a first-frame callback stall observed in TideWM. Image changes,
including changes from a video snapshot, support the transition recipes.
