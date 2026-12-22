---
name: touchbar
description: Design the person's own Touch Bar with Toque. Install Toque if it is missing, pick buttons and widgets, write a theme, draw a Palco character, put scripts, CI or Claude Code on the bar, then apply it and look at the real bar. Use when someone asks for a bar, a theme, a mascot or a button, or wants to make Toque theirs, in any language ("quero uma barra pra edição de vídeo", "tema neon", "troca o mascote por um gato").
---

# Make someone's Touch Bar

You change the person's files in `~/Library/Application Support/Toque/` (called *the support folder*
below), apply them and look at the result on the real bar. You are done when you have seen it, not when the
JSON is written.

## 1. Toque running?

```bash
pgrep -x Toque >/dev/null && echo running; ls -d /Applications/Toque.app 2>/dev/null
```

- **Not installed:** from this clone, `./build.sh install` (needs Xcode; a few minutes, so run it in the
  background). Without Xcode: the free download from
  [Releases](https://github.com/jotage0410/toque/releases/latest). It is unsigned, so macOS refuses it the
  first time and the person allows it in **System Settings → Privacy & Security → Open Anyway**.
- **MTMR running** (`pgrep -x MTMR`): ask them to quit it; both want the bar. Toque copies MTMR's bar on its
  first launch.
- **Accessibility:** Toque needs it to press keys (Esc, media keys, every `keyPress` or `keyCombo` button)
  and to see where the focus is. Only the person can turn it on, in **System Settings → Privacy & Security →
  Accessibility**; the welcome window (menu bar icon → *Welcome…*) shows whether it is on. Tell them; never
  click it for them.
- **Mac without a Touch Bar:** the bar shows on screen (`open -g "toque://bar?show=on"`, or ⌃⌥⌘T).

## 2. What is the bar for?

If the request says neither what the bar is for (apps, tasks) nor a look, ask one question: what they do
all day and in which apps, and a look they like. "Something cool" is enough to start: pick a preset and a
theme, show it, then adjust. Keep their current theme unless they asked for a new look.

Start from the preset closest to the request, keep what they asked for and drop the rest (a video
*editing* bar does not need the streaming buttons of `video`). Keep what they rely on from their current
bar, such as Esc, volume and brightness: Toque covers the whole Touch Bar, so it is the only place left
for them. When it does not all fit, cut in this order: what they did not ask for, then what the menu bar
already shows (battery), then labels (an icon alone is narrower). Two presets can be joined: take the items
you need from each.

Write the bar's titles and Ask Claude prompts in the person's language, not the preset's.

| Preset (`examples/presets`) | For | Theme | Theme built in? |
| --- | --- | --- | --- |
| `claude-dev` | Claude Code status, CI, Ask Claude buttons | graphite | no, copy it |
| `design` | Figma tools and colour | porcelain | no, copy it |
| `video` | editing (J K L, In, Out) and streaming | native-night | no, copy it |
| `music` | playback | oxide | no, copy it |
| `meetings` | mute, camera, leave | capsule | no, copy it |
| `writing` | focus | vellum | no, copy it |
| `everyday` | the usual keys, tidier | minimal | yes |
| `gamer` | RGB | rgb | yes |
| `status-board` | many values at once | paper | yes |
| `palco` | the walking character | palco | yes |
| `control-strip` | close to Apple's own bar | classic | yes |

**Themes.** Fourteen are built into the app: aurora, classic, elastica, frost, liquid-glass,
liquid-glass-light, midnight, minimal, native, neon, palco, palco-night, paper and rgb. The other twenty
are files in this clone's `examples/themes/`; to use one, copy it into the support folder's `themes/`
first. A `use` that names a theme that is neither built in nor in `themes/` is ignored without an error, so
the bar keeps the plain look. `use` is the file name without `.json`, not the theme's `name`. Copies from
the clone keep their `$schema` as it is. Pictures: `docs/gallery.md` (themes), `docs/templates.md`
(presets).

For a look in words: *clean* or *minimal*: minimal, hairline, minimal-light, paper; *like Apple's*: native,
native-glass, classic; *dark*: midnight, graphite, native-night; *glass*: liquid-glass, frost; *warm or
paper*: vellum, porcelain, paper; *fun*: palco, elastica, neon, synthwave; *gamer*: rgb, led-strip.

A theme picked in the menu bar icon wins over the bar's `use`. Check with
`defaults read io.github.jotage0410.Toque io.github.jotage0410.toque.settings.themeOverride` (an error
means none). When they asked for a new look, `open -g "toque://theme?use=preset"` after writing hands the
choice back to the bar; otherwise leave their menu choice alone.

## 3. Back up, then write

```bash
cd ~/Library/Application\ Support/Toque
stamp=$(date +%Y%m%d-%H%M%S)
cp items.json "items.before-claude-$stamp.json"
[ -f palco/character.json ] && cp palco/character.json "palco/character.before-claude-$stamp.json"
```

Back up a theme file the same way before you change one that is already there.

**The bar** is `items.json`, a JSON array. The full reference of item types and options is
`docs/widgets.md`; the presets are the best examples. The essentials:

```json
[
  { "type": "theme", "use": "midnight" },
  { "type": "escape", "align": "left", "width": 64 },
  { "type": "staticButton", "title": "Build", "image": { "systemName": "hammer" }, "align": "left", "width": 90,
    "action": "keyCombo", "keycode": 11, "modifiers": ["command"], "matchAppId": "com\\.apple\\.dt\\.Xcode" },
  { "type": "channel", "id": "ci", "title": "CI", "align": "center", "width": 150 },
  { "type": "claudeCode", "align": "right", "width": 210 },
  { "type": "timeButton", "align": "right", "formatTemplate": "HH:mm", "bordered": false }
]
```

- `align` is `left`, `center` or `right`; `width` is in points. The bar is about 1000 pt wide. Items without
  a `width` take the room their content needs (count about 60 pt each), and there are a few points between
  items; keep the total under about 900. Past that the middle scrolls sideways under a finger, so what is out
  of sight is easy to never find. While typing, the middle also holds an emoji button and the words, about 330
  pt, next to the buttons for the app in front. The `palco` item is the exception: it takes at
  least 200 pt and stretches to fill whatever is left in the middle. Buttons for different apps never show
  together, so count the widest app's set plus what is always there.
- Icons are SF Symbols (`"image": {"systemName": "…"}`) or a file (`"image": {"filePath": "~/x.png"}`).
  A name that does not exist draws no icon, so check the capture. A button or group that shows only an
  image file and no title needs a `"label"` ("Weather"), the name VoiceOver reads for it.
- **One action on the item itself:** `"action"` with its keys, run by a tap. `keyCombo` takes `keycode` and
  `modifiers` (`command`, `shift`, `option`, `control`); `keyPress` takes a `keycode` alone; also `openUrl`
  (`url`), `shellScript` (`executablePath`, `shellArguments`), `appleScript` and `shortcut` (the name of a
  Shortcuts shortcut). **Several actions or other gestures:** an `"actions"` array of
  `{"trigger": "singleTap" | "doubleTap" | "tripleTap" | "longTap", "action": …}`.
- **Shortcuts:** write them by the character, `{"action": "keyCombo", "key": "[", "modifiers": ["command"]}`:
  Toque finds the key on the person's own layout (Brazilian ABNT2, European ones), so punctuation works
  too. `key` also takes `return`, `tab`, `space`, `delete`, `esc`, `left`, `right`, `up`, `down`, `f1`–`f12`.
  A dead key (` on ABNT2) has no key of its own; prefer another shortcut there. Their layout:
  `defaults read com.apple.HIToolbox AppleSelectedInputSources | grep -i 'layout name'`.
- **Key codes** (`keyPress`, `hidKey`, an old `keyCombo` with `keycode`) are physical key positions on a US
  layout, so punctuation lands elsewhere on other layouts. The codes: a 0, s 1, d 2, f 3, h 4, g 5, z 6, x 7, c 8, v 9,
  b 11, q 12, w 13, e 14, r 15, y 16, t 17, 1 18, 2 19, 3 20, 4 21, 6 22, 5 23, = 24, 9 25, 7 26, - 27, 8 28,
  0 29, ] 30, o 31, u 32, [ 33, i 34, p 35, return 36, l 37, j 38, ' 39, k 40, ; 41, \ 42, , 43, / 44, n 45,
  m 46, . 47, tab 48, space 49, ` 50, delete 51, esc 53, left 123, right 124, down 125, up 126.
- **Buttons for a site** (Google Sheets, YouTube) do not exist: `matchAppId` sees the browser, not the page, so
  they show in all of Chrome. Say so, and leave out shortcuts that do something else on other pages (⌘D is a
  bookmark).
- **Buttons for one app** get a `matchAppId`: a regular expression searched anywhere in the front app's
  bundle identifier (`com\\.apple\\.FinalCut` in JSON, or simply `FinalCut`). They show only while that
  app is in front, so a letter key never types into another app. Find an app's identifier with
  `osascript -e 'id of app "Final Cut Pro"'`. If the app is not on this Mac: Word `com.microsoft.Word`,
  Excel `com.microsoft.Excel`, PowerPoint `com.microsoft.Powerpoint`, VS Code `com.microsoft.VSCode`,
  Chrome `com.google.Chrome`, Firefox `org.mozilla.firefox`, Safari `com.apple.Safari`, Spotify
  `com.spotify.client`, Music `com.apple.Music`, Final Cut Pro `com.apple.FinalCut`, Xcode
  `com.apple.dt.Xcode`, Figma `com.figma.Desktop`, Slack `com.tinyspeck.slackmacgap`, Zoom `us.zoom.xos`,
  Notion `notion.id`, Pages, Keynote and Numbers `com.apple.iWork.Pages` (`.Keynote`, `.Numbers`), WhatsApp
  `net.whatsapp.WhatsApp`, Telegram `ru.keepcoder.Telegram`, Discord `com.hnc.Discord`, Obsidian
  `md.obsidian`. Take shortcuts from the app's own help or its vendor's shortcut page; leave out one you
  cannot confirm.
- **While typing** the middle of the bar becomes Toque's typing bar: an emoji button and the words macOS
  suggests, in the theme (`docs/widgets.md`, *The typing bar*). Items for the app in front stay, so a button
  meant for writing (B I U, a footnote) works while they write, scoped with `matchAppId`. To change what
  shows while typing, place `suggestions` and `emoji` and mark items `"whileTyping": "show"`, `"hide"` or
  `"keep"`. It needs the Accessibility permission; without it, or with *While typing → Apple's suggestions*
  in the menu, Toque steps aside for the stock bar instead.
- **A second bar while holding a key:** items with `"holding": "option"` (or `"command"`, `"control"`,
  `"shift"`) replace the bar while that key is held alone; `"holding": "keep"` stays in every layer (Escape,
  the clock). Quick shortcuts and holds that type or click never bring it up (`docs/widgets.md`, *Layers while
  holding a key*). `open -g "toque://holding?key=option&seconds=4"` shows it without holding the key.
- **Chrome, Safari, Finder, Mail, Notes, Calendar, Reminders, Photos, VS Code, Obsidian, Zoom, Teams, Keynote, Numbers and Music** already get a bar of Toque's in the theme: back,
  forward, reload, the tabs and a new tab in the browser; views, a new folder and the trash in Finder; reply,
  forward and archive in Mail; styles, checklist and table in Notes; palette, terminal and debugging in VS
  Code; views in Calendar; done and flag in Reminders; favorite, rotate and crop in Photos; palette and graph in Obsidian; mute, video and share in Zoom and Teams; play, slides and comments in Keynote; rows, columns, sort and filter in Numbers; volume and the mini player in Music (`docs/widgets.md`, *Bars for apps*). Buttons of the preset for one of these apps (`matchAppId`) replace it, so add them only
  when they ask for something different there, and then include what they would miss (in Chrome: back, forward,
  reload and `browserTabs`). `browserTabs` places the tabs elsewhere. Tell them macOS asks
  once whether Toque may control the browser, to read the tab titles.
- **Music:** the `music` item follows the first player running (Music before Spotify) and is blank when
  nothing plays. Tell them macOS asks once whether Toque may control the player.
- Scripts run with the person's rights: write only what they asked for and tell them what each one runs.
- **Ask Claude:** a button that sends the selected text to the `claude` command, and a channel that shows the
  answer on the bar for 30 seconds (it is on the clipboard too, whatever the `output`):

  ```json
  { "type": "askClaude", "title": "Explain", "width": 100, "image": { "systemName": "questionmark.bubble" },
    "prompt": "Explain this in one short sentence: {text}", "input": "selection", "output": "bar", "model": "haiku" },
  { "type": "channel", "id": "claude-answer", "align": "center", "width": 240 }
  ```

  Ask for one short sentence: a longer answer does not fit. `"output": "replace"` writes over the selection
  instead (`docs/integrations.md`).
- **Is OBS live? Is the internet good?** `examples/scripts/obs-status.sh` and `internet.sh`, ready for a
  `shellScriptTitledButton`; copy them into the support folder. The `network` item shows how much goes through,
  not whether the connection is good.
- **Live values:** a `channel` item, filled by `toque set <id> …` or `toque://set?id=…` from any script
  (`docs/integrations.md`, `examples/scripts`). Claude Code status: `{"type": "claudeCode"}`; its hooks
  are installed from the menu, only if they agree.

**A new theme** is `themes/<name>.json` in the support folder: copy the closest one and change it (the
built-in ones are copied, as files, to the support folder's `themes/examples/`; a copy moved up to `themes/`
needs its `"$schema"` changed to `"./theme.schema.json"`, the one for a theme written from nothing too). Every key is in `docs/themes.md`. Use it with
`{"type": "theme", "use": "<name>"}` at the top of the bar. Keys worth knowing: `material` (`native`,
`liquidGlass`, `frosted`, `outline`, `flat`, `solid`), `backgroundGradient`, `buttonGradient`, `textColor`,
`accentColor`, `cornerRadius`, `font`, `motion` (`standard`, `elastica`, `palco`) and `effect`
(`"aurora"`, or `{"type": "chase", "colors": […], "target": "borders"}`; types spectrum, breathing, wave,
aurora, chase, starlight, ripple, reactive).

**A character** walks on a `{"type": "palco"}` item, with any theme. It goes away in the apps that
get a bar of Toque's (Chrome, Notes, Finder…) and while they type, unless it has `"whileTyping": "keep"`: tell
them, or they will think it broke. `"motion": "palco"` (the `palco` and
`palco-night` themes) goes further: the whole bar becomes ink on paper, so buttons lose their outlines and
materials, and the character also rides the volume knob. To keep a theme's look, such as
Neon's pink outlines, keep its own motion and just add the `palco` item. Draw the character in
`palco/character.json`: SVG path data in a 234 × 168 box, about 23 pt tall on the bar, so bold shapes
read and fine detail does not. The format, the drawing order and a full example: `docs/themes.md`, "Your
own character". Without the file, the built-in Toque key walks. `examples/characters/` has ready ones (a
cat); start from the closest.

Write plain JSON: no comments and no trailing commas, even though Toque accepts them, so other tools can
read the file.

## 4. Apply and look

Check each file you wrote, apply, wake the bar and capture it:

```bash
toque=~/Library/Application\ Support/Toque/bin/toque
"$toque" check                      # items.json; then "$toque" check <file> for each theme or character file
open -g "toque://reload"
caffeinate -u -t 2 & sleep 1.5      # wakes the display if it slept; the bar reads fine while idle
screencapture -b -x "$TMPDIR/toque-bar.png"
```

`check` lists every mistake at once, with the line for a typing one: a type, theme, icon, colour or action
that does not exist, a missing key, a bad `matchAppId`; in a theme, a key, option or number out of range; in a
character, a part that does not exist or a path command the bar cannot draw (an arc). The bar leaves most of
those out without a word, so fix all of them before you apply. If it answers `commands: …`, Toque is 0.2.0 or
older: use `plutil -p <file>`, which finds only the typing mistakes.

`toque://reload` is the way to apply; saving the file alone is not always seen. Read
`$TMPDIR/toque-bar.png` (2008 × 60 pixels: the whole Touch Bar at 2×) and check it the way the person
will: text cut off, missing icons, poor contrast, too crowded, the wrong theme, a button that says
**unknown** (a `type` Toque does not know). Fix and look again.

**Buttons with a `matchAppId` are hidden in the capture**, because the app in front is yours, not theirs.
Check them one app at a time, without opening the app: keep the real file aside, write a temporary
`items.json` where that app's items lose their `matchAppId` and the other apps' items are left out, apply,
capture, and put the real file back even if something failed (the backup from step 3 is the safety net):

```bash
cd ~/Library/Application\ Support/Toque
cp items.json "$TMPDIR/items-real.json"
# write the temporary items.json for one app here, then:
open -g "toque://reload"; caffeinate -u -t 2 & sleep 1.5; screencapture -b -x "$TMPDIR/toque-app.png"
cp "$TMPDIR/items-real.json" items.json; open -g "toque://reload"
```

**While typing** the middle of the bar changes (step 3). Look at it too, without a text field:

```bash
open -g "toque://typing?seconds=8"; caffeinate -u -t 2 & sleep 1.5; screencapture -b -x "$TMPDIR/toque-typing.png"
```

So do the app bars: `toque://app?name=browser` (example tabs), `finder`, `mail`, `notes` or `vscode`.

```bash
open -g "toque://app?name=browser&seconds=8"; caffeinate -u -t 2 & sleep 1.5; screencapture -b -x "$TMPDIR/toque-browser.png"
```

When it looks right, show them the picture if your client can show files, and describe the bar in one line,
in their app and in the others. Toque's menus are in the Mac's language (English, Português, 简体中文):
name a menu item in theirs, for example *Ao digitar* for *While typing*.

- **The capture is black:** most often the screen is locked (only the person can unlock it; ask them to
  touch the keyboard and try again), or the display is asleep. Otherwise Toque stepped aside, either because
  a text field has the focus and the menu says *While typing → Apple's suggestions* (or Toque has no
  Accessibility permission; `toque://reload` brings it back), or because the front app is set to use its
  own Touch Bar (menu bar icon → *Use …'s own Touch Bar*).
- **No file, or an error:** the Mac has no Touch Bar. Turn on the bar on screen and capture only its
  window, never the whole screen (other windows are theirs):

  ```bash
  open -g "toque://bar?show=on"; sleep 2
  id=$(osascript -l JavaScript -e 'ObjC.import("CoreGraphics"); ObjC.deepUnwrap(ObjC.castRefToObject($.CGWindowListCopyWindowInfo($.kCGWindowListOptionOnScreenOnly, 0))).filter(w => w.kCGWindowOwnerName === "Toque" && w.kCGWindowBounds.Width > 300 && w.kCGWindowBounds.Height < 100).map(w => w.kCGWindowNumber)[0]')
  screencapture -x -o -l"$id" "$TMPDIR/toque-bar.png"
  ```

  Leave the bar on screen if they want it there; `toque://bar?show=off` hides it.
- **The bar did not change:** a file has a mistake (`check` says where), Toque is not running, the
  theme named in `use` does not exist, or a theme picked in the menu wins over it (see Themes above).

## 5. Undo

Copy the backups back (`items.json`, and `palco/character.json` if you drew one) and reload. With no older
character to bring back, delete `palco/character.json` and the Toque key returns. The menu's **Presets**
also keeps a backup before it changes anything.

## Never

- Grant a permission or click through a macOS dialog for them.
- Put a password, token or key in any file here: read secrets from the Keychain or an environment variable
  inside the script instead.
- Edit MTMR's folder, or files outside the support folder and this clone.
