# Contributing to Toque

Thanks for helping. Themes, widgets, bug reports and docs are all welcome.

## Before you start

- For a bug, open an issue with your macOS version, your Mac model and the smallest `items.json` that shows
  it (remove anything personal). A Touch Bar capture helps a lot: `screencapture -b bar.png`.
- For a new widget or a large change, open an issue first so we can agree on the shape.
- Small fixes can go straight to a pull request.

## Building

You need Xcode 27 (CI pins 27.3). A Mac with a Touch Bar is best for trying changes; `./build.sh` wraps the
common commands (debug, run, test, release, dmg).

```bash
xcodebuild -project Toque.xcodeproj -scheme Toque -configuration Debug -derivedDataPath build build
xcodebuild test -project Toque.xcodeproj -scheme UnitTests
```

Keep derived data outside cloud-synced folders. To run your build next to an installed Toque, quit the
installed one first: two apps cannot own the Touch Bar at once.

No Touch Bar? Your build shows the bar on screen. Launch arguments that help while developing:

| Argument | What it does |
| --- | --- |
| `-ToqueSimulateNoTouchBar YES` | acts as a Mac without a Touch Bar: the bar on screen only, settings kept in memory |
| `-ToqueWelcomeOnly YES` | opens just the welcome window, changes nothing, quits when closed |
| `-ToqueWelcomeStep 1…3` | starts the welcome window at a given step |
| `-ToqueStillEffects YES` | RGB effects hold their still frame, as with Reduce Motion |

## Adding a widget

1. Add the case to `ItemType` and `ItemTypeRaw` in `Toque/ItemsParsing.swift` and decode its parameters.
2. Give it an identifier prefix in `identifierBase` and create it in `createItem`
   (`Toque/TouchBarController.swift`).
3. Put the item in `Toque/Widgets/`. Subclass `CustomButtonTouchBarItem` for anything button-shaped, or
   `LiveButtonTouchBarItem` to get title, icon, colours and states for free.
4. Never read `TouchBarController.shared` while items are being created; use `Theme.current`.
5. Document it in `docs/widgets.md` or `docs/integrations.md`, and add an example to `examples/presets`.

## Adding an app's bar

Toque draws its own bar for Chrome, Safari, Finder, Mail, Notes, Calendar, Reminders, Photos, VS Code, Obsidian, Zoom, Teams, Keynote, Numbers and Music. Another app is one entry in
`AppBars.all` (`Toque/Widgets/AppBarItems.swift`): a name, the bundle identifiers it matches and its buttons.

1. Take every shortcut from the app's own help or its maker's shortcut page, and link the page in the pull
   request. Leave out a button whose shortcut you cannot confirm there.
2. Press keys by the character they type, `KeyLayout.press("[", ["command"])`, never by a US key code: the
   same button then works on Brazilian, French or German keyboards. A key that types no character goes by
   its code (`GenericKeyCombo(keyCode: 96, modifiers: [])` for F5).
3. A new icon is a 24 × 24 SVG with a 1.75 stroke in `Resources/Icons/`, listed in `manifest.json` and in
   `IconLibrary`; then run `python3 -I Resources/Icons/build-assets.py`.
4. Add the bundle identifier to `testChromeSafariAndFinderHaveABarOfToques`
   (`ToqueTests/TouchBarVisibilityTests.swift`) and the bar to *Bars for apps* in `docs/widgets.md`.
5. Look at it on the bar, whatever app is in front, and attach the picture:
   `open -g "toque://app?name=<name>&seconds=8"; sleep 1.5; screencapture -b -x bar.png`.

Wanted: Xcode, Preview (rotate and markup have no shortcut in Apple's help), Pages, Discord (its
shortcut page could not be checked), Slack, and the tabs of Arc or Firefox. The [app bar](https://github.com/jotage0410/toque/issues/new?template=app_bar.yml) form
collects requests.

## Adding a theme

Put the JSON in `examples/themes/` with `name`, `description` and `author`. Use only fonts that ship with
macOS or that you can share under their licence, and attach a capture of the bar in the pull request.

## Pull requests

- One subject per pull request; keep unrelated clean-ups out.
- Run the tests and try the change on a real Touch Bar when you can; say what you tested.
- Never commit secrets, tokens or personal presets. Integrations read keys from the user's own files or
  scripts, never from `items.json`.
- By contributing you agree that your work is released under the [MIT License](LICENSE).
