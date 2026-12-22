# Architecture

A map of the code as it is today, for people about to change it. Toque started from MTMR 0.29.1, so most
of the structure is MTMR's; themes, integrations and the support folder are Toque's. Where the code is
heading is at the end and in the [roadmap](../ROADMAP.md).

## The big picture

```
items.json ──► ItemsParsing ──► TouchBarController ──► widgets (NSTouchBarItem) ──► BasicView ──► Touch Bar
                (decode)         (load, theme, create,     │                         (left · centre · right)   (private
                                  actions, present)        └─ ItemStyle + Theme                                  API)
themes/*.json ──► ThemeLibrary ──► Theme ─────────────────────┘
channels/*.json, toque CLI, toque:// ──► Integrations / Channels ──► live widgets
Customizer (SwiftUI) ──► PresetDocument ──► writes items.json ──► file watcher ──► reload
```

One process, AppKit, no sandbox. `LSUIElement` keeps it out of the Dock; the status menu is the only
window besides the Customizer. Everything runs on the main thread except scripts, network calls and
CoreAudio callbacks.

## Folders

| Path | What is there |
| --- | --- |
| `Toque/` | the app target (Swift, a little Objective-C and C in `CBridge/`) |
| `Toque/Widgets/` | one file per widget or widget family |
| `Toque/Customizer/` | the visual editor (SwiftUI with AppKit bridges) |
| `Toque/ScreenBar/` | the bar on screen: a non-activating panel that hosts the real bar views, mouse to touch routing, the ⌃⌥⌘T hot key |
| `Toque/CBridge/` | private API headers, key and media events, ANSI colours, the old login item helper |
| `ToqueTests/` | unit tests, hosted in the app (scheme `UnitTests`) |
| `Resources/Icons/` | the outline icon set (SVG sources and the script that builds the asset catalog) |
| `examples/` | presets, themes and scripts for people to copy |
| `docs/` | user documentation, the theme schema, upstream design notes in `history/` |
| `scripts/`, `build.sh` | local builds and the release pipeline ([releasing.md](releasing.md)) |

## The main pieces

| File | Lines | Role |
| --- | --- | --- |
| `AppDelegate.swift` | ~310 | launch sequence, status menu, Sparkle gate (`hasUpdateFeed`), watcher on `items.json`, `toque://` entry point |
| `TouchBarController.swift` | ~1,450 | the runtime: loads the preset, creates every item, wires actions, applies styles, presents the bar; also defines `Theme`, `ItemStyle` and `TouchBarMotion` |
| `ItemsParsing.swift` | ~940 | the `items.json` format: `BarItemDefinition`, the `ItemType` enum, aliases such as `escape` or `brightnessUp` (`SupportedTypesHolder`), actions, general parameters, image sources |
| `ThemeLibrary.swift` | ~490 | theme files: factory themes, the user's `themes/`, the menu override, fonts (`ThemeFont`), `ThemeWatcher`, the Theme menu |
| `CustomButtonTouchBarItem.swift` | ~730 | the button every button-shaped widget inherits: drawing (system bezel, layer ring, Palco ink), tap, double tap, long press, haptics |
| `CustomSlider.swift` | ~430 | slider cells: system, Elástica and Palco drawing |
| `BasicView.swift`, `ScrollViewItem.swift`, `TouchBarVisibility.swift` | | the bar's layout: left stack, scrolling centre, right stack; multi-finger gestures; showing and hiding items at run time |
| `Widgets/IntegrationBarItems.swift` | ~640 | `Channels`, `LiveButtonTouchBarItem`, `ChannelBarItem`, `ClaudeCodeBarItem`, `AskClaude`, `HTTPJSONBarItem`, and `Integrations.handle` for `toque://` |
| `Widgets/IntegrationScripts.swift` | | the `toque` command line tool (a JavaScript for Automation script written to `bin/`), Claude Code hook settings, `SupportFolder.importFromMTMR` |
| `Widgets/PalcoBarItem.swift` | ~1,300 | the Palco stage: mascot, wordmark, reactions to volume, brightness and touches |
| `Widgets/VolumeViewController.swift` | ~590 | volume slider, `SystemVolume` (CoreAudio), the Elástica volume cord |
| `Widgets/GroupBarItem.swift` | ~280 | groups (a button that swaps the bar's items for its own) |
| `Customizer/` | ~6,400 | `CustomizerWindowController`, `CustomizerView`, `ItemPaletteView`, `ItemInspectorView`, `ItemCatalog`, `JSONValue` (lossless, ordered JSON), `PresetDocument` (validate, then write in place), live preview views |
| `TouchBarRuntime.swift` | ~600 | geometry and drop logic for the preview, and `RunningTouchBar`, the seam between the Customizer and the runtime |
| `SupportNSTouchBar.swift`, `CBridge/TouchBarPrivateApi*.h` | | private presentation calls: system-modal bar, Control Strip button |
| `HapticFeedback.swift`, `KeyPress.swift`, `CBridge/TouchBarSupport.m` | | haptic actuator, key presses and combinations, media and brightness keys |
| `IconLibrary.swift` | | bundled icons, tinted for the bar |
| `Localization.swift`, `*.lproj` | | `L10n`: English, Brazilian Portuguese and Simplified Chinese, language switch at run time |
| `AppSettings.swift` | | settings in `UserDefaults` (`io.github.jotage0410.toque.*`) |

## Launch

`AppDelegate.applicationDidFinishLaunching`, in order:

1. Under XCTest it stops here: the app only hosts the test bundle.
2. `SupportFolder.importFromMTMR()` copies the MTMR setup on the very first launch.
3. `L10n.configure()`; Sparkle starts only if `Info.plist` has `SUFeedURL` and `SUPublicEDKey`.
4. Asks for Accessibility; starts the Focus observer.
5. The first touch of `TouchBarController.shared` runs its `init`, which reads `items.json` and builds the
   whole bar; then the Control Strip button is installed.
6. Status menu; a file watcher on `items.json` schedules reloads.
7. `Channels.shared.start()` polls `channels/` once a second; `IntegrationScripts.install()` writes the
   `toque` tool and claims the `toque://` scheme.
8. `ThemeLibrary.installExamples()` writes the factory themes and the schema to `themes/examples/`;
   `ThemeWatcher` reloads the bar when the theme file in use is saved.

## How an item is born

Take `{ "type": "channel", "id": "deploy", "align": "right", "width": 120 }` in `items.json`.

1. **Read.** `TouchBarController.reloadPreset(path:)` reads the file. `Data.barItemDefinitions()` parses
   it leniently (comments and trailing commas are fine) and decodes an array of `BarItemDefinition`.
   A file that does not decode becomes a single button with the reason (`BarItemDefinition.problem`).
2. **Decode.** `BarItemDefinition.init(from:)` looks the `type` up in `SupportedTypesHolder` (aliases that
   expand to a full definition, such as `escape`) or in `ItemType.ItemTypeRaw`, and decodes the type's own
   keys into an `ItemType` case, here `.channel(id:placeholder:)`. Shared keys (`width`, `align`,
   `bordered`, `background`, `image`, `matchAppId`, theme colours, `role`) go into
   `additionalParameters`; actions into `actions`, `legacyAction` and `legacyLongAction`.
3. **Load.** `createAndUpdatePreset` → `loadItemDefinitions` builds the `Theme` from the preset's
   `theme` item (which may point at a theme file with `use`), sets the motion switches, and gives every
   other item an identifier (type prefix + time + UUID) in the left, centre or right list.
4. **Create.** `prepareTouchBar` → `createItems` skips items whose `matchAppId` does not match the
   frontmost app, reuses items that already exist, and calls `createItem(forIdentifier:definition:)`.
   Its `switch` makes the widget object (`ChannelBarItem`), then wires the actions (`action(forItem:)`,
   `longAction(forItem:)`, `closure(for:)`), applies width and image, and finally
   `ItemStyle(definition:theme:).apply(to:)` paints it with the item's colours over the theme's.
5. **Lay out.** `BasicView` puts the left items, a `ScrollViewItem` with the centre items (or a single
   wide item such as the volume cord or the Palco stage) and the right items into one
   `NSCustomTouchBarItem`.
6. **Show.** The `NSTouchBar` is presented with the private `presentSystemModalTouchBar`, over every app.
   Tapping the Control Strip button shows it again after it is minimised.

Every save of `items.json` repeats steps 1 to 6 (coalesced over 150 ms, and postponed while a modal window
is open). Identifiers are new each time, so every widget is recreated.

## Where to change what

| I want to… | Look at |
| --- | --- |
| add a widget | a new file in `Toque/Widgets/`; a case in `ItemType` and `ItemTypeRaw` plus its decoding (`ItemsParsing.swift`); an `identifierBase` prefix and a `case` in `createItem` (`TouchBarController.swift`); an entry in `Customizer/ItemCatalog.swift`; docs in `docs/widgets.md` or `docs/integrations.md`. Subclass `LiveButtonTouchBarItem` to get title, icon, colours and states for free |
| add an alias for a key or a system action | `SupportedTypesHolder` in `ItemsParsing.swift` |
| add an action type | `Action` (its `Value` cases and `ActionTypeRaw`) in `ItemsParsing.swift`, `closure(for:)` in `TouchBarController.swift` |
| add a theme key | `Theme` and `ItemStyle` (`TouchBarController.swift`), parsing in `ThemeLibrary.swift`, `docs/theme.schema.json`, `docs/themes.md` |
| add a factory theme | the `factory` themes in `ThemeLibrary.swift` (and `factoryOrder`) |
| change how buttons or sliders look or move | `CustomButtonTouchBarItem.swift`, `CustomSlider.swift`, `TouchBarMotion` |
| add a `toque://` command or a `toque` subcommand | `Integrations.handle` (`IntegrationBarItems.swift`), `cliSource` (`IntegrationScripts.swift`), `docs/integrations.md` |
| change the bar on screen | `Toque/ScreenBar/` (`ScreenBar.swift` decides the single output, `ScreenBarPanel.swift` routes clicks to the touch recognizers); run with `-ToqueSimulateNoTouchBar YES` to try it on a Mac that has a Touch Bar |
| add a menu item or a setting | `AppDelegate.createMenu`, `AppSettings.swift` |
| change the editor | `Toque/Customizer/`; the catalog of types and fields is `ItemCatalog.swift` |
| touch a private API | `CBridge/TouchBarPrivateApi.h`, `SupportNSTouchBar.swift`, the widget's own `dlopen` code; check it on the oldest and newest macOS you can |
| add user-facing text | `NSLocalizedString(…, bundle: L10n.bundle, …)` and `*.lproj/Localizable.strings` (a test fails without the bundle argument) |

## Rules learned the hard way

- **Never read `TouchBarController.shared` while items are being created.** The controller builds the bar
  inside its own `init`; a widget that reads `shared` there re-enters the initialiser and the app hangs or
  crashes. Use `Theme.current` and pass what you need in.
- **Do not recreate items on app switches** and do not leak them: 116 slider controllers piled up in an
  hour and a half once (`docs/history/upstream-decisions/2026-11-09-slider-smoothness.md`).
- `NSClickGestureRecognizer` does not see direct touches: use the recognisers in
  `CustomButtonTouchBarItem.swift`.
- Pre-tint template icons; `contentTintColor` is ignored on the Touch Bar.
- AppleScript aimed at an app that is not installed opens a "Where is…?" dialog: check with `pgrep` and
  address the app inside `run script`.
- Brightness on Apple silicon only works through DisplayServices; the built-in display comes from
  `CGDisplayIsBuiltin`. The haptic actuator ID is discovered in the IORegistry, not hard-coded.
- Keep the centre scroll view transparent, or the theme's background disappears behind it.
- Animation that never stops costs battery: stop timers when the bar is hidden.

## Private APIs

Toque cannot exist without them: a system-wide bar is not possible with public API. All are outside the
App Store rules but compatible with Developer ID signing and notarization.

| Use | API | How it is linked today |
| --- | --- | --- |
| Show the bar over every app | `+[NSTouchBar presentSystemModalTouchBar:…]`, `minimize…`, `dismiss…` | Objective-C category, called directly |
| Control Strip button | `+[NSTouchBarItem addSystemTrayItem:]`, `DFRElementSetControlStripPresenceForIdentifier`, `DFRSystemModalShowsCloseBoxWhenFrontMost` | DFRFoundation, linked |
| Haptics | `MTActuator*` (MultitouchSupport) | linked |
| Brightness | DisplayServices, CoreDisplay (Intel) | `dlopen` / linked |
| Night Shift | `CBBlueLightClient` (CoreBrightness) | linked class |
| Keyboard backlight, Sidecar, Focus | CoreBrightness, SidecarCore, SkyLight hot keys | resolved at run time |

A symbol that is linked and later removed by Apple stops the whole app from launching, which is why the
roadmap moves every one of them to run-time lookup with a clear "not available on this macOS" state.

## Tests

`ToqueTests/` has about 190 tests, hosted in the app (the app returns early from launch under XCTest).
Most cover the newer code: `PresetDocument`, `JSONValue`, localisation, the volume ejector, Bluetooth
battery, icons and the preview. The runtime, groups, themes and motion have no tests yet. Run them with
`./build.sh test`; CI runs them on every pull request.

## Where it is going

The current structure has known limits: `TouchBarController` does almost everything and is a singleton
that builds the bar in its initialiser; adding a widget touches five places; themes are global switches
read across six files; every save recreates every widget. The plan, done in steps with the app working
the whole time:

- **Config**: a versioned v2 format with stable ids, zones and one action format, with an importer for
  today's files.
- **BarRuntime**: no singleton, items diffed by id, groups as navigation, visibility-aware widgets.
- **ThemeKit**: themes as data (tokens, components, motion specs) with no `if palco` in the components.
- **Widgets**: one file per widget, described by a descriptor that also feeds the editor and the schema.
- **TouchBarHost** and **SystemBridges**: every private API behind one module, resolved at run time.

See [ROADMAP.md](../ROADMAP.md) for the order.
