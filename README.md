# Toque

**A Touch Bar you can design.** Toque turns the Touch Bar of your MacBook Pro into a bar of your own:
themes you write in a few lines of JSON and see change the moment you save, buttons that run anything,
and live integrations — Claude Code, your CI, any script or JSON API — right under your fingers.

[Português](README.pt-BR.md) · [Themes](docs/themes.md) · [Integrations](docs/integrations.md) ·
[Widgets](docs/widgets.md) · [Changelog](CHANGELOG.md)

![The Palco theme on a real Touch Bar: the mascot walks the bar and speaks up when something happens](docs/images/palco-toast.png)

![A developer bar: Claude Code needs you, CI is green, an answer from Claude, and Ask Claude buttons](docs/images/claude-dev.png)

## What you get

- **Themes as files, live.** A theme is a JSON file in `themes/`. Change a colour, a font, a pattern or the
  motion and the bar redraws as soon as you save. Seven themes ship with the app; *Theme → New Theme from
  Current…* copies the one you use so you can start from it.
- **Motion with personality.** Springy presses and sliders (Elástica), or a mascot that walks the bar,
  reacts to volume and brightness and speaks up when something happens (Palco).
- **Claude Code on the bar.** See at a glance whether a session is thinking, using a tool, waiting for you
  or done. The bar blinks and taps your finger when Claude needs you; one tap brings its terminal forward.
- **Ask Claude from anywhere.** A button sends the selected text to Claude with your prompt ("fix the
  grammar", "translate", "explain") and puts the answer back in place.
- **Channels: anything can talk to the bar.** `toque set deploy "live" --icon checkmark.circle.fill`
  from a script, a cron job or a `toque://` link, and the bar shows it.
- **Any JSON, any shortcut.** Show a value from any API (`httpJson`) and run any Shortcuts shortcut from a
  button.
- Everything from MTMR is still here: 35+ widgets (media, battery, AirPods, weather, calendar, Pomodoro,
  network, eject, Sidecar…), gestures, groups and the visual Customizer.

| Claude is thinking | Using a tool | Needs you | Done |
| --- | --- | --- | --- |
| ![Thinking](docs/images/claude-thinking.png) | ![Using a tool](docs/images/claude-tool.png) | ![Needs you](docs/images/claude-needs-you.png) | ![Done](docs/images/claude-done.png) |

## Install

Toque is young: for now you build it yourself. Signed and notarized builds come with the first release.

```bash
git clone https://github.com/jotage0410/toque.git
cd toque
xcodebuild -project Toque.xcodeproj -scheme Toque -configuration Release \
  -derivedDataPath build CODE_SIGN_IDENTITY="-" build
open build/Build/Products/Release/Toque.app
```

Move `Toque.app` to `/Applications` and allow it in **System Settings → Privacy & Security →
Accessibility**; it needs that to send keys such as Esc and the media keys. If you used MTMR, quit it
first: Toque imports your MTMR preset, fonts and images on its first launch.

Requirements: a MacBook Pro with a Touch Bar and macOS 12 or later. Developed and tested on macOS 27 with
an M2.

## Make it yours

Everything lives in `~/Library/Application Support/Toque/`:

| File | What it is |
| --- | --- |
| `items.json` | your bar: which items, where, how wide (*Open preset* in the menu opens it) |
| `themes/*.json` | your themes; `themes/examples/` has the built-in ones to copy from |
| `channels/*.json` | values that scripts and apps put on the bar |
| `bin/toque` | the command line tool |

A whole theme can be this small:

```json
{
  "$schema": "../theme.schema.json",
  "name": "Sunset",
  "background": "#2B1B3D",
  "buttonBackground": "#FF7A5926",
  "textColor": "#FFE8D6",
  "borderColor": "#FF7A59",
  "cornerRadius": 12,
  "pattern": "dots",
  "font": "Avenir Next",
  "motion": "elastica"
}
```

![The Sunset theme on a real Touch Bar](docs/images/sunset.png)

Save it as `themes/sunset.json`, pick it in the **Theme** menu and keep editing: the bar follows every
save. All keys are in [docs/themes.md](docs/themes.md), and the schema gives your editor autocompletion.

Example bars are in [examples/presets](examples/presets): a developer bar with Claude Code and CI, a status
board, and Palco.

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

`toque` is in `~/Library/Application Support/Toque/bin/`; add that folder to your `PATH` or call it by its
full path.

Claude Code: add `{"type": "claudeCode"}` to your bar and choose **Claude Code → Install Hooks in Claude
Code…** in the menu. Ask Claude buttons need the [Claude Code CLI](https://docs.claude.com/en/docs/claude-code)
signed in (run `claude`, then `/login`). Details in [docs/integrations.md](docs/integrations.md).

## Contributing

Bug reports, themes and widgets are welcome: see [CONTRIBUTING.md](CONTRIBUTING.md). Please read the
[Code of Conduct](CODE_OF_CONDUCT.md), and report security problems privately as described in
[SECURITY.md](SECURITY.md).

## Credits

Toque is a fork of [MTMR — My TouchBar My Rules](https://github.com/Toxblh/MTMR) by Anton Palgunov and its
contributors. Thank you for years of work on the best open Touch Bar app. See [NOTICE.md](NOTICE.md).

## License

[MIT](LICENSE). The Palco mascot and the Manda Boa name and logo belong to Manda Boa; see
[NOTICE.md](NOTICE.md).
