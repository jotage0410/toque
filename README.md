<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="Resources/Brand/logo-dark.svg">
    <img src="Resources/Brand/logo.svg" alt="Toque" width="280">
  </picture>
</p>

<h3 align="center">A Touch Bar you can design.</h3>

<p align="center">
  Open it in Claude Code and ask for the bar you want, or write a theme in a few lines of JSON and watch it
  change as you save. Buttons that run anything.<br>
  Claude Code, your CI and any script or API, right under your fingers. Free and open source.
</p>

<p align="center">
  <a href="https://github.com/jotage0410/toque/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/jotage0410/toque/actions/workflows/ci.yml/badge.svg"></a>
  <a href="LICENSE"><img alt="MIT License" src="https://img.shields.io/badge/license-MIT-0E0F13"></a>
  <img alt="macOS 12 or later" src="https://img.shields.io/badge/macOS-12%2B-0E0F13">
  <img alt="Apple silicon and Intel" src="https://img.shields.io/badge/Apple%20silicon%20%2B%20Intel-universal-0E0F13">
</p>

<p align="center">
  <a href="https://jotage0410.github.io/toque/"><b>Website</b></a> ·
  <a href="docs/gallery.md"><b>Theme gallery</b></a> ·
  <a href="docs/themes.md">Themes</a> ·
  <a href="docs/integrations.md">Integrations</a> ·
  <a href="docs/widgets.md">Widgets</a> ·
  <a href="ROADMAP.md">Roadmap</a> ·
  <a href="README.pt-BR.md">Português</a> ·
  <a href="README.zh-CN.md">简体中文</a>
</p>

<p align="center">
  <img src="docs/images/hero.gif" alt="A real Touch Bar switching between Toque themes, then the Palco theme with its mascot announcing that the build passed" width="100%">
</p>

## Make it yours with Claude

Toque is made to be changed by asking. Clone it, open it in
[Claude Code](https://docs.claude.com/en/docs/claude-code) and say what you want:

```bash
git clone https://github.com/jotage0410/toque.git
cd toque
claude
```

> *make me a bar for editing video, dark, with the timeline keys only in Final Cut*<br>
> *a theme that matches my VS Code*<br>
> *swap the walking mascot for a cat*<br>
> *put my GitHub Actions status on the bar*

Claude installs Toque if you don't have it, writes your bar, applies it and looks at your real Touch Bar
before it says it's done. The steps it follows are in [`.claude/skills/touchbar`](.claude/skills/touchbar/SKILL.md);
Codex, Cursor and other agents follow the same ones ([AGENTS.md](AGENTS.md)). You never have to open a JSON
file, and everything it writes is a small file you can read and undo.

This bar came from one sentence, *"a bar for coding with Claude, neon theme, and swap the mascot for a
cat"*, given to a Claude that had never seen the project. A capture of the real Touch Bar:

<p align="center"><img src="docs/images/asked-neon-cat.png" alt="A black Touch Bar in neon pink: esc, Claude, answers, the name toque, a cat walking, an Explain button, volume with the cat on the knob, the time" width="100%"></p>

The cat is in [examples/characters](examples/characters/cat.json), ready to use.

## Why Toque

The Touch Bar was a strip of glass that could have been anything, and mostly showed the same buttons.
Toque makes it yours:

- **Design it like a web page, see it like a native app.** A theme is a small JSON file: colours, font,
  corners, a material, the way things move. Save the file and the bar redraws on the spot. More than
  thirty themes ship in the [gallery](docs/gallery.md), and *Theme → New Theme from Current…* gives you a
  copy to start from.
- **Premium materials.** Liquid Glass with a light along the top edge and a gradient rim, a Native look
  that matches Apple's own Touch Bar, frosted glass, hairline outlines or flat colour, for the whole bar
  or a single button.
- **RGB, done with taste.** A spectrum that runs around the keys, waves, aurora, breathing, starlight,
  a ripple from your finger or keys that light up as you touch them. Drawn on the GPU (about 1 % CPU),
  and they rest on Low Power Mode and with Reduce Motion.
- **Motion with personality.** Presses that squash like jelly and sliders that stretch (Elástica), or a
  stage where a mascot walks the bar and speaks up when something happens (Palco).
- **Claude Code under your fingers.** See whether a session is thinking, running a tool, waiting for you
  or done. When Claude needs you, the bar blinks and taps your finger; one tap brings its terminal
  forward. Ask Claude buttons fix, translate or explain the selected text in any app.
- **Anything can talk to the bar.** `toque set deploy "live" --icon checkmark.circle.fill` from a script, a
  cron job or a `toque://` link, and it shows up. Pull a value from any JSON API, run any Shortcut.
- **Typing, in your theme.** Click into a text field and the middle of the bar becomes the words macOS
  suggests and an emoji button, drawn like the rest of your bar; tap a word to write it. Prefer Apple's
  suggestions? *While typing* in the menu. Apps that you prefer with their own Touch Bar can keep it:
  *Use Chrome's own Touch Bar*.
- **Your apps, in your theme too.** Back, forward, reload and your tabs in Chrome and Safari; views and a
  new folder in Finder; reply and archive in Mail; checklists and styles in Notes; the command palette,
  terminal and debugger in VS Code; today, the views and a new event in Calendar; done, flag and indent in
  Reminders; favorite, rotate, edit and crop in Photos; the palette, links and graph in Obsidian; mute, video,
  share and raise hand in Zoom and Teams; play, the slides and comments in Keynote; rows, columns, sort and
  filter in Numbers; volume and the MiniPlayer in Music, drawn like the rest of your bar instead of the stock one.
- **A second bar under ⌥.** Mark items `"holding": "option"` and they take the bar while you hold ⌥ (or ⌘,
  ⌃, ⇧), and your bar comes back when you let go. A quick ⌘C, or ⇧ held to type a capital, leaves it alone.
- **No Touch Bar? It lives on your screen.** Press ⌃⌥⌘T and the same bar floats above the Dock, on any
  Mac, with your theme and your buttons.
- **Starts in a minute.** A welcome window asks for the one permission it needs, offers a starting bar
  (Essential, Developer, Media) and a theme, and keeps a backup of whatever you had.
- **Everything MTMR did, still here.** 35+ widgets (media, battery, AirPods, weather, calendar, Pomodoro,
  network, eject, Sidecar…), gestures, groups, the visual Customizer, and your MTMR preset imported on
  first launch. In English, Português and 简体中文.

<p align="center">
  <img src="docs/images/themes/native.png" alt="Native theme, close to Apple's own Touch Bar" width="100%"><br>
  <img src="docs/images/themes/liquid-glass.png" alt="Liquid Glass theme" width="100%"><br>
  <img src="docs/images/themes/liquid-glass-light.png" alt="Liquid Glass Light theme" width="100%"><br>
  <img src="docs/images/themes/minimal.png" alt="Minimal theme" width="100%"><br>
  <img src="docs/images/effects/rgb.gif" alt="RGB theme: a spectrum runs around every key" width="100%"><br>
  <sub>Real captures from a Touch Bar. More in the <a href="docs/gallery.md">gallery</a>.</sub>
</p>

<p align="center">
  <img src="docs/images/apps/switching.gif" alt="A real Touch Bar in the Palco theme: the typing suggestions, then the bars of Chrome with its tabs, Finder, Mail, Notes and VS Code, while esc and the right side stay" width="100%"><br>
  <sub>One bar, app by app: while you type, in Chrome, Finder, Mail, Notes and VS Code the middle becomes what that moment needs, in your theme.</sub>
</p>

| Claude is thinking | Running a tool | Needs you | Done |
| --- | --- | --- | --- |
| ![Thinking](docs/images/claude-thinking.png) | ![Running a tool](docs/images/claude-tool.png) | ![Needs you](docs/images/claude-needs-you.png) | ![Done](docs/images/claude-done.png) |

## Install

Toque is free and open source, with no paid Apple account behind it, so its downloads are not notarized
by Apple. Two ways in:

**Download.** Get `Toque-<version>-unsigned.zip` from
[Releases](https://github.com/jotage0410/toque/releases/latest), unzip it, move Toque to Applications and
open it once; macOS refuses the first time. Open **System Settings → Privacy & Security**, scroll to the
message about Toque and click **Open Anyway**. Or, in Terminal:

```bash
xattr -dr com.apple.quarantine /Applications/Toque.app
```

After an update, macOS forgets the Accessibility permission: remove Toque from the list and add it again
([FAQ](docs/faq.md#macos-says-toque-cannot-be-opened-or-cannot-be-verified-what-do-i-do)).

**Build from source**, with no warnings at all:

```bash
git clone https://github.com/jotage0410/toque.git
cd toque
./build.sh run
```

`./build.sh run` builds a debug copy and opens it (`./build.sh help` lists the other commands, such as
`release` and `dmg`). Move
`Toque.app` to `/Applications` to keep it. The welcome window walks you through the Accessibility
permission, which Toque needs to send keys such as Esc and the media keys. If you used MTMR, quit it
first: Toque brings your preset, fonts and images along.

Requirements: macOS 12 or later. A MacBook Pro with a Touch Bar, or any Mac with the bar on screen.
Developed and tested on macOS 27 with an M2.

## Make it yours

Everything lives in `~/Library/Application Support/Toque/`:

| File | What it is |
| --- | --- |
| `items.json` | your bar: which items, where, how wide (*Open preset* in the menu) |
| `themes/*.json` | your themes; `themes/examples/` has the built-in ones to copy from |
| `channels/*.json` | values that scripts and apps put on the bar |
| `bin/toque` | the command line tool |

A whole theme can be this small:

```json
{
  "$schema": "../theme.schema.json",
  "name": "Dusk",
  "material": "liquidGlass",
  "backgroundGradient": ["#6B4A8E", "#2C2556", "#11131F"],
  "backgroundAngle": 0,
  "textColor": "#FFFFFF",
  "cornerRadius": 10
}
```

![The Dusk theme on a real Touch Bar](docs/images/themes/dusk.png)

Save it as `themes/dusk.json`, pick it in the **Theme** menu and keep editing: the bar follows every
save. Every key is in [docs/themes.md](docs/themes.md), and the JSON schema gives your editor
autocompletion. Example bars live in [examples/presets](examples/presets).

## Integrations in one minute

```bash
# Put anything on the bar (add {"type": "channel", "id": "deploy"} to items.json)
toque set deploy "deploying…" --icon arrow.up.circle --state busy
toque set deploy "live" --icon checkmark.circle.fill --color "#3CCB7F" --state done --expires 60

# Say something (the Palco mascot says it in a speech bubble)
toque toast "Coffee time"

# Switch theme from a script or a Shortcut
open -g "toque://theme?use=midnight"
```

`toque` lives in `~/Library/Application Support/Toque/bin/`; add it to your `PATH` or call it by its full
path.

**Claude Code:** add `{"type": "claudeCode"}` to your bar and choose **Claude Code → Install Hooks in
Claude Code…** in the menu. It only reports status: Toque never answers or approves anything for Claude.
**Ask Claude** buttons use the [Claude Code CLI](https://docs.claude.com/en/docs/claude-code) you already
have, with no tools and no saved session, so there is no API key to manage. Details in
[docs/integrations.md](docs/integrations.md).

## Documentation

| | |
| --- | --- |
| [Themes](docs/themes.md) · [Gallery](docs/gallery.md) | every theme key, fonts, motion, sharing a theme |
| [Integrations](docs/integrations.md) | channels, `toque`, `toque://`, Claude Code, Ask Claude, JSON, Shortcuts, the bar on screen |
| [Widgets](docs/widgets.md) | every item type, parameter and action |
| [FAQ](docs/faq.md) | permissions, MTMR, no Touch Bar, troubleshooting |
| [Architecture](docs/ARCHITECTURE.md) | how the code is laid out and where to change what |
| [Releasing](docs/releasing.md) | how a release is built and published (unsigned), and signing for forks |

## Contributing

Show the bar you made in [Show and tell](https://github.com/jotage0410/toque/discussions/categories/show-and-tell)
and ask in [Q&A](https://github.com/jotage0410/toque/discussions/categories/q-a). Bug reports, themes and
widgets are welcome: see [CONTRIBUTING.md](CONTRIBUTING.md) and the [roadmap](ROADMAP.md). A new theme is a single JSON file and a capture; the
[theme submission](.github/ISSUE_TEMPLATE/theme_submission.yml) form takes it from there. Please read the
[Code of Conduct](CODE_OF_CONDUCT.md), and report security problems privately as described in
[SECURITY.md](SECURITY.md). How decisions are made: [GOVERNANCE.md](GOVERNANCE.md).

## Credits

Toque is a fork of [MTMR — My TouchBar My Rules](https://github.com/Toxblh/MTMR) by Anton Palgunov and its
contributors. Thank you for years of work on the best open Touch Bar app. Third-party notices are in
[NOTICE.md](NOTICE.md).

## License

[MIT](LICENSE), free and open source, with no paid tier. See [NOTICE.md](NOTICE.md) for the upstream project and
third-party parts.
