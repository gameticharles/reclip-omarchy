# Changelog

All notable changes to ReClip. Newest first. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
[Semantic Versioning](https://semver.org/). Releases up to 1.6.0 are described
in their commit messages.

## [1.7.0] - 2026-12-20

### Added

- **Multi-monitor shared service (`Service.qml`)**: ReClip now declares both
  `service` and `bar-widget` kinds so a single shell-wide service owns the
  `ShellIpc` target (`reclip`) and the `wl-paste` text/image watchers across
  all monitors. Opening or toggling ReClip via shortcut/IPC now targets the
  focused monitor (via `Hyprland.focusedMonitor`) and closes any open copy on
  other screens.

### Fixed

- **Blank panel / clip items not loading on Qt 6.12**: Fixed circular width
  bindings in the feedback pill (`fbPill` / `fbRow` / `fbTxt`) inside
  `TextEditorModal.qml` and `ImageBottomBar.qml` that triggered an infinite
  `QQuickItem::polish()` loop and aborted scene-graph polishing before the
  header, footer contents, and `ListView` clip delegates could render.
- **Startup history overwrite / truncation race**: Buffered early clipboard
  captures and gated `saveHistory()` behind `historyLoaded && settingsLoaded`
  so an initial `capture.sh` snapshot finishing before async `FileView` load
  cannot overwrite or truncate `clipboard-history.json`.
- **Self-save reload loop**: Guarded `historyFile.onFileChanged` against
  immediately reloading and re-parsing `clipboard-history.json` after ReClip's
  own `setText()` write, and prevented transient `onLoadFailed` errors from
  clearing already-loaded history.
- **Missing delegate roles and broken actions**: Populated `isQr` and `qrText`
  in `displayModel` / `cardItem`, fixed `cardItem.filePath` → `cardItem.path`,
  fixed the Paste Queue footer action (`flushQueue()` → `playPasteQueue()`),
  fixed the Image Editor color picker history reference (`clipboardItems` →
  `history`), and set `textFormat: Text.PlainText` on clip card text so copied
  HTML/XML renders safely as plain text.

## [1.6.1] - 2026-10-23

### Fixed

- ReClip lost the Omarchy theme colours after the Omarchy 4.0.6 update (Qt
  6.12). Qt 6.12 adds a global `Color` object to QtQuick that wins over the
  imported `qs.Commons` singleton, so `Color.background`, `Color.accent` and
  the rest were undefined and the plugin fell back to its hard-coded colours.
  Every use is now qualified as `Commons.Color` (`import qs.Commons as
  Commons`). Use the qualified form in new code; a bare `Color` means
  QtQuick's.

