# Ready-made bars

Whole bars for one kind of work, each with a theme that suits it. They live in
[`examples/presets`](../examples/presets); every picture below is a real Touch Bar capture of the file.
The themes are in the [gallery](gallery.md).

Every button presses a keyboard shortcut, opens an app or shows something. Nothing here deletes, sends or
approves anything, and nothing changes a system setting beyond what the Touch Bar's own keys do
(brightness, volume, Do Not Disturb).

## Installing a bar

Copy the themes once, keep your current bar, then put the new one in its place:

```bash
cp examples/themes/*.json ~/Library/Application\ Support/Toque/themes/
cd ~/Library/Application\ Support/Toque
cp items.json items.mine.json                          # your bar, to come back to
cp /path/to/toque/examples/presets/design.json items.json
toque reload
```

To go back: `cp items.mine.json items.json && toque reload`. Want the buttons but not the theme? Change
the first line to `{ "type": "theme", "use": "classic" }`, or pick another theme in the menu bar.

Buttons that press letters (a tool in Figma, J K L in a video editor) carry a `matchAppId`, so they appear
only while that app is in front and never type into anything else. The captures show them as they look in
that app.

## Developer: Claude Code and CI

![Developer bar with the Graphite theme](images/templates/claude-dev.png)

[`claude-dev.json`](../examples/presets/claude-dev.json) · Graphite

- **Claude**: the most urgent Claude Code session (working, needs you, done); tap to bring its terminal
  forward. Set it up once with *Claude Code → Install Hooks in Claude Code…* ([integrations](integrations.md#claude-code)).
- **CI**: a channel your CI script writes, such as [`github-ci.sh`](../examples/scripts/github-ci.sh).
- **answers**: where *Explain* puts its answer.
- **Fix** and **Explain** send the selected text to Claude Code (`claude -p`, model `haiku`): *Fix* puts the
  corrected text on the clipboard, *Explain* answers on the bar.
- Do Not Disturb and the clock.

## Design: Figma and colour

![Design bar with the Porcelain theme](images/templates/design.png)

[`design.json`](../examples/presets/design.json) · Porcelain, a neutral light theme that does not fight
your colours

- **Figma** opens the app.
- Move (V), Frame (F), Rectangle (R), Pen (P) and Text (T); Zoom to fit (⇧1) and Show or hide the UI (⌘\\).
  These appear only while Figma is in front.
- **Eyedropper** opens Digital Color Meter, which reads the colour under the pointer anywhere on screen.
- **Screenshot** of an area (⌘⇧4).

## Music

![Music bar with the Oxide theme](images/templates/music.png)

[`music.json`](../examples/presets/music.json) · Oxide

- What is playing in Spotify or Music; tap to play or pause.
- Previous, play or pause, next, mute and a volume slider.

The title in the capture is a sample. The first time, macOS asks whether Toque may talk to your player.

## Video and streaming

![Video bar with the Native Night theme](images/templates/video.png)

[`video.json`](../examples/presets/video.json) · Native Night, dim enough for a dark edit suite

- **stream**: a channel for your streaming status, for example
  `toque set stream "live · 01:24:10" --icon dot.radiowaves.left.and.right` from a script. For OBS, swap it for
  a button with [`obs-status.sh`](../examples/scripts/obs-status.sh), which finds out by itself.
- **Camera**, **Screen** and **Break** press ⌃⌥⌘1, ⌃⌥⌘2 and ⌃⌥⌘3. In OBS, give those keys to your scenes in
  *Settings → Hotkeys*; OBS hears them even in the background.
- Reverse, pause and forward (J K L), mark **In** and **Out** (I and O), in Final Cut Pro, Premiere Pro and
  DaVinci Resolve only.
- **Record** opens the macOS screen recording toolbar (⌘⇧5).

## Meetings

![Meetings bar with the Capsule theme](images/templates/meetings.png)

[`meetings.json`](../examples/presets/meetings.json) · Capsule

- **Mute**, **Video** and **Share** (⌘⇧A, ⌘⇧V, ⌘⇧S), then chat, participants and gallery view, all Zoom
  shortcuts, shown only while Zoom is in front. *Share* opens Zoom's picker; nothing is shared until you
  choose.
- Do Not Disturb, the volume and the clock.

For Google Meet in a browser, use ⌘D (microphone) and ⌘E (camera) and set `matchAppId` to your browser; for
Microsoft Teams, ⌘⇧M and ⌘⇧O with `com\.microsoft\.teams2`.

## Writing and focus

![Writing bar with the Vellum theme](images/templates/writing.png)

[`writing.json`](../examples/presets/writing.json) · Vellum

- A Pomodoro timer (tap to start 25 minutes, hold for a 5-minute break) and Do Not Disturb.
- Bold, italic, underline and link (⌘B, ⌘I, ⌘U, ⌘K).
- **Proofread** and **Shorter** send the selected text to Claude Code and put the result on the clipboard,
  so you decide where it goes.

## Control Strip

![Apple's function row with the Classic theme](images/templates/control-strip.png)

[`control-strip.json`](../examples/presets/control-strip.json) · Classic

Apple's own row, key for key: brightness, Mission Control, Spotlight, keyboard light, media keys, mute and
volume, drawn with SF Symbols.

## Everyday

![Everyday bar with the Minimal theme](images/templates/everyday.png)

[`everyday.json`](../examples/presets/everyday.json) · Minimal

Escape on the left; play, brightness, volume, battery, the day and the time on the right. Nothing else.

## Gamer

![Gamer bar with the RGB theme](images/templates/gamer.png)

[`gamer.json`](../examples/presets/gamer.json) · RGB

- CPU load and network speed.
- **Discord**, a screenshot of an area (⌘⇧4) and the screen recording toolbar (⌘⇧5).
- Mute, the volume and the clock, under outlines that carry a slow rainbow.

## Status board

![Status board with the Paper theme](images/templates/status-board.png)

[`status-board.json`](../examples/presets/status-board.json) · Paper

Two channels for your own scripts (**deploy** and **build**) and two numbers read from public JSON APIs
every few minutes: MTMR's GitHub stars and the price of bitcoin. Swap in any URL; see
[JSON from any URL](integrations.md#json-from-any-url).

## Palco

![Palco bar with the Palco theme](images/templates/palco.png)

[`palco.json`](../examples/presets/palco.json) · Palco

The name and the mascot across the middle of the bar, Claude Code on the right and the two sliders the
mascot likes to ride.

## Making your own

Start from the bar closest to what you want and change it: every item type is in [widgets.md](widgets.md),
channels, Claude and Shortcuts in [integrations.md](integrations.md). Key codes for `keyPress` and
`keyCombo` are macOS virtual key codes (A is 0, S is 1, Space is 49); `modifiers` takes `command`,
`option`, `control` and `shift`. A pull request adding your bar to `examples/presets`, with a capture in
`docs/images/templates/`, is welcome.
