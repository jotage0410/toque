# Roadmap

Where Toque is going, in three versions. Checked items exist on `main` today; the rest is planned, in
roughly this order. Versions ship when they are ready, not on dates. Ideas and votes are welcome in the
issues; larger changes go through an `rfc` issue first ([governance](GOVERNANCE.md)).

The idea behind all of it: the Touch Bar as something you design. Other tools let you choose buttons;
Toque also lets you choose how the bar looks, moves and talks to the rest of your Mac, and share that.

## Foundation

Making the fork a project of its own and safe to open.

- [x] Own name, bundle identifier (`io.github.jotage0410.Toque`) and support folder; MTMR setup imported
      on first launch, MTMR's files never changed
- [x] MTMR's update feed and keys switched off, so an MTMR release can never replace Toque
- [x] GPLv3 file, third-party API keys and unused permission strings removed
- [x] MIT licence with MTMR's copyright notice kept; contributing guide, code of conduct, security policy
- [x] CI, release and website workflows; free, unsigned releases (Toque has no paid Apple account; a fork
      with one signs and notarizes with the same workflow, see [releasing](docs/releasing.md))
- [x] Public repository
- [x] First release: [v0.1.0](https://github.com/jotage0410/toque/releases/tag/v0.1.0), free and unsigned
- [ ] A "new version" notice that links to the release (Sparkle updates need notarized builds)
- [x] Toque's own icon
- [ ] Every private API looked up at run time, so a future macOS without one loses a widget instead of
      refusing to launch; "Copy compatibility report" in the menu for bug reports
- [ ] Minimum macOS decided (macOS 15 is recommended: it runs on every Touch Bar Mac that still gets
      security updates); login item through `SMAppService` only
- [ ] Dead and personal code removed: Codex widgets, Yandex weather, iTunes, VOX and VK music paths,
      macOS 10.13 fallbacks, MTMR's DSA key
- [ ] `blacklist` renamed to `blocklist` in code and settings

## v0.1 · Ours and editable

**The first Touch Bar you can edit without touching JSON, with real themes, undo and a live preview on
the bar itself.**

Already there:

- [x] Themes as files that reload on save; seven built-in themes; a JSON schema for autocompletion;
      Theme menu and *New Theme from Current…*
- [x] Elástica (springy presses and sliders) and Palco (a mascot that walks the bar)
- [x] Visual Customizer from MTMR: live preview, drag and drop, typed inspector, validation before saving
- [x] Integrations beyond the original plan: channels, the `toque` command, `toque://` links, Claude Code
      status, Ask Claude buttons, `httpJson`, Shortcuts as an action
- [x] MTMR presets and scripts keep working
- [x] English, Simplified Chinese and Brazilian Portuguese
- [x] Welcome window: what Toque is, the Accessibility permission (ticks itself when granted), a starting
      bar and theme; built-in presets (Essential, Developer, Media) in a **Presets** menu, with a backup
      of the current bar before any change
- [x] Own identity (icon, menu bar glyph, logo), 20 themes with a gallery, project website, CI and a
      release pipeline (unsigned; it signs and notarizes when a fork gives it Apple secrets)

To do:

- [ ] **Configuration v2:** JSON with comments, a version number, stable ids, explicit left / centre /
      right zones, key names instead of key codes, one action format, the theme apart from the bar
- [ ] **Importer:** today's `items.json` and MTMR presets converted to v2 with a report; nothing lost
      (anything without an equivalent is kept and flagged); the original file is never written
- [ ] **Editor:** welcome screen (detects MTMR, starting bars, permissions asked only when needed), the
      bar at full size with zones and a width ruler, catalog with previews in the current theme,
      inspector (look, actions, advanced JSON), groups with an automatic close button, theme gallery
      with quick adjustments, history and settings
- [ ] Unlimited undo; changes applied and saved at once; version history; safe mode (an invalid file
      keeps the last good bar, a crash right after applying rolls back); Option-touch an item on the
      bar to select it in the editor
- [ ] **Theme engine:** colour, type, shape and spacing tokens; layered backgrounds; components drawn
      from a fixed vocabulary; motion as data (moment → behaviour + parameters); light and dark
      variants; reduced motion; `extends`; standard roles (esc, close, symbol, mute…); an event bus
- [ ] Built-in themes System, Elástica and Palco (Paper and Night) rebuilt as data; the mascot isolated in
      its own component
- [ ] Scripts with a time limit; scripts in imported files reviewed before they run
- [x] The Palco mascot rests while the bar is hidden, on Low Power Mode and with Reduce motion
- [x] Materials (native, liquid glass, frosted, outline, flat), gradients and RGB effects as theme keys;
      effects hold a still frame while the bar is hidden, on Low Power Mode and with Reduce motion
- [x] The typing bar: while you type, the words macOS suggests and an emoji strip in the theme, instead
      of the stock bar; `suggestions`, `emoji` and `whileTyping` to place them yourself
- [ ] More app bars (help wanted): Xcode, Preview, Pages, Discord, Slack, the tabs of Arc or Firefox
- [x] Bars for apps: Chrome, Safari, Finder, Mail, Notes, Calendar, Reminders, Photos, VS Code, Obsidian, Zoom, Teams, Keynote, Numbers and Music in the theme (back, forward, reload, the tabs, views), with
      `browserTabs` to place the tabs yourself
- [ ] Every animation pauses when the screen is locked

Done when:

- someone uses it for two weeks without opening the JSON;
- a real bar migrates and looks the same in a capture of the Touch Bar (`screencapture -b`);
- CI finds no theme name hard-coded outside the themes and the mascot component;
- every action in the editor can be undone.

## v0.5 · The theme is yours

**Anyone can make a complete theme, with motion and a character, and send it as one file. A different bar
for each app.**

- [ ] Theme Studio: every token with pickers and live contrast checks, components per state, a motion
      editor with drawn curves and a "play" button, character, variants, preview capture, export
- [ ] Theme packages: one folder or zip with `theme.json`, fonts (with their licences), images and a
      preview; data only, never code
- [x] Character format v1: the Palco character as data in `palco/character.json` (SVG paths, pivots, colours)
- [ ] Character import from an SVG file; reactions tested with sample values
- [x] The bar steps aside while you type, and an app can keep its own Touch Bar
- [x] Designed by asking: Claude Code (or any coding agent) installs Toque, writes the bar, theme or
      character, applies it and checks the real Touch Bar (`CLAUDE.md`, `.claude/skills/touchbar`)
- [ ] Per-app bars: replace or extend the main bar for an app; "simulate this app" in the preview
- [ ] Conditions on items (time of day, battery, external display…)
- [ ] Hold and slide inside groups, if the gesture proves reliable
- [ ] Script protocol v2 (rich JSON output), a separate runner, trust by hash, script editor with "run now"
- [x] Shortcuts as an action
- [ ] Shortcuts as a data source; Toque actions for Shortcuts (switch theme, switch bar, character on/off)
- [ ] Preset packages with a security review on import
- [x] The bar on screen: the real bar in a panel above the Dock, clicks as taps (first version in 0.1.0;
      next: per-display placement and a pixel-exact Touch Bar frame for captures)
- [ ] Public JSON Schema and a command line tool: `migrate`, `apply`, `capture` (`toque check`, which validates
      bars, themes and characters, is done)
- [ ] Two more built-in themes made only with data, to prove the vocabulary

Done when:

- a new built-in theme is made without touching the engine;
- a theme made in the simulator looks the same on a real Touch Bar;
- per-app bars work in three apps;
- importing a test preset with a malicious script runs nothing without approval.

## v1.0 · Open

**A platform where other people publish themes, characters and widgets without asking us, safely.**

- [ ] Widgets in JavaScript with a permission manifest, run outside the bar's process
- [ ] Native plugins as sandboxed extensions, starting with data providers
- [ ] Public gallery as a static index in a repository: submissions by pull request, checked in CI,
      installed from a link after a review
- [ ] Lottie animations for characters and centrepieces
- [ ] Focus mode as a condition
- [ ] Documentation: theme guide, schema reference, JavaScript API, a template theme and a template widget
- [ ] Full accessibility in the editor and on the bar; a high-contrast variant checked by the validator
- [ ] Brazilian Portuguese, English and Simplified Chinese throughout
- [ ] Security review of scripts, JavaScript widgets and plugins

Done when:

- a third-party theme and a third-party widget reach the gallery only through a pull request;
- the security review is done;
- migration from v0.1 onwards is tested with real files.

## Open decisions

These belong to the project owner and are tracked here so contributors know what is settled.

| Question | Leaning |
| --- | --- |
| Minimum macOS | 15 |
| Apple Developer account (notarization, Homebrew, stable Accessibility across updates) | no: Toque is free, with no sales; releases are unsigned |
| How the editor saves | apply and save at once, with undo and history |
| Palco's character and the logo | the Toque key and the Press logo, MIT like the code; anyone can draw their own character |
| File format | JSON with comments |
| When JavaScript widgets arrive | v1.0 |
| MTMR compatibility | import once with a report; the importer stays |
| Built-in themes beyond System, Elástica and Palco | two more in v0.5 |
| Gallery | static index in a repository |

## Not planned

- **Mac App Store:** the private Touch Bar APIs and the lack of a sandbox rule it out.
- **Telemetry:** Toque does not collect usage data.
- **Macs without a Touch Bar** beyond the editor preview and the bar on screen.
