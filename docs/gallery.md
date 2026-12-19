# Theme gallery

Twenty themes, each one a real Touch Bar capture: the same preset every time, only the theme changes.
Seven are built into the app; the rest are files in [`examples/themes`](../examples/themes) that you copy
once. Every font is one that ships with macOS, so there is nothing to install.

![Toque switching themes on a real Touch Bar, then the Palco mascot announcing a passing build](images/hero.gif)

## Using a theme

Built-in themes work right away. For the others, copy the files to your themes folder first:

```bash
cp examples/themes/*.json ~/Library/Application\ Support/Toque/themes/
```

Then pick one in the menu bar (**Theme → Halftone**), or from anywhere:

```bash
toque theme halftone                      # the toque command
open -g "toque://theme?use=halftone"      # Shortcuts, Raycast, a bookmark
toque theme preset                        # back to the theme written in items.json
```

To make a preset carry its theme, put `{ "type": "theme", "use": "halftone" }` in `items.json`. Every key is
explained in [themes.md](themes.md).

## The themes

### Halftone

![Halftone](images/themes/halftone.png)

Two-ink print: fluorescent pink and blue on paper, over a halftone dot screen.

Futura · `toque theme halftone` · [halftone.json](../examples/themes/halftone.json)

### Velvet

![Velvet](images/themes/velvet.png)

Opera house: burgundy velvet, gold piping and Bodoni titles.

Bodoni 72 · `toque theme velvet` · [velvet.json](../examples/themes/velvet.json)

### Blueprint

![Blueprint](images/themes/blueprint.png)

Drafting table: white linework on cyanotype blue, over a fine grid.

Avenir Next Condensed · `toque theme blueprint` · [blueprint.json](../examples/themes/blueprint.json)

### Poster

![Poster](images/themes/poster.png)

Loud and flat: lemon yellow, white cards, thick black outlines and condensed heavy type.

Futura · `toque theme poster` · [poster.json](../examples/themes/poster.json)

### Palco

![Palco](images/themes/palco.png)

Squared paper, a marker highlight under the finger, mango stamps and a mascot living in the middle (add
`{"type": "palco"}` to see the mascot walk the bar).

![Palco with the palco item: the name, the mascot walking the bar and riding the sliders](images/palco.png)

Built in · Palco motion · `toque theme palco`

### Cassette

![Cassette](images/themes/cassette.png)

A 1978 tape deck: walnut, cream labels set on a typewriter, an orange needle.

American Typewriter · `toque theme cassette` · [cassette.json](../examples/themes/cassette.json)

### Mainframe

![Mainframe](images/themes/mainframe.png)

Green phosphor on black glass: monospaced, square, with faint scanlines.

Menlo · `toque theme mainframe` · [mainframe.json](../examples/themes/mainframe.json)

### Sunset

![Sunset](images/themes/sunset.png)

Warm violet with a coral outline and soft dots.

Avenir Next · Elástica motion · `toque theme sunset` · [sunset.json](../examples/themes/sunset.json)

### Neon

![Neon](images/themes/neon.png)

Black bar, hot pink outlines and jelly motion.

Built in · Elástica motion · `toque theme neon`

### Porcelain

![Porcelain](images/themes/porcelain.png)

Bright and quiet: white tiles on warm grey, hairline edges and a single blue.

Avenir Next · `toque theme porcelain` · [porcelain.json](../examples/themes/porcelain.json)

### Lilac

![Lilac](images/themes/lilac.png)

Soft lavender: white pebbles on a pale violet bar, round and gentle.

Avenir Next · `toque theme lilac` · [lilac.json](../examples/themes/lilac.json)

### Terracotta

![Terracotta](images/themes/terracotta.png)

Sun-baked clay: terracotta tiles on a sand bar, olive sliders, Optima lettering.

Optima · `toque theme terracotta` · [terracotta.json](../examples/themes/terracotta.json)

### Broadsheet

![Broadsheet](images/themes/broadsheet.png)

Newsprint: black serif ink on cream paper, square rules and one red mark.

Charter · `toque theme broadsheet` · [broadsheet.json](../examples/themes/broadsheet.json)

### Midnight

![Midnight](images/themes/midnight.png)

Deep blue glass with a thin outline and a cyan highlight.

Built in · `toque theme midnight`

### Elástica

![Elástica](images/themes/elastica.png)

Jelly buttons: they squash under the finger, a ripple runs through the neighbours, groups drop in and bounce.

Built in · Elástica motion · `toque theme elastica`

### Palco Night

![Palco Night](images/themes/palco-night.png)

Palco after dark: ink paper, light lines, the same marker and mascot.

Built in · Palco motion · `toque theme palco-night`

### Graphite

![Graphite](images/themes/graphite.png)

Pure greyscale: hollow outlines on charcoal, silver icons, not a drop of colour.

DIN Alternate · Elástica motion · `toque theme graphite` · [graphite.json](../examples/themes/graphite.json)

### Beacon

![Beacon](images/themes/beacon.png)

High contrast for any light: white on true black, thick outlines and a yellow you cannot miss. Text and
icons are at 21:1, the sliders at 14:1.

Avenir Next · `toque theme beacon` · [beacon.json](../examples/themes/beacon.json)

### Paper

![Paper](images/themes/paper.png)

Plain light paper with dark ink and the Palco highlight; the mascot only rides the sliders unless you add the `palco` item.

Built in · Palco motion · `toque theme paper`

### Classic

![Classic](images/themes/classic.png)

The system look: dark bar, rounded grey buttons, no motion.

Built in · `toque theme classic`

## Adding your theme

Open a pull request with your file in [`examples/themes`](../examples/themes) and a capture in
`docs/images/themes/`, taken with the preset below so it sits well next to the others. Keep `name`, a
one-line `description` and your `author` in the file, and use a font that ships with macOS (or say where
to get it and under which licence).

<details>
<summary>The gallery preset and how the captures are made</summary>

```json
[
  { "type": "theme", "use": "midnight" },
  { "type": "escape", "align": "left", "width": 64 },
  { "type": "channel", "id": "build", "title": "build", "align": "left", "width": 196 },
  { "type": "claudeCode", "align": "left", "width": 176 },
  { "type": "staticButton", "title": "", "align": "right", "width": 56, "image": { "systemName": "magnifyingglass" } },
  { "type": "staticButton", "title": "", "align": "right", "width": 56, "image": { "systemName": "moon.fill" } },
  { "type": "play", "align": "right", "width": 56, "image": { "systemName": "playpause.fill" } },
  { "type": "brightness", "align": "right", "width": 132, "image": { "systemName": "sun.max.fill" } },
  { "type": "volume", "align": "right", "width": 132, "image": { "systemName": "speaker.wave.2.fill" } }
]
```

```bash
toque set build "build · passing" --icon checkmark.circle.fill
toque theme yourtheme && sleep 3
screencapture -b -x docs/images/themes/yourtheme.png    # -b captures the Touch Bar: 2008 × 60
```

</details>
