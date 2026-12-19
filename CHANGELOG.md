# Changelog

All notable changes to Toque are written here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and versions follow [SemVer](https://semver.org).

## [Unreleased] — 0.1.0

First version as Toque, forked from MTMR 0.29.1.

### Added
- **Themes as files.** A theme is a small JSON file in `themes/`; the bar reloads the moment you save it.
  Seven built-in themes (Classic, Midnight, Elástica, Palco, Palco Night, Neon, Paper), a JSON schema for
  editor autocompletion, a **Theme** menu and *New Theme from Current…*.
- Theme keys for accent, stamp and character colours, background patterns (grid, dots, lines) and any
  font file (`.ttf`, `.otf`, `.woff2`) with its weight.
- Motion themes: **Elástica** (springy presses and sliders) and **Palco** (a mascot that walks the bar).
- **Channels**: any program can put a title, an SF Symbol, colours, a state and a progress on the bar by
  writing `channels/<id>.json`, with the `toque` command or with a `toque://` link.
- **Claude Code on the bar**: the `claudeCode` item shows whether a session is working, needs you or is
  done; one tap brings its terminal forward. *Claude Code → Install Hooks…* sets it up.
- **Ask Claude** buttons: send the selection or the clipboard to Claude Code (`claude -p`, no tools) with
  your prompt and get the answer back in place, in the clipboard or on the bar.
- **httpJson**: show one value of any JSON endpoint.
- `"action": "shortcut"` runs a Shortcuts shortcut.
- `toque://` URL scheme: `set`, `clear`, `toast`, `theme`, `reload`, `ask`.

### Changed
- New name, bundle identifier (`io.github.jotage0410.Toque`) and support folder
  (`~/Library/Application Support/Toque`). The MTMR preset, fonts and images are imported on first launch.
- Updates are off until Toque has its own signed feed (the inherited MTMR feed could have replaced the app).

### Removed
- The GPLv3 `DeprecatedCarbonAPI` files (unused), the OpenWeather keys of the original project, MTMR's
  release workflow, funding file, website and personal presets.
- Permission strings the app never used (camera, HomeKit, photos, reminders, administration).
