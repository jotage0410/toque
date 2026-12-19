# Themes

A theme is a JSON file. Toque reads it, draws the bar with it, and **redraws the moment you save** — keep
the file open in your editor and the Touch Bar beside it.

![Sunset](images/sunset.png)
![Midnight](images/midnight.png)

## Where themes live

```
~/Library/Application Support/Toque/themes/
├── theme.schema.json      ← gives your editor autocompletion and checks
├── examples/              ← the built-in themes, rewritten on every launch (copy, don't edit)
└── your-theme.json        ← yours
```

Pick a theme in the menu bar: **Theme → Your Theme**. *New Theme from Current…* writes the theme you are
using to a new file and opens it. *From Preset* goes back to the theme written in `items.json`.

## Every key

All keys are optional: what you leave out comes from the system look.

| Key | Type | What it does |
| --- | --- | --- |
| `name`, `description`, `author` | text | shown in the menu |
| `background` | colour | the bar itself, also inside open groups |
| `buttonBackground` | colour | buttons that draw a background (borderless widgets stay borderless) |
| `textColor` | colour | titles |
| `iconColor` | colour | template icons: SF Symbols and bundled icons |
| `borderColor`, `borderWidth` | colour, number | outline of every button |
| `cornerRadius` | number | roundness of buttons |
| `accentColor` | colour | the highlight under the finger and the slider value |
| `trackColor`, `trackBackground` | colour | sliders: the value part and the rest |
| `pattern` | `none` `grid` `dots` `lines` | drawn behind the buttons |
| `patternColor`, `patternOpacity`, `patternSpacing` | colour, 0–1, points | the pattern's ink |
| `font` | text | a family name (`"Avenir Next"`) or a font file (see below) |
| `fontWeight` | 100–900 | weight, also for variable fonts |
| `motion` | `standard` `elastica` `palco` | how things move (below) |
| `stampColor`, `characterColor` | colour | Palco only: stamp buttons and the mascot |

Colours are `#RRGGBB` or `#RRGGBBAA` (`#FF7A5926` is orange at 15 %).

Keep `buttonBackground` opaque when the theme uses sliders: a translucent button colour also makes the
slider thumb translucent. The full gallery of themes, with captures, is in [gallery.md](gallery.md).

### Fonts

`font` takes a family installed on the Mac, or a file: an absolute path, `~/…`, a path relative to the
support folder, or just the file name if it sits in `fonts/`. `.ttf`, `.otf` and `.woff2` work, variable
fonts included (`fontWeight` sets the `wght` axis). Check the font's licence before you share a theme
that needs it.

### Motion

- `standard` — the system's own feel.
- `elastica` — presses squash like jelly, a ripple follows your finger, groups drop in with a spring,
  sliders stretch.
- `palco` — Elástica on paper, with a marker highlight and the Palco stage (the `palco` item: name and
  mascot). The name is `"toque"` unless the item says otherwise:
  `{"type": "palco", "title": "acme.dev", "highlight": "acme", "dim": ".dev"}` puts `acme` in the marker
  and dims `.dev`. The mascot reacts to the volume and brightness sliders and speaks `toque toast` messages.

The system setting **Reduce Motion** turns off the squash, ripple and spring of presses and sliders, and the
Palco mascot stops wandering and waving the name on its own (it still answers your touches). Low Power
Mode quiets the mascot the same way.

## A theme in a preset

`items.json` can carry its theme, so a preset you share looks the same everywhere. Use a file, inline keys,
or both (inline keys win):

```json
[
  { "type": "theme", "use": "midnight", "cornerRadius": 14 },
  { "type": "escape", "align": "left" }
]
```

A single item can also have its own colours (`background`, `textColor`, `iconColor`, `borderColor`) and
`"bordered": false` to drop its button look; see [widgets.md](widgets.md).

## Sharing a theme

A theme is one file: send it, put it in a gist, or open a pull request adding it to
[`examples/themes`](../examples/themes) so others find it. Keep the name, a one-line description and your
`author` in it.
