---
name: touchbar
description: Design the person's own Touch Bar with Toque. Install Toque if it is missing, pick buttons and widgets, write a theme, draw a Palco character, put scripts, CI or Claude Code on the bar, then apply it and look at the real bar. Use when someone asks for a bar, a theme, a mascot or a button, or wants to make Toque theirs, in any language ("quero uma barra pra edição de vídeo", "tema neon", "troca o mascote por um gato").
---

# Make someone's Touch Bar

You change the person's files in `~/Library/Application Support/Toque/`, apply them and look at the
result on the real bar. You are done when you have seen it, not when the JSON is written.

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
- **Accessibility:** Toque needs it to press keys (Esc, media keys, shortcuts) and to notice typing. Only
  the person can turn it on, in **System Settings → Privacy & Security → Accessibility**. Tell them; never
  click it for them.
- **Mac without a Touch Bar:** the bar shows on screen (`open -g "toque://bar?show=on"`, or ⌃⌥⌘T).

## 2. What is the bar for?

If the request is vague, ask one question: what they do all day and in which apps, and a look they like.
"Something cool" is enough to start: pick a preset and a theme, show it, then adjust.

Start from what exists rather than a blank file:

| Preset (`examples/presets`) | For | Theme |
| --- | --- | --- |
| `claude-dev` | Claude Code status, CI, Ask Claude buttons | graphite |
| `design` | Figma tools and colour | porcelain |
| `video` | editing and streaming | native-night |
| `music` | playback | oxide |
| `meetings` | mute, camera, leave | capsule |
| `writing` | focus | vellum |
| `everyday` | the usual keys, tidier | minimal |
| `gamer` | RGB | rgb |
| `status-board` | many values at once | paper |
| `palco` | the walking character | palco |
| `control-strip` | close to Apple's own bar | classic |

Pictures of every preset are in `docs/templates.md`; of every theme in `docs/gallery.md`.

## 3. Back up, then write

```bash
cd ~/Library/Application\ Support/Toque
cp items.json "items.before-claude-$(date +%Y%m%d-%H%M%S).json"
```

**The bar** is `items.json`, a JSON array. Item types and every option: `docs/widgets.md`. The essentials:

```json
[
  { "type": "theme", "use": "midnight" },
  { "type": "escape", "align": "left", "width": 64 },
  { "type": "staticButton", "title": "Build", "image": { "systemName": "hammer" }, "align": "left", "width": 90,
    "action": "keyCombo", "keycode": 11, "modifiers": ["command"], "matchAppId": "com.apple.dt.Xcode" },
  { "type": "channel", "id": "ci", "title": "CI", "align": "center", "width": 150 },
  { "type": "claudeCode", "align": "right", "width": 210 },
  { "type": "timeButton", "align": "right", "formatTemplate": "HH:mm", "bordered": false }
]
```

- `align` is `left`, `center` or `right`; `width` is in points. The whole bar is about 1000 pt; keep the
  sum under about 900 so nothing is cut.
- Icons are SF Symbols (`"image": {"systemName": "…"}`) or a file (`"image": {"filePath": "~/x.png"}`).
- Buttons that press letters or shortcuts get a `matchAppId` (a bundle identifier pattern), so they show
  only in that app and never type into another one.
- Actions: `keyCombo`, `keyPress`, `hidKey`, `openUrl`, `shellScript`, `appleScript`, `shortcut` (a
  Shortcuts shortcut), on `singleTap`, `doubleTap` or `longTap`. Use scripts only for what they asked, and
  tell them what each one runs.
- Live values: a `channel` item, filled by `toque set <id> …` or `toque://set?id=…` from any script
  (`docs/integrations.md`, `examples/scripts`). Claude Code status: `{"type": "claudeCode"}`; its hooks
  are installed from the menu, only if they agree.

**A theme** is `themes/<name>.json`. Every key is in `docs/themes.md`; copy one from `examples/themes` or
`themes/examples/` and change it. Use it with `{"type": "theme", "use": "<name>"}` at the top of the bar,
or `open -g "toque://theme?use=<name>"`. Keys worth knowing: `material` (`native`, `liquidGlass`,
`frosted`, `outline`, `flat`, `solid`), `backgroundGradient`, `buttonGradient`, `textColor`, `accentColor`,
`cornerRadius`, `font`, `motion` (`standard`, `elastica`, `palco`) and `effect` (spectrum, breathing, wave,
aurora, chase, starlight, ripple, reactive).

**A character** walks the bar with `"motion": "palco"` and a `palco` item. Draw it in
`palco/character.json`: SVG path data in a 234 × 168 box, parts such as `body`, `eye`, `mouth`, `frontLeg`,
`arm` and `prop`, and their colours. The format and a full example: `docs/themes.md`, "Your own character".
Without the file, the built-in Toque key walks.

## 4. Apply and look

```bash
plutil -p ~/Library/Application\ Support/Toque/items.json >/dev/null   # checks the JSON; also themes, character
open -g "toque://reload"
caffeinate -u -t 2 & sleep 1.5      # the Touch Bar sleeps after about a minute without a key press
screencapture -b -x "$TMPDIR/toque-bar.png"
```

Read `$TMPDIR/toque-bar.png` (2008 × 60 pixels: the whole Touch Bar at 2×) and check it the way the person
will: text cut off, buttons missing, poor contrast, too crowded, the wrong theme. Fix and look again. When
it looks right, show them the picture if your client can show files, and describe it in one line.

- **The capture is black:** the Touch Bar is asleep, or the screen is locked (only the person can unlock
  it; ask them to touch the keyboard and try again). Otherwise Toque stepped aside, either because a text
  field has the focus (it makes way for the typing suggestions; `toque://reload` brings it back) or because
  the front app is set to use its own Touch Bar (menu bar icon → *Use …'s own Touch Bar*).
- **No file, or an error:** the Mac has no Touch Bar. Turn on the bar on screen and capture the screen
  instead (`screencapture -x "$TMPDIR/screen.png"`); the bar is the strip above the Dock.
- **The bar did not change:** the JSON has an error (`plutil -p` says where) or Toque is not running.

## 5. Undo

Copy the backup back over `items.json` and reload. The menu's **Presets** also keeps a backup before it
changes anything.

## Never

- Grant a permission or click through a macOS dialog for them.
- Put a password, token or key in any file here: read secrets from the Keychain or an environment variable
  inside the script instead.
- Edit MTMR's folder, or files outside `~/Library/Application Support/Toque/` and this clone.
