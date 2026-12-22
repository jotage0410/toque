# Toque, for Claude

People open this repository in Claude Code for one of two things. Work out which before you start.

1. **They want their own Touch Bar** (most people): "make me a bar for video editing", "a neon theme",
   "put my CI on the bar", "swap the mascot for a cat". You change *their* files, not Toque's code. Use the
   **touchbar** skill (`.claude/skills/touchbar/SKILL.md`, or `/touchbar`): it installs Toque if needed,
   writes the bar, applies it and looks at the real Touch Bar before telling them it is done.
2. **They want to change Toque itself** (a new widget type, a bug): read [CONTRIBUTING.md](CONTRIBUTING.md)
   and [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md). Build with `./build.sh`, test with `./build.sh test`.

Answer in the person's language. They usually don't know JSON and don't need to: show them the bar, not
the file.

## Quick map

| What | Where |
| --- | --- |
| The bar (items, order, widths, its theme) | `~/Library/Application Support/Toque/items.json` |
| Themes | `~/Library/Application Support/Toque/themes/*.json`; 14 are built into the app, 20 more are in this clone's `examples/themes/` (copy one into `themes/` to use it) |
| The Palco character | `~/Library/Application Support/Toque/palco/character.json` |
| Values that scripts put on the bar | `toque set …` or `toque://set?…` ([integrations](docs/integrations.md)) |
| Every item type and action | [docs/widgets.md](docs/widgets.md) |
| Every theme key, materials, effects, the character format | [docs/themes.md](docs/themes.md) |
| Ready-made bars to start from (11) | [examples/presets](examples/presets), pictured in [docs/templates.md](docs/templates.md) |

- Check a bar you wrote: `~/Library/Application\ Support/Toque/bin/toque check` lists every mistake, also the
  ones the bar leaves out without a word (a type, theme, icon or colour that does not exist).
- Apply a change: `open -g "toque://reload"` (the `toque` command does the same, but it may not be on the
  `PATH`). Switch theme: `open -g "toque://theme?use=<name>"`.
- See the bar: `screencapture -b -x "$TMPDIR/toque-bar.png"`, then read the image.
- Install or update Toque from this clone: `./build.sh install` (Xcode, a few minutes; run it in the background).

## Never

- Grant Accessibility or any other permission for them, or click through a macOS dialog: those are theirs.
- Install the Claude Code hooks (*Claude Code → Install Hooks…* writes `~/.claude/settings.json`) without
  asking first.
- Put a password, token or key in `items.json` or a theme: scripts there are plain text.
- Touch MTMR's folder (`~/Library/Application Support/MTMR`); Toque only reads it once, on first launch.
