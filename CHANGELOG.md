# Changelog

All notable changes to Toque are written here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and versions follow [SemVer](https://semver.org).

## [Unreleased]

### Added
- `toque check [file]` lists every mistake in a bar, a theme or a character at once: the line of a typing one,
  and the types, themes, icons, colours, actions and keys that do not exist, which the bar leaves out without a
  word, with the closest name that does. It answers in the Terminal, without opening Toque again; the Claude Code
  skill runs it before applying a bar.
- The weather works without a key: it comes from [Open-Meteo](https://open-meteo.com). With an `api_key` it still
  comes from OpenWeather. Your place is sent rounded to about a kilometre.
- Two example scripts for a `shellScriptTitledButton`: `obs-status.sh` (OBS live, recording or just open, from
  its own log) and `internet.sh` (how good the connection is).

### Changed
- A mistake in `items.json` shows on the bar with its line and column, as in *items.json: Unexpected “"” at
  line 8, column 5*, instead of "bad preset". A tap opens the Customizer (the mistake in MTMR #468).

### Fixed
- The network item shows what goes through the Mac's network ports. It added up every interface, so a VPN's
  traffic counted twice and traffic that never left the Mac showed as internet (MTMR #218). It also reads the
  system's counters itself instead of keeping a `netstat` running.
- The clock keeps its width as the seconds pass (MTMR #180), and `timeZone` takes names such as
  `America/New_York` on the bar too: only the editor's preview understood them, and the bar showed local time.
- A tap on the input source item goes through all your keyboard layouts and languages in order; with three or
  more it only switched between the first two (MTMR #255).
- The weather item no longer stays an hourglass for ever: without a key it did, and the editor said an empty key
  used a built-in one. It now says when the key is wrong or the location is off, and starts by itself once you
  allow it (MTMR #438). It also locates the Mac once per update instead of all the time.
- With no internet yet, right after login or waking, the weather and currency items try again in 30 seconds; it
  was their whole interval, half an hour or ten minutes. A currency code that does not exist shows as `DOLAR?`.
- A tap you give the CPU or Yandex weather item replaces their own: both ran, so Activity Monitor opened too.
- A slow script button no longer holds back the others: they ran one at a time, so one that hung stopped every
  script button and swipe until its own interval was over.
- A button for "every app but Excel" (`^(?!…)`), or one that shows only while typing, no longer turns off the
  ready-made bars of Chrome, Finder, Mail and the rest.
- A mistake in how the `toque` command is used shows only its message, without a script error after it.
- `"width"` on an icon group works in every theme: without a theme style the group kept its own 32 points
  (MTMR #350).
- A Toque built from the source says its own version in *About Toque*, the newest one in this file, instead of
  0.29.1, MTMR's when Toque started. A build made straight in Xcode says 0.0.0-dev.

## [0.2.0] - 2026-12-22

### Added
- **Layers while holding a key.** Items with `"holding": "option"` (or `"command"`, `"control"`, `"shift"`)
  become the bar while that key is held alone, and your bar comes back when you let go; `"holding": "keep"`
  stays in every layer. A quick shortcut, or a hold that types or clicks, never brings the layer up. Customize
  Touch Bar offers it under *While holding* and marks those items in the preview; `toque://holding?key=option`
  shows the layer without holding the key. The `everyday` example has a ⌥ layer. Asked for in MTMR #131.
- **Items that show only while something is true.** A `channel` item without a `title` is on the bar only
  while its channel has a value (`toque set` brings it, `toque clear` or `expires` takes it away); before, a
  cleared channel left an empty button. The FAQ shows this and how to update an item the moment something
  happens instead of polling. MTMR #36 and #328.
- **`space` item.** An empty gap, 16 points or its `width`, that keeps a button such as Sleep away from its
  neighbours so it is not touched by accident; in Customize Touch Bar under Groups & Gestures. MTMR #69.
- **Bars for apps.** While Chrome, Safari, Finder, Mail, Notes, Calendar, Reminders, Photos, VS Code,
  Obsidian, Zoom, Teams, Keynote, Numbers or Music is in front, the middle of the bar becomes that app's buttons in your theme: back,
  forward, reload, the front window's tabs and a new tab in the browser; views, Quick Look, a new folder and
  the trash in Finder; reply, forward and archive in Mail; the text styles, checklist and table in Notes; the
  command palette, terminal, search and debugging in VS Code; today, the views and a new event in Calendar;
  done, flag and indent in Reminders; favorite, rotate, edit and crop in Photos; the palette, reading view,
  links and graph in Obsidian; mute, video, share and raise hand in Zoom and Teams; play, the slides and
  comments in Keynote; rows, columns, sort and filter in Numbers; volume and the MiniPlayer in Music. Tap a
  tab to switch to it. The browser is asked for its tabs only while they are on the bar, and one that takes more than three
  seconds to answer keeps the tabs already shown instead of holding up other buttons. The shortcuts work on
  any keyboard layout. A preset's own buttons for the app win, and the menu turns the bars off.
  `browserTabs` puts the tabs anywhere; `toque://app` shows an app's bar for a few seconds.
- Shortcuts by the character they type: `{"action": "keyCombo", "key": "[", "modifiers": ["command"]}` is ⌘[
  on any keyboard layout, Brazilian and European ones included (a `keycode` is a US position). The editor
  has it as the *Shortcut* action.
- **The typing bar.** While a text field has the focus, the middle of the bar becomes an emoji button and
  the words macOS suggests, drawn in your theme, instead of giving the bar back to the stock one. Tap a word
  to write it; the emoji button opens a strip of emoji, the ones you use first. Place `suggestions` and
  `emoji` yourself and say what each item does while typing with `"whileTyping"`. It needs the
  Accessibility permission; without it Toque uses Apple's suggestions. `toque://typing` shows it for a few
  seconds with example words, so a theme can be checked while typing; the editor marks those items
  *While typing*.
- **Make it yours by asking.** Open the repository in Claude Code and ask for the bar you want: `CLAUDE.md`
  and the `touchbar` skill (`.claude/skills/touchbar`) teach it to install Toque, start from a preset, write
  the bar, a theme or a character, apply it and look at the real Touch Bar. `AGENTS.md` points other coding
  agents to the same steps.
- `./build.sh install`: a Release build for this Mac, copied to Applications and opened.
- The README and the site show the real bar a fresh Claude made from one sentence.
- On a Mac without a Touch Bar, the skill captures only the on-screen bar's window, not the whole screen.
- A cat in `examples/characters/cat.json`, ready to use.
- `"label"` names an item for VoiceOver: a button or a group that shows only your own image is read by that
  name instead of as an unnamed button.
- A README in Simplified Chinese (`README.zh-CN.md`).
- A test taps every button of every app bar, with the keys collected instead of pressed: each sends one
  shortcut, on the key that types its character on the Mac's layout, and no two buttons of a bar send the same.
- How to add a bar for another app in `CONTRIBUTING.md`, with a *Bar for an app* request form.
- Links to the Discussions: show your bar in Show and tell, ask in Q&A.

### Changed
- `toque://reload` and `toque://theme` bring the bar back if it had stepped aside for typing, so a change
  shows at once.
- A drawn character without `eyeClosed` or `eyeStar` keeps its open eyes in the dark and at full
  brightness, instead of losing them.
- The character docs give the size on the bar, line widths, drawing order and a full example with shoes
  and every eye; the `palco` item is documented as working with any motion, so a theme keeps its outlines.
- The bar stays while you type in an app it has its own buttons for: B I U in Word work while you write,
  and J K L in a video editor no longer hide it.
- The menu's *Typing suggestions while typing* switch is now *While typing*: suggestions and emoji in your
  theme, Apple's suggestions, or the bar as it is. Whoever had turned the switch off keeps the bar as it is.
- `docs/widgets.md` is Toque's reference now: MTMR's install steps, links and tracking pixel are gone, and
  it documents `keyCombo`, `shortcut`, actions written on the item, key codes and how `matchAppId` matches.

### Fixed
- VoiceOver reads the name of every icon button on the bar, in the Mac's language ("Back", "Voltar", "后退");
  it read nothing, because the coloured copy of the icon the button draws lost the icon's description. The
  symbol, close and mute that the Palco theme draws as shapes of its own are named too, and the icon picker
  shows and finds the icons by their translated names.
- The CPU item no longer adds a reference to the system's host port at every reading (one every few seconds
  for as long as Toque ran), and no longer crashes when the kernel's tick counter wraps around after weeks
  of uptime. The unused per-thread code it came with is gone.
- The input source item no longer keeps a copy of the keyboard layout each time the layout changes or you tap it.
- The currency and weather items no longer stop Toque when the web answers with something unexpected (a list,
  an empty weather list, no icon) or, on macOS 12 and 13, when the preset's currency, units or key has a
  stray space. `"maxToShow": 0` in the calendar item shows one event instead of stopping Toque.
- A `"refreshInterval"` of 0 or less no longer runs the item's timer or script in a loop: it is read as 0.25 s.
- The dock item's `filter` reads the whole app name (an accent or an emoji cut its end off), and the docs show
  how to leave a few apps out instead of listing the ones to keep (MTMR #333). `"bordered": false` on a group
  with a title is no longer ignored (MTMR #189).
- The calendar item (`upnext`) shows your events again after the first launch. It learned it could read the
  calendar only from the answer to the permission request, so once access was granted it stayed blank on every
  launch after (MTMR #390). On macOS 14 and later it asks for full access, the only kind that reads events.
- The Pomodoro item's end of cycle notification is in the Mac's language.
- Customize Touch Bar no longer offers a title, image, width, position or "only in app" for the theme item,
  which is never drawn.

## [0.1.0] - 2026-12-19

First version as Toque, forked from MTMR 0.29.1.

### Added
- **Themes as files.** A theme is a small JSON file in `themes/`; the bar reloads the moment you save it.
  Fourteen built-in themes (Classic, Native, Liquid Glass, Liquid Glass Light, Frost, Minimal, RGB, Aurora,
  Midnight, Elástica, Palco, Palco Night, Neon, Paper) and twenty more in the gallery (`examples/themes`),
  a JSON schema for editor autocompletion, a **Theme** menu and *New Theme from Current…*. Eleven ready
  bars in `examples/presets` (developer, Claude, music, meetings, design, gamer…).
- **Materials**: `material` gives every button a look in one key: `native` (Apple's own keys),
  `liquidGlass` (clear glass with a light rim and a soft shadow), `frosted`, `outline`, `flat` or `solid`.
  Gradients for the bar (`backgroundGradient`, `backgroundAngle`), the buttons (`buttonGradient`) and their
  outline (`borderGradient`), plus `highlight`, `shadow` and `buttonOpacity`. Sliders get a matching thumb.
- **RGB effects**: `effect` lights the bar, the buttons, their outlines or their text with spectrum,
  breathing, wave, aurora, chase, starlight, ripple (from your finger) or reactive (the button you touch),
  with your colours, speed and intensity. Drawn by Core Animation on the GPU; they hold a still frame with
  Reduce Motion, in Low Power Mode and while the bar is hidden. Items can have their own or `"none"`.
- Theme keys for accent, stamp and character colours, background patterns (grid, dots, lines) and any
  font file (`.ttf`, `.otf`, `.woff2`) with its weight.
- Motion themes: **Elástica** (springy presses and sliders) and **Palco**, where the Toque key, a little
  keycap with sneakers, walks the bar. Draw your own character in `palco/character.json` (SVG paths,
  pivots and colours); it keeps every animation.
- **Channels**: any program can put a title, an SF Symbol, colours, a state and a progress on the bar by
  writing `channels/<id>.json`, with the `toque` command or with a `toque://` link.
- **Claude Code on the bar**: the `claudeCode` item shows whether a session is working, needs you or is
  done; one tap brings its terminal forward. *Claude Code → Install Hooks…* sets it up.
- **Ask Claude** buttons: send the selection or the clipboard to Claude Code (`claude -p`, no tools) with
  your prompt and get the answer back in place, in the clipboard or on the bar.
- **httpJson**: show one value of any JSON endpoint.
- `"action": "shortcut"` runs a Shortcuts shortcut.
- `toque://` URL scheme: `set`, `clear`, `toast`, `theme`, `reload`, `ask`, `bar`.
- **The bar on screen**: the same bar (themes, Elástica, the Palco, live items) in a floating panel above
  the Dock, on the screen the pointer is on, at 85 to 150%. A click is a tap, a held click a long press,
  and dragging works on sliders and the volume cord. ⌃⌥⌘T, *Show Bar on Screen* in the menu,
  `toque bar [on|off|toggle]` or `toque://bar?show=toggle` show and hide it. On a Mac without a Touch Bar
  it is on from the first launch. `-ToqueSimulateNoTouchBar YES` tries it on a Mac that has one.
- The `palco` item takes `"title"`, `"highlight"` and `"dim"`, so the name on the stage is yours
  (`"toque"` by default).
- **Out of the way when you type.** While a text field of another app has the focus, Toque shrinks to its
  Control Strip button so the typing suggestions and the app's own buttons show, and comes back when the
  focus leaves. It asks where the focus is (never the text, never in password fields); without the
  Accessibility permission, and in Chrome and Electron apps, it goes by the rhythm of the keys. *Typing
  suggestions while typing* in the menu turns it off.
- **Customize Touch Bar** knows every item type (Claude Code, Ask Claude, channels, httpJson, Codex, the
  theme and the Palco stage), and `toque://customize` opens it.

### Changed
- Releases are free and unsigned: Toque has no paid Apple Developer account. The README, the FAQ and the
  release notes explain how to open it the first time.
- The menu item that keeps an app's own Touch Bar says so: *Use Chrome's own Touch Bar* (it was *Toggle
  current app in blacklist*).
- New name, bundle identifier (`io.github.jotage0410.Toque`) and support folder
  (`~/Library/Application Support/Toque`). The MTMR preset, fonts and images are imported on first launch.
- Updates are off until Toque has its own signed feed (the inherited MTMR feed could have replaced the app).
- The Elástica slider takes its pins, outline, number and fill from the theme (`textColor`, `accentColor`,
  `trackColor`, `trackBackground`), so it shows on light themes.
- Bundled icons inside titles (weather, Pomodoro, the loading hourglass) take the theme's icon colour
  instead of white, so they show on light themes.
- A theme font given as a file with several faces uses its regular face: `SFNS.ttf` drew every title in its
  extra-expanded width.
- Claude Code and Ask Claude texts on the bar are in English, Portuguese and Chinese like the rest of the
  app (they were in Portuguese only).
- A local build (ad hoc, or "Sign to Run Locally") opens as built: the hardened runtime, which refused the
  embedded Sparkle without a Team ID, is on only when the build is signed with a real identity.
- The build no longer adds 1 to `CFBundleVersion` in `Info.plist` on every Release build.

### Fixed
- The preview in Customize Touch Bar showed each item one place off (the theme item counted as a position)
  and on a black strip; it now matches the bar, in the theme's colours.
- On Palco Night a button's title stayed dark after a press.
- RGB effects on text no longer make the title look bold.

### Removed
- The GPLv3 `DeprecatedCarbonAPI` files (unused), the OpenWeather keys of the original project, MTMR's
  release workflow, funding file, website and personal presets.
- Permission strings the app never used (camera, HomeKit, photos, reminders, administration).
- MTMR's DSA public key (`dsa_pub.pem`): Toque's feed will be signed with its own EdDSA key.
