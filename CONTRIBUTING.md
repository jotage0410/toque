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

## Adding a theme

Put the JSON in `examples/themes/` with `name`, `description` and `author`. Use only fonts that ship with
macOS or that you can share under their licence, and attach a capture of the bar in the pull request.

## Pull requests

- One subject per pull request; keep unrelated clean-ups out.
- Run the tests and try the change on a real Touch Bar when you can; say what you tested.
- Never commit secrets, tokens or personal presets. Integrations read keys from the user's own files or
  scripts, never from `items.json`.
- By contributing you agree that your work is released under the [MIT License](LICENSE).
