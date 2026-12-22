# Frequently asked questions

## Getting started

### Which Macs does Toque run on?

Any Mac running macOS 12 or later. On a MacBook Pro with a Touch Bar (2016 to 2022, Intel and Apple silicon)
the bar lives there; on any other Mac it floats on screen above the Dock (⌃⌥⌘T shows and hides it).
Toque is developed and tested on macOS 27 with an M2. The minimum version will probably rise to macOS 15
(the oldest macOS that still gets security updates on every Touch Bar Mac); see the [roadmap](../ROADMAP.md).

### macOS says Toque "cannot be opened" or "cannot be verified". What do I do?

Toque is free and has no paid Apple Developer account, so its downloads are not notarized by Apple (the
release title says "unsigned") and macOS warns about them.
Move Toque to Applications and try to open it once. Then open **System Settings → Privacy & Security**,
scroll down to the message about Toque and click **Open Anyway**. On macOS 15 and later, Control-click →
Open no longer skips the warning. If you prefer Terminal:

```bash
xattr -dr com.apple.quarantine /Applications/Toque.app
```

A copy you build from source opens without any of this. More in
[releasing.md](releasing.md#how-toque-ships-free-and-unsigned).

### Why does Toque need Accessibility?

To press keys for you: Esc, the media keys, brightness, volume and any shortcut you put on a button.
macOS only lets an app send key presses with that permission. Allow it in **System Settings → Privacy &
Security → Accessibility**. With it Toque also knows when a text field has the focus (see below). Toque
does not read what you type.

### I updated and the buttons stopped pressing keys.

macOS ties Accessibility to the app's signature. Unsigned builds get a new signature with every version,
so the old permission no longer matches. Remove Toque from the Accessibility list with the minus button,
add it again and turn it on.

### Why does macOS ask whether Toque may control Music, Spotify or System Events?

Some widgets talk to other apps through AppleScript (the now-playing widget, the dark mode switch, your own
scripts). macOS asks once per app. Saying no only disables that widget.

## Moving from MTMR

### Does Toque replace MTMR?

It is a fork of [MTMR](https://github.com/Toxblh/MTMR) with its own name, folder and updates, so both can
stay installed. Only one app can own the Touch Bar at a time: quit MTMR (and take it out of your login
items) before using Toque.

### What happens to my MTMR preset?

On its first launch, if `~/Library/Application Support/Toque` does not exist yet, Toque copies your MTMR
preset (`items.json` and other JSON files), images, fonts and themes into it. MTMR's folder is never
changed, and its other subfolders are left alone. Everything that worked in MTMR keeps working.

## Using it

### Where are my settings?

In `~/Library/Application Support/Toque/`: `items.json` (your bar), `themes/` (your themes and the
built-in examples), `channels/` (values that scripts put on the bar) and `bin/toque` (the command line
tool). *Open preset* in the menu opens `items.json`; the Customizer edits it visually.

### The bar shows `items.json:` and an error (or "bad preset", up to 0.2.0).

`items.json` is not valid. Toque accepts comments and trailing commas, but a missing comma, bracket or
quote breaks it. The bar says where: *Unexpected “"” at line 8* usually means that the line before it has no
comma at the end. Fix it and save, and your bar comes back by itself. A tap on the message opens the
Customizer, which has a button to edit the file, and `toque check` in the Terminal
([the command](integrations.md#the-toque-command)) lists every mistake at once.

### A button says "unknown", or an icon, a colour or a theme does not show.

The name in `items.json` does not exist. `toque check` says which item it is and suggests the closest name.

### How do I start over?

Quit Toque, rename `~/Library/Application Support/Toque` (for example to `Toque-old`) and open Toque
again. It starts with the default bar; your old files are still in the renamed folder.

### Can I use Toque on a Mac without a Touch Bar?

Yes. Without a Touch Bar, Toque puts the bar on screen: a floating panel above the Dock with the same
items, themes and motion, where a click is a tap. ⌃⌥⌘T or *Show Bar on Screen* in the menu shows and
hides it; *Screen Bar Options* sets its size and position. See [the bar on
screen](integrations.md#the-bar-on-screen). The private APIs that draw on a real Touch Bar are not used
there, but keys and media keys still need the Accessibility permission.

### Where did the typing suggestions and the app's own buttons go?

The stock Touch Bar changes with the app: suggestions while you type, tabs in Chrome, tools in Finder.
Toque covers the whole bar, so it brings the suggestions itself: click into a text field and the middle of
the bar becomes an emoji button and the words macOS suggests, in your theme; the rest of the bar stays
([the typing bar](widgets.md#the-typing-bar)). *While typing* in the menu switches to Apple's own
suggestions (Toque steps aside until you leave the field; tap its button in the Control Strip to bring it
back) or keeps the bar as it is. The typing bar needs the Accessibility permission; without it Toque uses
Apple's suggestions. Chrome, Safari, Finder, Mail, Notes, Calendar, Reminders, Photos, VS Code, Obsidian, Zoom, Teams, Keynote, Numbers and Music get their buttons in your theme too: back,
forward, reload and the tabs, views and a new folder, reply and archive, checklists, the calendar's views, reminders, photos, Obsidian, mute and video in Zoom and Teams, slides in Keynote, rows and columns in Numbers and the mini player in Music ([bars for apps](widgets.md#bars-for-apps)). For any other app's own
buttons, *Use …'s own Touch Bar* gives that app its stock bar.

With the Accessibility permission Toque asks the app where the focus is (a text field, never its text);
password fields never count. Without the permission, and in apps that do not tell (Chrome and Electron
apps such as Slack or VS Code), it goes by the rhythm of the keys: a few keys in a row and it steps aside,
four seconds without a key and it comes back. It never sees which keys.

In an app your bar has its own buttons for (a `matchAppId`), the bar stays while you type: B I U in Word are
for the text you are writing, and J K L in a video editor are shortcuts, not text.

An app you always want with its own Touch Bar can keep it: with that app in front, choose *Use (app)'s own
Touch Bar* in the menu.

### Can an item change the moment something happens, instead of every few seconds?

Yes, with a [channel](integrations.md#channels): whatever knows the moment writes the value, and the bar
shows it within a second, without a `refreshInterval` polling in the background. For the number of the
current Space with yabai, for example (its signals do not read your `PATH`, hence the full path):

```sh
yabai -m signal --add event=space_changed \
  action='"$HOME/Library/Application Support/Toque/bin/toque" set space "$(yabai -m query --spaces --space | jq .index)"'
```

```json
{ "type": "channel", "id": "space", "title": "–", "align": "left", "width": 48 }
```

### Can an item show only while something is true?

Two ways. A `shellScriptTitledButton` or `appleScriptTitledButton` whose script prints nothing leaves the
bar until it prints something again. And a `channel` item without a `title` is there only while its channel
has a value: a script runs `toque set vpn VPN --icon lock.fill` when the VPN connects and `toque clear vpn`
when it drops.

### Does the Palco theme drain the battery?

Animated themes cost a little energy, and Palco is the most animated. If you notice it on battery, switch
to a still theme such as Classic or Midnight from the Theme menu. The mascot already stays still while the
bar is hidden, on Low Power Mode and with Reduce motion turned on; it still reacts when you touch the bar.

## Privacy and security

### Does Toque collect any data?

No. There are no analytics and no accounts. Toque only goes online for the widgets you add (weather,
currency, `httpJson`, your own scripts) and, once releases have an update feed, to check for updates. The
weather item sends your place, rounded to about a kilometre, to [Open-Meteo](https://open-meteo.com/en/terms),
which keeps its server logs for up to 90 days, or to OpenWeather if you give it a key.

### What does Ask Claude send, and where?

Only when you tap an Ask Claude button: the selected text (or the clipboard, depending on the button) and
the button's prompt go to the `claude` command line tool on your Mac, which sends them to Anthropic under
your own Claude Code login. Toque has no API key and does not store the text. See
[integrations.md](integrations.md#ask-claude).

### Is a preset from the internet safe?

A preset can run shell commands and AppleScript by design. Treat one from a stranger like a script from
a stranger: read it before you use it, especially `shellScriptTitledButton`, `appleScriptTitledButton`
and actions that run commands. Themes are only colours, fonts and motion; they cannot run code.
Report security problems privately, as described in [SECURITY.md](../SECURITY.md).

## The project

### Why is Toque not in the Mac App Store?

Showing a bar of your own over the whole system needs private Touch Bar APIs, and pressing keys and
running scripts for other apps is incompatible with the App Store sandbox. Toque is distributed from
GitHub instead.

### Will it keep working on future macOS versions?

As long as Apple keeps the private Touch Bar APIs, which it has done from macOS 10.14 to macOS 27. If a
future version removes them, no app of this kind can work. Toque will be tested on each macOS beta.

### Is there a Homebrew cask?

No. Homebrew takes only apps notarized by Apple, and Toque is free with no paid Apple account. Download the
zip from Releases or build from source.

### How do I report a bug or share a theme?

Open an issue with the forms on GitHub: [bug report, feature idea, widget idea or theme
submission](https://github.com/jotage0410/toque/issues/new/choose). A capture of the bar helps a lot:
`screencapture -b bar.png` in Terminal.

### How do I uninstall it?

Quit Toque from its menu, move `/Applications/Toque.app` to the Trash and, if you want your settings gone
too, delete `~/Library/Application Support/Toque`.
