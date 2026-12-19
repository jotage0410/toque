# Toque brand

**The idea: Press.** A bar that gives way under a fingertip and springs back. The bar is the Touch Bar, the
dent is the springy press of the Elástica motion, and the ember dot is the touch, in the colour of the
highlight that lights up under your finger.

| File | Use |
| --- | --- |
| `logo.svg` | mark and wordmark, on light backgrounds |
| `logo-dark.svg` | mark and wordmark, on dark backgrounds |
| `mark.svg` | the mark alone: avatars, favicons, tight spaces |
| `app-icon.png` | the macOS app icon, 1024 px master (same as the asset catalog) |
| `social-preview.png` | 1280 × 640, GitHub social preview and link cards |
| `tools/brand.swift` | draws all of the above, the app icon sizes and the menu bar glyph |

## Colour

| Name | Hex | Use |
| --- | --- | --- |
| Ink | `#0E0F13` | wordmark and bar on light backgrounds |
| Paper | `#F6F4F0` | wordmark and bar on dark backgrounds |
| Ember | `#FF6224` | the dot, and nothing else in the logo |
| Ember light | `#FFA15C` | top of the dot in the app icon (gradients only) |
| Graphite | `#2A2C33` | top of the app icon tile |
| Night | `#101115` | bottom of the app icon tile, dark backgrounds |
| Mist | `#8C8F98` | secondary text |

One accent per layout: ember marks the touch. Everything else is ink, paper and greys.

## Type

- The wordmark is drawn, not typed: monoline strokes with round ends, as thick as the bar. Use the SVG;
  do not imitate it with a font.
- Text set next to the brand uses the system font (SF Pro, bundled with macOS) in the app, screenshots and
  images. On the web, use the system font stack with [Inter](https://rsms.me/inter/) (SIL Open Font
  License 1.1) as the open fallback.
- In running text the name is **Toque**, with a capital T. The wordmark is lowercase.

## Rules

- Keep clear space of at least one dot diameter around the logo.
- Smallest sizes: the logo 96 px wide, the mark 20 px wide. Below that, use the app icon or the menu bar
  glyph, which are drawn for small sizes.
- Do not recolour, stretch, rotate, outline or add effects to the logo, and do not paint the bar ember.
- In one colour (print, engraving), the dot may take the bar colour as long as the gap stays visible.
- The app icon stands for the app; in running text and headers use the logo.
- The menu bar and Control Strip glyph (`StatusImage` in the asset catalog) is a template image drawn for
  18 pt. Do not shrink the SVG for it.
- The Toque brand is its own: it uses nothing from the MTMR logo or from the Palco theme.

## Regenerating

```bash
swift Resources/Brand/tools/brand.swift                    # app icon sizes, menu bar glyph, logos, social preview
swift Resources/Brand/tools/brand.swift social out.png     # only the social preview
swift Resources/Brand/tools/brand.swift sheet out.png      # the three concepts side by side
```

AppKit, CoreGraphics and ImageIO only. The icon follows the macOS 11+ grid (1024 px canvas, 824 px tile with
continuous corners, drop shadow) and has optical sizes: below 256 px the bar gets gradually heavier, and from
64 px down it sits on whole pixels, so the icon still reads at 16 px. The SVGs are plain filled paths: no
fonts, strokes or filters.
