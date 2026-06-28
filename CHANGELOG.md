# Changelog

All notable changes to this project are documented here.
This project adheres to [Semantic Versioning](https://semver.org/).

## [1.2.0] - 2026-06-27

Converts copied images, not just snips — so website images (and most app images)
paste into Claude Code too. Designed and hardened via a plan-review that rejected a
broader "any image" first draft; this is the narrowed, safer version.

### Added
- **Convert any clipboard image, not just screenshots.** Copy an image from a
  website / Word / most apps and `Ctrl+V` it into Claude Code. The watcher preserves
  every existing clipboard format (image, text, HTML, app-private) and adds a
  file-drop, so rich paste into email/Word elsewhere stays intact.
- A small rolling `bridge.log` now records `abort:`/`skip:` reasons, not just successes.

### Safety / behavior
- **Skips live Office/OLE objects** (`Embed Source`, `Link Source`,
  `Object Descriptor`, `Link Source Descriptor`) — those can't be reproduced
  faithfully, so they're left untouched. (`Ole Private Data` is intentionally not in
  that list: Windows attaches it to ordinary image clipboards, so it isn't a
  live-object signal.)
- **SAFE rebuild:** aborts and writes nothing if any format can't be reproduced
  (throws or reads back null) or if the clipboard changes mid-rebuild (atomic
  sequence-number guard) — never clobbers a newer copy or silently drops a format.
- The image is re-attached via `SetImage` (reliable) rather than trusting the raw
  format copy; the captured bitmap is disposed on every path (no GDI leak).
- A short debounce skips an identical image re-asserted within a few seconds
  (stops a fight-loop with apps that republish the clipboard each tick).
- Retention shortened to ~1 hour with hard caps on file count and total size.

## [1.1.1] - 2026-06-27

### Fixed
- Cosmetic: the installer success banner no longer prints a doubled "v"
  (e.g. "vv1.1.0"). No functional change to the watcher.

## [1.1.0] - 2026-06-27

Hardening release based on a multi-reviewer pass (security, correctness,
distribution, code quality).

### Changed
- **Convert genuine screenshots only.** The watcher now acts only when the
  clipboard holds an image with no text/HTML/RTF and no file. This stops it from
  rewriting (and stripping rich data off) images copied from browsers, Word, or
  email — and means far fewer images are written to disk.
- **Installer now downloads the watcher** (`clip-image-bridge.ps1`) from a pinned,
  immutable release tag instead of embedding a second copy. The file you audit is
  the file that runs; no more drift between two copies.
- Screenshot retention shortened from ~1 day to ~6 hours, and pruning now runs
  periodically while the watcher is alive (previously only at startup).
- Install pinned to a tagged URL for reproducible installs.

### Fixed
- **Lost screenshots:** the loop no longer advances its clipboard marker before a
  successful save, so a brief clipboard lock no longer silently drops a snip
  (it retries, then gives up after 3 tries with a log entry).
- **Memory/handle leak:** the captured `Bitmap` is now disposed each iteration.
- **Non-English usernames:** the `.vbs` launcher is written as Unicode, so paths
  with non-ASCII characters no longer break the launch.
- Reinstall no longer reports "running" off a dying old process — it waits for the
  old watcher to exit and verifies the new one.

### Added
- A small rolling `bridge.log` (capped) for "is it running / why did it stop".
- `-RunOnce` mode in the watcher for testing.
- Single-source-of-truth, status check, update + troubleshooting docs,
  `SECURITY.md`, `CHANGELOG.md`, `.gitignore`, `.gitattributes`.

## [1.0.0] - 2026-06-27

- Initial release: clipboard watcher that turns raw screenshots into a
  file-on-clipboard so Claude Code's `Ctrl+V` can read them, with a one-line
  installer/uninstaller, single-instance lock, and auto-start at login.
