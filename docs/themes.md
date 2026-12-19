# Themes

A theme is a JSON file. Toque reads it, draws the bar with it, and **redraws the moment you save** — keep
the file open in your editor and the Touch Bar beside it.

![Liquid Glass](images/themes/liquid-glass.png)
![Native](images/themes/native.png)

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
| `stampColor`, `characterColor` | colour | Palco only: stamp buttons and the body of the character |
| `material` | `solid` `native` `liquidGlass` `frosted` `outline` `flat` | what every button is made of (below) |
| `backgroundGradient`, `backgroundAngle` | colours, degrees | the bar as a gradient, replacing `background`; 90 runs top to bottom |
| `buttonGradient`, `borderGradient` | colours | button fill and outline as gradients, top to bottom |
| `highlight`, `shadow`, `buttonOpacity` | 0–1 | light line along the top edge, soft shadow, fill opacity |
| `effect` | text or object | an RGB effect (below) |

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
  and dims `.dev`. The mascot, the Toque key, reacts to the volume and brightness sliders and shouts
  `toque toast` messages.

#### Your own character

The Toque key can be swapped for any character you draw. Put a file at
`~/Library/Application Support/Toque/palco/character.json` and reload the preset: the stage and the slider
knobs draw your character with the same animations (walk, jump, spin, wave, blink, shout).

Draw in a 234 × 168 box that starts at (14, 28), with y going down and the feet on y 190. Each part is SVG
path data (`M L H V C S Q Z`, upper or lower case), an `{"ellipse": [x, y, w, h]}`, a
`{"rect": [x, y, w, h, radius]}` or a list of those. Leave a part out and it is not drawn; leave a colour out
and it comes from the theme (`textColor` for the outline, `characterColor` for the body, `stampColor` for
the shoes).

```json
{
  "parts": {
    "body": {"rect": [48, 52, 102, 94, 28]},
    "bodyShadow": {"rect": [55, 59, 102, 94, 28]},
    "eye": [{"ellipse": [79.5, 83, 13, 18]}, {"ellipse": [105.5, 83, 13, 18]}],
    "mouth": "M90 114c4 6 14 6 18 0",
    "mouthOpen": {"ellipse": [92, 107, 14, 17]},
    "backLeg": "M88 146c-1 9-2 16-3 24", "frontLeg": "M114 146c1 9 2 16 3 24",
    "arm": "M150 116c9 3 15 9 17 18",
    "sound": [{"rect": [164, 72, 18, 10, 5]}, {"rect": [170, 90, 18, 10, 5]}, {"rect": [164, 108, 18, 10, 5]}]
  },
  "colors": {"body": "#7AD3FF"}
}
```

| Part | Drawn | Moves |
| --- | --- | --- |
| `body`, `bodyShadow`, `detail` | filled with outline; shadow in the outline colour; detail as a faint line | breathes, squashes |
| `eye`, `eyeClosed`, `eyeStar` | eyes; closed when the brightness is low, stars at full brightness | blinks around `eye` |
| `mouth`, `mouthOpen` | smile; open when loud, talking or shouting | `mouthOpen` |
| `backLeg`, `frontLeg`, `backShoe`, `frontShoe` | lines; filled shoes | walk around `backLeg`, `frontLeg` |
| `arm`, `tail` | lines | `arm` waves |
| `sound` (three parts) | the sound marks, one per volume level | shout around `sound` |
| `prop`, `propShadow`, `propMouth` | an object it holds (a megaphone, a sign) | tips over on mute around `prop` |

Pivots are optional: `"pivots": {"whole": [100, 190], "frontLeg": [114, 146], "backLeg": [88, 146],
"arm": [150, 116], "prop": [150, 95], "eye": [99, 92], "mouthOpen": [99, 116], "sound": [164, 95]}`.
Colours: `outline`, `face` (eyes and mouth; by default the outline when you set one, otherwise dark on a light
body and light on a dark one), `body`, `shoes`, `eyeStar` and `sound` (a list of three).

The system setting **Reduce Motion** turns off the squash, ripple and spring of presses and sliders, and the
Palco mascot stops wandering and waving the name on its own (it still answers your touches). Low Power
Mode quiets the mascot the same way.

### Materials

`material` sets a whole look at once. Any key you write next to it wins over the material, and an item's
own keys win over the theme.

| Material | Looks like |
| --- | --- |
| `solid` | plain colours from `buttonBackground` and `borderColor` (the default; older themes draw as before) |
| `native` | Apple's own Touch Bar keys: graphite bezels on black |
| `liquidGlass` | clear glass: a bright line along the top, an outline that fades out below, a soft shadow |
| `frosted` | milky glass, softer and more opaque |
| `outline` | only a thin outline |
| `flat` | flat colour, no outline, light or shadow |

Glass needs something behind it: on its own, `liquidGlass` gets a deep blue gradient. On a light
`background` every drawn material switches to its light version and dark text.

```json
{
  "name": "Smoked Glass",
  "material": "liquidGlass",
  "backgroundGradient": ["#2A2A2E", "#0E0E10"],
  "highlight": 0.5,
  "cornerRadius": 9
}
```

Sliders follow the material: a glass theme gets a glass thumb on a thin track. A single item can pick
another material (`{"type": "play", "material": "outline"}`) or its own `buttonGradient`.

### Effects

`effect` lights the bar with moving colour. It is drawn by Core Animation on the GPU, so it costs the
app almost nothing, and it holds a still frame with **Reduce Motion**, in **Low Power Mode** and while the
bar is hidden.

| `type` | What you see |
| --- | --- |
| `spectrum` | the rainbow slides slowly along |
| `breathing` | the colours light up and go out, one at a time |
| `wave` | bands of colour run left to right |
| `aurora` | soft clouds of colour drift and blend |
| `chase` | a beam runs round the outlines, like an LED strip |
| `starlight` | small points twinkle in random places |
| `ripple` | still until you touch it, then a wave of colour leaves your finger |
| `reactive` | the button you touch lights up and fades |

| Key | Default | |
| --- | --- | --- |
| `colors` | the rainbow | one colour or many |
| `speed` | 1 | 0.25 (slow) to 4 |
| `intensity` | 0.7 | 0 to 1 |
| `target` | `background` | `background` (behind the buttons), `buttons` (their fill), `borders` (their outline), `text` (titles and icons) |

```json
{
  "material": "outline",
  "background": "#000000",
  "effect": { "type": "chase", "colors": ["#00E5FF", "#7A5CFF"], "speed": 1.5, "target": "borders" }
}
```

A plain name works too: `"effect": "aurora"`. On an item, `effect` applies to that item alone, and
`"effect": "none"` keeps the theme's effect off it.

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
