# Theme gallery

Thirty-four themes in six families. Every picture is a real Touch Bar capture of the same bar, so only the
theme changes. Fourteen themes are built into the app; the other twenty are files in
[`examples/themes`](../examples/themes) that you copy once. Every font ships with macOS, so there is
nothing to install.

![Toque switching themes on a real Touch Bar, then the Palco mascot announcing a passing build](images/hero.gif)

Looking for whole bars (buttons and a theme together) for coding, design, music or meetings? See the
[ready-made bars](templates.md).

## Using a theme

Built-in themes work right away. For the others, copy the files to your themes folder first:

```bash
cp examples/themes/*.json ~/Library/Application\ Support/Toque/themes/
```

Then pick one in the menu bar (**Theme → Graphite**), or from anywhere:

```bash
toque theme graphite                      # the toque command
open -g "toque://theme?use=graphite"      # Shortcuts, Raycast, a bookmark
toque theme preset                        # back to the theme written in items.json
```

To make a preset carry its theme, put `{ "type": "theme", "use": "graphite" }` in `items.json`. Every key is
explained in [themes.md](themes.md).

The glass and RGB themes use `material`, gradients and `effect`. A Toque without those keys ignores them and
draws the theme's plain colours, so every file here still looks finished on it.

## Premium

Materials, not decoration: glass, graphite, porcelain, aluminium and fine paper.

### Liquid Glass

![Liquid Glass](images/themes/liquid-glass.png)

Clear glass keys over a deep blue gradient: a light line along the top edge, an outline that fades out
towards the bottom, a soft shadow.

Built in · `toque theme liquid-glass`

### Liquid Glass Light

![Liquid Glass Light](images/themes/liquid-glass-light.png)

The same glass on a pale silver bar, with dark ink.

Built in · `toque theme liquid-glass-light`

### Frost

![Frost](images/themes/frost.png)

Milky frosted keys on graphite, softer and more opaque than glass, with a faint light line.

Built in · `toque theme frost`

### Dusk

![Dusk](images/themes/dusk.png)

Liquid Glass over a violet dusk that fades into night across the bar.

Liquid Glass material · `toque theme dusk` · [dusk.json](../examples/themes/dusk.json)

### Graphite

![Graphite](images/themes/graphite.png)

Graphite keys on near-black with a hairline edge: dark, crisp, not a drop of colour.

`toque theme graphite` · [graphite.json](../examples/themes/graphite.json)

### Porcelain

![Porcelain](images/themes/porcelain.png)

Bright and quiet: white tiles on warm grey, hairline edges and a single blue.

`toque theme porcelain` · [porcelain.json](../examples/themes/porcelain.json)

### Aluminium

![Aluminium](images/themes/aluminium.png)

Bead-blasted silver: pale keys on an aluminium bar and dark ink, like a Magic Keyboard.

`toque theme aluminium` · [aluminium.json](../examples/themes/aluminium.json)

### Vellum

![Vellum](images/themes/vellum.png)

Fine paper: ivory cards on cream stock, warm black ink set in New York.

New York · `toque theme vellum` · [vellum.json](../examples/themes/vellum.json)

## Close to the original

Apple's own Touch Bar, and three ways to take it further.

### Native

![Native](images/themes/native.png)

As close to Apple's own Touch Bar as it gets: the system's graphite keys on black, white symbols and text,
no outline, no pattern, no motion.

Built in · `toque theme native`

### Classic

![Classic](images/themes/classic.png)

The system look: dark bar, rounded grey buttons, no motion.

Built in · `toque theme classic`

### Native Night

![Native Night](images/themes/native-night.png)

Apple's bar for a dark room: the same keys and glyphs, turned down until they stop glowing.

`toque theme native-night` · [native-night.json](../examples/themes/native-night.json)

### Capsule

![Capsule](images/themes/capsule.png)

Apple's graphite keys rounded into capsules and set in SF Pro Rounded, the way iPhone draws its controls.

SF Pro Rounded · `toque theme capsule` · [capsule.json](../examples/themes/capsule.json)

### Native Glass

![Native Glass](images/themes/native-glass.png)

Apple's black bar with Liquid Glass keys: clear, lit along the top edge, nothing added.

Liquid Glass material · `toque theme native-glass` · [native-glass.json](../examples/themes/native-glass.json)

## Minimal

Less on the bar: no keys, one hairline, or contrast and nothing else.

### Minimal

![Minimal](images/themes/minimal.png)

No keys and no outlines: thin white symbols and light text on black, nothing else.

Built in · `toque theme minimal`

### Minimal Light

![Minimal Light](images/themes/minimal-light.png)

Minimal for a bright room: no keys and no outlines, thin black symbols and text on white.

`toque theme minimal-light` · [minimal-light.json](../examples/themes/minimal-light.json)

### Hairline

![Hairline](images/themes/hairline.png)

A single hairline around each key, white on black, and nothing else.

`toque theme hairline` · [hairline.json](../examples/themes/hairline.json)

### Beacon

![Beacon](images/themes/beacon.png)

High contrast for any light: white on true black, firm outlines and a yellow you cannot miss. Text and
icons are at 21:1.

`toque theme beacon` · [beacon.json](../examples/themes/beacon.json)

## Colour

One strong colour each, kept sober: a single hue for the keys, light type, one accent on the sliders.

### Klein

![Klein](images/themes/klein.png)

One saturated ultramarine and white type, nothing else.

`toque theme klein` · [klein.json](../examples/themes/klein.json)

### Oxide

![Oxide](images/themes/oxide.png)

Iron oxide: rust-brown keys on burnt umber, cream type and one copper accent on the sliders.

`toque theme oxide` · [oxide.json](../examples/themes/oxide.json)

### Petrol

![Petrol](images/themes/petrol.png)

Deep petrol teal, pale mint type and a clear aqua on the sliders.

`toque theme petrol` · [petrol.json](../examples/themes/petrol.json)

### Midnight

![Midnight](images/themes/midnight.png)

Deep blue glass with a thin outline and a cyan highlight.

Built in · `toque theme midnight`

## RGB and motion

Light that moves. The effects are drawn on the GPU, stop when the bar is hidden, and hold still with
**Reduce Motion** or in Low Power Mode. Each theme below shows one effect; `effect` in
[themes.md](themes.md) lists them all and how to recolour them. The pictures below are stills; here are three
of them moving:

![RGB: rainbow light sliding round the outlines](images/effects/rgb.gif)

![Aurora: soft clouds of colour drifting behind glass keys](images/effects/aurora.gif)

![LED Strip: a beam running round each key](images/effects/led-strip.gif)

### RGB

![RGB](images/themes/rgb.png)

Black keys outlined in moving rainbow light, like a gaming keyboard.

Built in · Spectrum effect · `toque theme rgb`

### Aurora

![Aurora](images/themes/aurora.png)

Northern lights drifting slowly behind clear glass keys.

Built in · Aurora effect · `toque theme aurora`

### Synthwave

![Synthwave](images/themes/synthwave.png)

Neon dusk: smoked violet keys with pink edges, and magenta, orange and cyan bands rolling slowly behind them.

Wave effect · `toque theme synthwave` · [synthwave.json](../examples/themes/synthwave.json)

### LED Strip

![LED Strip](images/themes/led-strip.png)

Hollow keys with a beam of light running round each one, like LED tape behind a desk.

Chase effect · `toque theme led-strip` · [led-strip.json](../examples/themes/led-strip.json)

### Starlight

![Starlight](images/themes/starlight.png)

A clear night: pinpoints of light come and go behind navy keys.

Starlight effect · `toque theme starlight` · [starlight.json](../examples/themes/starlight.json)

### Pulse

![Pulse](images/themes/pulse.png)

One blue breathing slowly in the outlines, like a sleep light.

Breathing effect · `toque theme pulse` · [pulse.json](../examples/themes/pulse.json)

### Keystrike

![Keystrike](images/themes/keystrike.png)

Every key you touch lights up in the next colour of the spectrum, then fades out. The picture shows it at
rest.

Reactive effect · `toque theme keystrike` · [keystrike.json](../examples/themes/keystrike.json)

### Ripple

![Ripple](images/themes/ripple.png)

Still until you touch it, then a ring of light spreads out from your finger. The picture shows it at rest.

Ripple effect · `toque theme ripple` · [ripple.json](../examples/themes/ripple.json)

### Neon

![Neon](images/themes/neon.png)

Black bar, hot pink outlines and jelly motion.

Built in · Elástica motion · `toque theme neon`

### Elástica

![Elástica](images/themes/elastica.png)

Jelly buttons: they squash under the finger, a ripple runs through the neighbours, groups drop in and bounce.

Built in · Elástica motion · `toque theme elastica`

## Palco

Squared paper, a marker highlight and a mascot that lives on the bar.

### Palco

![Palco](images/themes/palco.png)

Squared paper, a marker highlight under the finger, mango stamps and a mascot living in the middle (add
`{"type": "palco"}` to see the mascot walk the bar).

![Palco with the palco item: the name, the mascot walking the bar and riding the sliders](images/palco.png)

Built in · Palco motion · `toque theme palco`

### Palco Night

![Palco Night](images/themes/palco-night.png)

Palco after dark: ink paper, light lines, the same marker and mascot.

Built in · Palco motion · `toque theme palco-night`

### Paper

![Paper](images/themes/paper.png)

Plain light paper with dark ink and the Palco highlight; the mascot only rides the sliders unless you add the `palco` item.

Built in · Palco motion · `toque theme paper`

## Adding your theme

Open a pull request with your file in [`examples/themes`](../examples/themes) and a capture in
`docs/images/themes/`, taken with the preset below so it sits well next to the others. Keep `name`, a
one-line `description` and your `author` in the file, and use a font that ships with macOS (or say where
to get it and under which licence).

What keeps a theme looking expensive: one accent colour at most, type and icons in the same colour,
outlines thinner than 1 pt (`0.5` is a true hairline on the Touch Bar), and an opaque `buttonBackground`
when the bar has sliders.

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
