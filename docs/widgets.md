# Widgets and actions reference

Every item type, parameter and action of `~/Library/Application Support/Toque/items.json`, the file that
holds your bar. Toque's own additions (themes, channels, Claude Code, Ask Claude, httpJson, Shortcuts) are in
[themes.md](themes.md) and [integrations.md](integrations.md). The quickest way to a bar is to start from
one in [examples/presets](../examples/presets) ([pictures](templates.md)), or to ask Claude Code from a clone
of this repository ([CLAUDE.md](../CLAUDE.md)).

The format comes from [MTMR](https://github.com/Toxblh/MTMR), and MTMR presets work unchanged.

## The file

`items.json` is a JSON array; each object is one item, drawn left to right within its zone:

```json
[
  { "type": "theme", "use": "midnight" },
  { "type": "escape", "align": "left", "width": 64 },
  { "type": "staticButton", "title": "Docs", "image": { "systemName": "book" }, "width": 90,
    "action": "openUrl", "url": "https://github.com/jotage0410/toque" },
  { "type": "volume", "align": "right", "width": 120 }
]
```

Toque accepts comments and trailing commas. `toque check` ([the `toque` command](integrations.md#the-toque-command))
lists every mistake in the file: the line of a typing one, and the types, themes, icons, colours and actions that
do not exist, which the bar leaves out without a word.
Changes apply when the file is saved in place, from **Customize Touch Bar…**, or at once with
`open -g "toque://reload"`.

**Customize Touch Bar…** in the menu bar icon (<kbd>⌘</kbd><kbd>,</kbd>) edits the same file with a live
preview: add items from a catalog, drag them between the left, center and right zones, and change titles,
images, widths, colours, settings and tap actions. It checks the bar with the app's own parser before
saving, so it cannot write a file Toque would reject. *Edit Preset File…* opens the file in your editor.

## Built-in button types:

> Buttons

- escape
- exitTouchbar
- brightnessUp
- brightnessDown
- illuminationUp (keyboard illumination)
- illuminationDown (keyboard illumination)
- volumeDown
- volumeUp
- mute

> Native Plugins

- timeButton
- battery
- cpu
- currency
- weather
- yandexWeather
- inputsource
- music (tap for pause, longTap for next)
- dock (half-long click to open app, full-long click to kill app)
- nightShift
- dnd (Don't disturb)
- darkMode
- sidecar (use an iPad as external display)
- eject (eject external drives)
- bluetoothBattery (battery of a mouse, keyboard or other Bluetooth device)
- airpodsBattery (left, right and case of AirPods in one widget)
- pomodoro
- network
- upnext (Calendar events)
- codexToday (TokenTracker-style usage carousel and interactive Clawd companion)
- codexQuota (Codex allowance remaining and next reset)

> Media Keys

- previous
- play
- next

> AppleScript plugins

- sleep
- displaySleep

> Custom buttons

- staticButton
- appleScriptTitledButton
- shellScriptTitledButton

> Added by Toque

- theme (the look of the whole bar, [themes.md](themes.md))
- palco (the stage where the character walks, [themes.md](themes.md#motion))
- channel (a value any script puts on the bar), claudeCode, askClaude, httpJson ([integrations.md](integrations.md))
- volumeCord (volume as a cord you pull)
- suggestions and emoji (the typing bar, [below](#the-typing-bar))
- space (an empty gap, 16 points or its `width`, that keeps a button away from its neighbours so it is not
  touched by accident)

```json
  { "type": "volume", "align": "right", "width": 150 },
  { "type": "space", "align": "right", "width": 40 },
  { "type": "sleep", "align": "right" }
```

## Gestures

Basic gestures can be turned on in the menu bar icon (*Volume/Brightness gestures*):
- two finger slide: change you Volume
- three finger slide: change you Brightness

### Custom gestures

You can add custom actions for two/three/four finger swipes. To do it, you need to use `swipe` type:

```json
    "type": "swipe",
    "fingers": 2,            // number of fingers required (2,3 or 4)
    "direction": "right",    // direction of swipe (right/left)
    "minOffset": 10,          // optional: minimal required offset for gesture to emit event
    "sourceApple": {         // optional: apple script to run
        "inline": "beep"
    },
    "sourceBash": {          // optional: bash script to run
        "inline": "touch /Users/lobster/test"
    }
```

You may create as many `swipe` objects in the preset as you want.

## Built-in slider types:

- brightness
- volume
- keyboardBrightness (keyboard backlight)

```js
{ "type": "keyboardBrightness", "refreshInterval": 0.5 } // refreshInterval is optional, default 0.5 s
```

### You can also make custom buttons using these types

#### `staticButton`

```json
 "type": "staticButton",
 "title": "esc",
```

#### `appleScriptTitledButton`

```js
  {
    "type": "appleScriptTitledButton",
    "refreshInterval": 60, //optional
    "source": {
      "filePath": "~/Library/Application Support/Toque/now-playing.scpt",
      // or
      "inline": "tell application \"Finder\"\rif not (exists window 1) then\rmake new Finder window\rset target of front window to path to home folder as string\rend if\ractivate\rend tell",
      // or
      "base64": "StringInbase64"
    },
  }
```

> Note: You can change appleScriptTitledButton's icon by following these steps:
1. Declare dictionary of icons in `alternativeImages` field
2. Make you script return array of two values - `{"TITLE", "IMAGE_LABEL"}`
3. Make sure that your `IMAGE_LABEL` is declared in `alternativeImages` field

Example:
```js
  {
    "type": "appleScriptTitledButton",
    "source": {
      "inline": "if (random number from 1 to 2) = 1 then\n\tset val to {\"title\", \"play\"}\nelse\n\tset val to {\"title\", \"pause\"}\nend if\nreturn val"
    },
    "refreshInterval": 1,
    "image": {
      "base64": "iVBORw0KGgoAAAANSUhEUgA..."
    },
    "alternativeImages": {
      "play": {
        "base64": "iVBORw0KGgoAAAANSUhEUgAAAAAA..."
      },
      "pause": {
        "base64": "iVBORw0KGgoAAAANSUhEUgAAAIAA..."
      }
    }
  },
```

#### `shellScriptTitledButton`

Shows what a script prints, and runs it again every `refreshInterval` seconds. The script is the text in
`source` → `inline`, or the content of the file in `source` → `filePath`, run by your login shell (`$SHELL -c`).
It is stopped if it is still running after `refreshInterval`. When it prints nothing the button leaves the bar;
when it also fails, the button says "error". Two to start from, in [examples/scripts](../examples/scripts):
`obs-status.sh` (OBS live or recording) and `internet.sh` (how good the connection is).

> Note: script may also use escape sequences to return colors (read https://misc.flogisoft.com/bash/tip_colors_and_formatting for more information)
> "16 Colors" is the only mode supported presently. Buttons will set their own background color to the color returned.

Example of "CPU load" button which also changes color based on load value (Note: The native `cpu` plugin runs runs better):
```js
{
  "type": "shellScriptTitledButton",
  "width": 80,
  "refreshInterval": 2,
  "source": {
    "inline": "top -l 2 -n 0 -F | egrep -o ' \\d*\\.\\d+% idle' | tail -1 | awk -F% '{p = 100 - $1; if (p > 30) c = \"\\033[33m\"; if (p > 70) c = \"\\033[30;43m\"; printf \"%s%4.1f%%\\n\", c, p}'"
  },
  "actions": [
    {
      "trigger": "singleTap",
      "action": "appleScript",
      "actionAppleScript": {
        "inline": "activate application \"Activity Monitor\"\rtell application \"System Events\"\r\ttell process \"Activity Monitor\"\r\t\ttell radio button \"CPU\" of radio group 1 of group 2 of toolbar 1 of window 1 to perform action \"AXPress\"\r\tend tell\rend tell"
      }
    }
  ],
  "align": "right",
  "image": {
    // Or you can specify a filePath here.
    // Images will be resized to 24x24.
    // "filePath": "~/myproject/myimage.jpg" // or "/fixed/path/to/the.png"
    "base64":
    "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAMAAACdt4HsAAAABGdBTUEAALGPC/xhBQAAACBjSFJNAAB6JgAAgIQAAPoAAACA6AAAdTAAAOpgAAA6mAAAF3CculE8AAAA/1BMVEUAAADaACbYACfYACfjABzXACjYACfXACjYACfYACfYACfYACfdACLYACfXACjYACfVACv/AADXACjYACfYACfXACjYACfXACjaACXYACfYACfVACvYACfYACfZACbZACbYACfYACfZACb/AADYACfYACfVACrXACjVACu/AEDYACfYACfYACfXACjXACjYACfXACjYACfYACfYACfXACjYACfXACjYACfYACfZACbYACfYACfMADPYACfYACfYACfYACfYACfZACbXACjYACfYACfRAC7XACjYACfZACbWACnXACjXACjYACfTACzZACb/AADYACfYACfYACcAAAA+zneGAAAAU3RSTlMAItK+CVPjh3xUxPwPiGDQGAMtSKmN3Vk+wPQG/e26oIJBnwJCdiuAHgTmw+6BX+IgfaqLUvKOW8VKnagK+vBwYrhlc/urCznvhSyUbOEXPAFjGh/ektAAAAABYktHRACIBR1IAAAACXBIWXMAAA3XAAAN1wFCKJt4AAAAB3RJTUUH4ggWETQWgEDcSgAAAqVJREFUWMPtl4ly2jAQhsUNNlcw5r4SICEHLSQhCQRyX73T/u//LpUlLIyxbMAznWmn/0ywo5U+27tr7ZoQuwLBUJidRKIxPhKLRtgxHAoGiLfiQIKdKFCTxjGpQmEDCSC+BiAFpNlJBsgaxyyQYQNpIPUf8AcAOzktD+iaoQJQNI5FoMAGdCCv5XZclpfKFXiqUi5Jllf1mvdyQzW96gigd4h6o+mhRp1O0x3vvwa1VSWeqrZU1Jyeogy01ggSVQsoO/i/gjq9/u6u+2LDXq2jshqLHNCgdsCVwO0NILdi0oDmuoAmoImhQDzFRPNnb36L7U43NVfc2EH2D9h5t9OePyIF5IU9uIhvkyN7iiXmQUIOj8x/lB6f0bTaQ3ZA+9iaNCH2Lpg6btsBIRJOpJl0E9ABTvof5kqEGeCjMaN/AnRMgM5XJcI2J1J1gf6S48Tb2Ae6JkAjdgmAeJ1XAOJ1Xg8wGJ6elXwAzkeGjy62BgxG3MuXnoCIkmEq8EQyAUPgajyhPxJAga9SIiRqzwMOuAbGZDrDjQRgKkpiqiPgFphM74B7d4BKy2cyy1RcBvSodUb/HiSAIl+VlEfh8cm4wvPL9nnw+gbc+kkkUVioO95etwe8PBuP8vQoBzg7UQAe5t7syZwoCaMA3AN30wlzh3MYJYkkADeYTckYuJYlkiSVBeCKZtSY/gxlqezlxEt+pdFg6zBesPXn1ih8Aj5vkAels9PhYCkPsl++kg0AQu4dyuqmugIQm+qS5Nv6N+D7wm7d1skPc4xu666Fhd6BxU6r+jub8tNaWNxK29EhsdpR/sVn7FlLm0txPdgni+JrFNd3p+K67MQtyrsp3w2G7xbHd5Plv83z3Wj6b3V9N9ssFv7afaa//ZPn3wD4/vje8PP/N7TebS0hgZhEAAAAJXRFWHRkYXRlOmNyZWF0ZQAyMDE4LTA4LTIyVDE3OjUyOjIyKzAyOjAwc2qUYAAAACV0RVh0ZGF0ZTptb2RpZnkAMjAxOC0wOC0yMlQxNzo1MjoyMiswMjowMAI3LNwAAAAZdEVYdFNvZnR3YXJlAHd3dy5pbmtzY2FwZS5vcmeb7jwaAAAAAElFTkSuQmCC"
  },
  "bordered": false
}
```

## Groups

> A group is a button that opens a sub-bar with its own items. By default it shows its `title` on a light button.
> With `"style": "icon"` it shows only an icon without a border, like the other icon buttons: its `image`, or a
> folder icon without one. A tap on the free space next to the group's items closes the group.

```js
{
  "type": "group",
  "align": "center",
  "bordered": true,
  "title": "stats",
  "style": "text", // optional: "text" (default) or "icon"
  "items": [
    { "type": "play" },
    { "type": "mute" },
    ...
  ]
}
```

A group can also be closed with this button:

```
{
  "type": "close",
  "width": 64
},
```

## Native plugins

#### `cpu`

> Shows current CPU load in percent, changes color based on load value.
> Has lower power consumption and higher stability than the shell-based solution.

```js
{
  "type": "cpu",
  "refreshInterval": 3,
  "width": 80
}
```

#### `timeButton`

> `timeZone`: a name such as `America/New_York`, which follows daylight saving time, or an abbreviation such as
> `UTC`. Names: https://en.wikipedia.org/wiki/List_of_tz_database_time_zones

> formatTemplate examples: https://www.datetimeformatter.com/how-to-format-date-time-in-swift/

> locale examples: https://gist.github.com/jacobbubu/1836273

```js
{
  "type": "timeButton",
  "formatTemplate": "dd HH:mm",
  "locale": "en_GB",
  "timeZone": "UTC"
}
```

#### `weather`

> Weather data by [Open-Meteo.com](https://open-meteo.com/) ([CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)),
> which needs no key. With an `api_key` of [OpenWeather](https://openweathermap.org) it comes from there; a new
> key takes a while to start working. \
> Note: allow Toque in **System Settings → Privacy & Security → Location Services**. Your place goes to the
> provider rounded to about a kilometre.

A tap opens the provider's site, unless the item has a tap of its own.

```js
  "type": "weather",
  "refreshInterval": 600, // in seconds
  "units": "metric", // or imperial
  "icon_type": "text", // or images; both show the outline weather icons, this only picks the fallback (text glyph or emoji)
  "api_key": "" // optional: an OpenWeather key
```

#### `yandexWeather` (experimental)

> Provider: https://yandex.ru/pogoda. One click to open up weather forecast in your browser. \
> Note: allow Toque in **System Settings → Privacy & Security → Location Services**

```js
  "type": "yandexWeather",
  "refreshInterval": 600 // in seconds
```

#### `currency`

> Provider: https://coinbase.com

```js
  "type": "currency",
  "refreshInterval": 600, // in seconds
  "align": "right",
  "from": "BTC",
  "to": "USD",
  "full": true // £‣1.29$
```

#### `music`

> The song playing, with the player's icon. Tap: play or pause; double tap: previous; long press: next. It
> follows the first player that is running, in this order: Music, iTunes, Spotify, VOX, Chrome, Safari (so an
> open Music app wins over Spotify), and is blank when nothing plays. The first time, macOS asks whether
> Toque may control that player.

```js
{
  "type": "music",
  "align": "center",
  "width": 80, // Optional
  "bordered": false, // Optional
  "refreshInterval": 2, // in seconds. Optional. Default 5 seconds
  "disableMarquee": true // to disable marquee effect. Optional. Default false
},
```

#### `pomodoro`

> Pomodoro plugin. One tap starts the work timer, long-press to start the rest timer. Tap an in-progress timer to reset.

```js
{
  "type": "pomodoro",
  "workTime": 1200, // set time work in seconds. Default 1500 (25 min)
  "restTime": 300 // set time rest in seconds. Default 600 (10 min)
},
```

#### `network`

> Network plugin. The plugin to show network usage: what goes through the Mac's network ports (Wi-Fi, Ethernet,
> a phone's cable). With a VPN on, its traffic counts once. It says how much goes through, not whether the
> connection is good: for that, [`internet.sh`](../examples/scripts/internet.sh).

```js
{
  "type": "network",
  "flip": true,
  "units": "dynamic" // or B/s, KB/s, MB/s, GB/s
},
```

#### `sidecar`

> Connects an iPad as an external display (Sidecar), or disconnects it when it is connected. The icon shows
> the state and is dimmed while no iPad is available. The iPad has to meet Apple's Sidecar requirements
> (same Apple ID, Bluetooth, Wi-Fi and Handoff on, or a USB cable).

```js
{
  "type": "sidecar",
  "deviceName": "My iPad" // optional: only needed with several iPads, the name shown in Control Center
},
```

#### `eject`

> Ejects the chosen external drives, disk images and network shares, each the way its kind needs: a drive is
> ejected, a disk image detached, a share unmounted. If only some volumes of a drive or image are chosen, only those
> are unmounted, and the drive stays. A disk image stored on a chosen drive is ejected first, even
> when it is not listed, because macOS cannot eject a drive while an image on it is attached. While the drive is
> ejected, disk images are not allowed to mount, so a tool that attaches the image again cannot make the drive busy.
> A busy drive is tried for a few seconds, but never forced: the icon turns red and an alert names the drive and
> the process that uses it. If that is one of your own programs (not part of macOS), the alert also offers to quit it
> and eject again; an app with a window is asked to quit like ⌘Q, so it can ask to save. The icon turns into a checkmark once none of the chosen drives is mounted any more. In the customizer the drives
> are picked from the connected ones.

```js
{
  "type": "eject",
  "volumes": ["T7", "XcodeData"] // optional: volume names as shown in Finder; empty or left out ejects every external drive
},
```

#### `bluetoothBattery`

> Shows the battery level of one Bluetooth device such as a mouse or keyboard. It turns green while the device
> charges; below 20 % it turns red unless it is charging.
> The widget is hidden while the device is not connected. The levels are read every 60 seconds from
> `system_profiler SPBluetoothDataType`, the same data System Settings shows; a tap reads them at once. In the
> customizer the device is picked from the paired ones (AirPods have their own widget, below).

```js
{
  "type": "bluetoothBattery",
  "device": "D5:86:7C:AD:15:0A" // the Bluetooth address; names need not be unique
},
```

#### `airpodsBattery`

> Shows AirPods as one widget: the left bud, the right bud and the case side by side, each green while it
> charges and red below 20 % unless it charges. A bud in
> its case reports no level and is left out; the widget is hidden while the AirPods are not connected. Read like
> `bluetoothBattery`.

```js
{
  "type": "airpodsBattery",
  "device": "D0:3E:07:CD:30:F2" // the AirPods' Bluetooth address, picked in the customizer
},
```

#### `dock`

> Dock plugin

```js
{
  "type": "dock",
  "filter": "(^Xcode$)|(Safari)|(.*player)",
  "autoResize": true
},
```

`filter` is a regular expression searched in each running app's name: only the apps it matches are shown.
To show every app except a few, turn it around with a lookahead: `"^(?!(Finder|Mail|Music)$)"` leaves out
exactly those three.

#### `upnext`

> Calendar next event plugin
Displays upcoming events from macOS Calendar.  Does not display current event.

```js
{
  "type": "upnext",
  "from": 0, // Lower bound of search range for next event in hours.        Default 0 (current time)(can be negative to view events in the past)
  "to": 12, // Upper bounds of search range for next event in hours.        Default 12 (12 hours in the future)
  "maxToShow": 3, // Limits the maximum number of events displayed.          Default 3 (the first 3 upcoming events)
  "autoResize": false // If true, widget will expand to display all events. Default false (scrollable view within "width")
},
```



## Actions:

A button with one action can carry it directly, and a tap runs it:

```json
{ "type": "staticButton", "title": "Save", "action": "keyCombo", "key": "s", "modifiers": ["command"] }
```

For more than one action, or another gesture, use an `actions` array; each entry has a `trigger`:

### Example:

```js
"actions": [
  {
    "trigger": "singleTap",
    "action": "hidKey",
    "keycode": 53
  }
]
```

### Triggers:

- `singleTap`
- `doubleTap`
- `tripleTap`
- `longTap`

### Types

- `hidKey`
  > https://github.com/aosm/IOHIDFamily/blob/master/IOHIDSystem/IOKit/hidsystem/ev_keymap.h use only numbers

```json
 "action": "hidKey",
 "keycode": 53,
```

- `keyPress`
  > https://eastmanreference.com/complete-list-of-applescript-key-codes

```json
 "action": "keyPress",
 "keycode": 1,
```

- `appleScript`

```js
 "action": "appleScript",
 "actionAppleScript": {
      "inline": "tell application \"Finder\"\rif not (exists window 1) then\rmake new Finder window\rset target of front window to path to home folder as string\rend if\ractivate\rend tell",
    // "filePath" or "base64" will work as well
 },
```

- `shellScript`

```js
 "action": "shellScript",
 "executablePath": "/usr/bin/pmset",
 "shellArguments": ["sleepnow"], // optional

```

- `openUrl`

```js
 "action": "openUrl",
 "url": "https://google.com",
```

- `keyCombo`: a shortcut, a key with modifiers (`command`, `shift`, `option` or `alternate`, `control`).
  Name the key by the character it types and it is the same shortcut on any keyboard layout:

```json
 "action": "keyCombo",
 "key": "[",
 "modifiers": ["command"]
```

  `key` is a character as on your keyboard (`"b"`, `"["`, `"/"`, `" "`), or one of `return`, `tab`, `space`,
  `delete`, `esc`, `left`, `right`, `up`, `down`, `f1` to `f12`. A `keycode` instead of `key` still works: it
  is a physical position on a US layout (below), so punctuation lands elsewhere on other layouts. In the
  editor this action is *Shortcut*. `key` is what the key types by itself: for one that needs Shift, name the
  key and add the modifier (⌘$ on a US keyboard is `"4"` with `["command", "shift"]`).

- `shortcut`: runs a shortcut of the Shortcuts app by its name

```json
 "action": "shortcut",
 "shortcut": "Lights Off"
```

Key codes are physical key positions on a US layout (on another layout, the key in the same place): a 0,
s 1, d 2, f 3, h 4, g 5, z 6, x 7, c 8, v 9, b 11, q 12, w 13, e 14, r 15, y 16, t 17, 1 18, 2 19, 3 20,
4 21, 6 22, 5 23, = 24, 9 25, 7 26, - 27, 8 28, 0 29, ] 30, o 31, u 32, [ 33, i 34, p 35, return 36, l 37,
j 38, ' 39, k 40, ; 41, \ 42, , 43, / 44, n 45, m 46, . 47, tab 48, space 49, ` 50, delete 51, esc 53,
left 123, right 124, down 125, up 126.

## Theme and styles

A `theme` item (anywhere in the preset, it is not drawn) colours the whole bar and sets defaults for every item:

```json
{
  "type": "theme",
  "background": "#0C2B21",        // the bar itself, also inside open groups
  "buttonBackground": "#F6F8F1",  // every button that has a background (borderless widgets stay borderless)
  "textColor": "#0C2B21",
  "iconColor": "#0C2B21",         // template icons: SF Symbols, bundled icons
  "borderColor": "#FFE14A",
  "borderWidth": 2,
  "cornerRadius": 8,
  "trackColor": "#FFE14A",        // sliders: the value part
  "trackBackground": "#24503F"    // sliders: the rest
}
```

Any item can set the same keys (`background` instead of `buttonBackground`) to override the theme. Groups accept
them too, in both styles, and a slider's knob is drawn on a pill in the button colour.

## The typing bar

While a text field has the focus, the middle of the bar becomes an emoji button and the three words macOS
suggests (the same ones the stock Touch Bar shows), in your theme. Tap a word to write it; the emoji button
swaps the words for a strip of emoji, the ones you use first, and a long press opens the Mac's emoji window.
Esc, sliders and everything on the left and right stay, and so do buttons meant for the app in front
(`matchAppId`). The bar comes back as it was when the focus leaves the field.

*While typing* in the menu chooses: *Suggestions and emoji in my theme* (the typing bar), *Apple's
suggestions* (Toque steps aside for the stock bar) or *Keep my bar as it is*. The typing bar needs the
Accessibility permission, to read the word you are typing and to write the one you tap; without it Toque
uses Apple's suggestions. It reads at most the 200 characters before the caret, in memory, never from a
password field. In Chrome and Electron apps (Slack, VS Code, Discord) it turns on their accessibility
support, as a screen reader would, which can make them use a little more memory.

The emoji button and the words need about 330 points, next to the buttons for the app in front. To place the
typing items yourself, put them in the file; Toque then adds nothing and hides nothing on its own while you
type. One is enough: with only `{ "type": "emoji", "whileTyping": "show" }` there are no words, in this bar only.

```json
[
  { "type": "escape" },
  { "type": "palco", "whileTyping": "hide" },
  { "type": "emoji", "whileTyping": "show" },
  { "type": "suggestions", "count": 3 },
  { "type": "mute", "align": "right" }
]
```

- `suggestions`: the words, `count` side by side (1 to 6, default 3). Shown only while typing.
- `emoji`: the emoji button. Shown always unless `whileTyping` says otherwise.
- `whileTyping` on any item: `"show"` only while typing, `"hide"` hidden while typing, `"keep"` always there
  (keeps the palco on the bar even when Toque fills the middle for you).

The words and the emoji follow the theme like any button: `buttonBackground`, `textColor`, `font`,
`material` and the rest ([themes.md](themes.md)), or set them on the `suggestions` item itself.
`open -g "toque://typing?seconds=8"` shows the typing bar for eight seconds with example words, without a
text field, to check how it looks; add `&emoji=1` to see the emoji strip.

## Layers while holding a key

An item with `"holding": "option"` belongs to the bar you get while ⌥ is held: hold the key and that layer
takes the whole bar, let go and your bar is back. `"command"`, `"control"` and `"shift"` work the same way
(`"alternate"`, `"cmd"`, `"alt"` and `"ctrl"` too), and `"holding": "keep"` leaves an item in every layer,
for Escape or the clock. Items without `holding` are the normal bar.

```json
  { "type": "escape", "align": "left", "holding": "keep" },
  { "type": "volume", "align": "right", "width": 150 },
  { "type": "darkMode", "align": "right", "holding": "option" },
  { "type": "nightShift", "align": "right", "holding": "option" }
```

The layer comes up once the key has been held alone for a moment (0.3 s), so a quick ⌘C never makes the bar
blink, and never for a hold that pressed a key or clicked: holding ⇧ to type capitals, or ⌘ to pick several
files, leaves the bar as it is. Two modifiers together (⌘⇧ on the way to ⌘⇧4) are no layer. `fn` is left to
macOS, which uses it for the F-keys. Tap the layer's buttons with the key still held.

Nothing is watched unless the preset has a layer. With the Accessibility permission (asked for the typing
bar) the keys arrive as events; without it Toque reads them ten times a second. [`everyday.json`](../examples/presets/everyday.json)
has a ⌥ layer with Dark Mode, Night Shift and Do Not Disturb. `open -g "toque://holding?key=option&seconds=4"`
shows the preset's ⌥ layer for four seconds, without holding the key.

## Bars for apps

While Chrome, Safari, Finder, Mail, Notes, Calendar, Reminders, Photos, VS Code, Obsidian, Zoom, Teams, Keynote, Numbers or Music is in front, the middle of the bar becomes that app's
buttons, drawn in your theme, instead of Toque's own middle (the palco) or the app's stock bar. Esc and everything on the left and
right stay; the middle comes back when you switch apps.

![The browser's bar: back, forward, reload, three tabs and a new tab](images/apps/browser.png)
![Finder's bar](images/apps/finder.png)
![Mail's bar](images/apps/mail.png)
![Notes' bar, with the styles in Portuguese on a Mac in Portuguese](images/apps/notes.png)
![Calendar's bar: previous, Today, next, the Day, Week, Month and Year views, a new event and search](images/apps/calendar.png)
![Reminders' bar: new, done, flag, outdent, indent, subtasks, new list and the sidebar](images/apps/reminders.png)
![Photos' bar: previous, next, favorite, rotate, Edit, enhance, crop and delete](images/apps/photos.png)
![Obsidian's bar: back, forward, new note, open, the command palette, reading view, checkbox, link, search and the graph](images/apps/obsidian.png)
![Zoom's bar: mute, video, share screen, raise hand, chat, participants, view and record](images/apps/zoom.png)
![Teams' bar: mute, video, share, raise hand, leave, new chat and search](images/apps/teams.png)
![Keynote's bar: play, previous and next slide, new slide, duplicate, skip, group, bold and comment](images/apps/keynote.png)
![Numbers' bar: row above, row below, column left, column right, formula, sort, filter, comment and search](images/apps/numbers.png)
![Music's bar: previous, play or pause, next, volume down and up, the current song, the mini player and a new playlist](images/apps/music.png)

- **Chrome and Safari** (and Brave, Edge, Vivaldi, Chromium): back, forward, reload, the tabs of the front
  window around the one you are on, and a new tab. Tap a tab to switch to it, or the current one to go to the
  address bar. Toque reads the tab titles with AppleScript only while the browser is in front and its tabs are
  on the bar (not while you type, nor with the bars turned off), and a browser that takes more than three
  seconds to answer keeps the tabs already shown. macOS asks once
  whether Toque may control it (System Settings > Privacy & Security > Automation); without that the middle
  shows the address bar instead of the tabs. The titles stay in memory and are never written anywhere.
- **Finder**: back, forward, Quick Look, the icon, list and column views, a new folder and Move to Trash.
- **Mail**: new message, reply, reply all, forward, archive, read or unread, and get new mail.
- **Notes**: new note, the Title, Heading and Body styles, checklist, table, attach a file and search.
- **VS Code** (and Insiders, VSCodium): the command palette, go to file, the sidebar, search, split editor,
  the terminal, back, forward, start debugging and toggle comment, with VS Code's default keybindings. On a
  keyboard where ` is a dead key (Brazilian, French) the terminal button sends the US key, which may not
  reach VS Code's ⌃` there.
- **Calendar**: previous, Today, next, the Day, Week, Month and Year views, a new event and search.
- **Reminders**: new reminder, mark as done, flag, outdent, indent, show subtasks, new list and the sidebar.
- **Photos**: previous, next, favorite, rotate left, Edit, auto enhance, crop and delete (the Delete key, so
  Photos asks first).
- **Obsidian**: back, forward, new note, the quick switcher, the command palette, reading view, checkbox,
  insert link, search and the graph, with Obsidian's default hotkeys (a hotkey you changed in Obsidian is not
  followed).
- **Zoom**: mute, video, share screen, raise hand, chat, participants, switch view and record. The buttons
  toggle: they press Zoom's hot keys and do not show whether you are muted.
- **Teams** (new and classic): mute, video, share, raise hand, leave the call, new chat and search. As in Zoom,
  they toggle without showing the state.
- **Keynote**: play, previous and next slide, new slide, duplicate, skip or unskip, group, bold and comment.
  New slide, duplicate and skip act on the slides selected in the navigator on the left.
- **Numbers**: a row above or below and a column to the left or right of the selected cells, the formula
  editor (=), sort, filters on or off, comment and search.
- **Music**: previous, play or pause and next (the media keys), Music's volume, show the current song, the
  MiniPlayer and a new playlist.

While a text field has the focus, the typing bar takes the middle instead: an app's bar is for the moments
you are not writing (the slides, the cells, the songs).

The buttons press the app's own shortcuts (⌘[ ⌘] ⌘R ⌘T in the browser, ⌘1 ⌘2 ⌘3 in Finder, the ones in
Apple's help for Mail, Notes, Calendar, Reminders, Photos, Keynote, Numbers and Music, the defaults of VS Code and Obsidian, the hot
keys on Zoom's and Microsoft's support pages), by the character they type, so they work on any keyboard layout.

A preset with buttons of its own for the app (`matchAppId`) keeps those instead. A pattern for every app but one
(`^(?!com\\.microsoft\\.Excel)`) is not a button of the app's own, nor is one that shows only while typing. *Apps in my theme* in the
menu turns these bars off; *Use Chrome's own Touch Bar* gives one app its stock bar back.
The tabs can also go anywhere in a preset:

```json
{ "type": "browserTabs", "count": 3 }
```

`count` is how many tabs side by side (1 to 6, default 3). `open -g "toque://app?name=browser&seconds=8"`
shows the browser's bar for eight seconds with example tabs, whatever app is in front (`name=finder` for
Finder's, `mail`, `notes`, `vscode`), to check how a theme looks there.

## Additional parameters:

- `width` restrict how much room a particular button will take

```json
  "width": 34
```

- `align` can stick the item to the side. default is center

```js
  "align": "left" // "left", "right" or "center"
```

- `bordered` you can do button without border

```js
  "bordered": false // true or false
```

- `background` allow to specify you button background color

```js
  "background": "#FF0000",
```
by using background with color "#000000" and bordered == false you can create button without gray background but with background when the button is pressed

- `title` specify button title

```js
  "title": "hello"
```

- `label` is what VoiceOver says for the item. Buttons with text and Toque's own icons already have a name;
  give one to a button or a group that shows only your own image, so it is not read as an unnamed button.

```json
  "label": "Weather"
```

- `image` specify button icon

```js
  "image": {
    //Can be either of those
    "base64": "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAMAAACdt4HsAAAABGdB...."
    //or
    "filePath": "~/img.png"
  }
```

- `matchAppId` shows the item only while the front app's bundle identifier matches: a regular expression
  searched anywhere in it, so `FinalCut` and `com\\.apple\\.FinalCut` both match Final Cut Pro (in JSON a
  backslash is written twice). Use it for every button that presses letters, so they never type into another
  app. `osascript -e 'id of app "Final Cut Pro"'` prints an app's identifier.

```json
  "matchAppId": "com\\.apple\\.Safari|org\\.mozilla\\.firefox"
```

- `whileTyping` says what the item does while a text field has the focus: `"show"`, `"hide"` or `"keep"`
  ([the typing bar](#the-typing-bar)).

```json
  "whileTyping": "hide"
```

- `refreshInterval`, on the items that update themselves, is in seconds. Below 0.25 it is read as 0.25, so a
  0 never runs a script in a loop; the web items wait at least 10.

```json
  "refreshInterval": 5
```


## Troubleshooting

- **The bar did not change:** check the file (`~/Library/Application\ Support/Toque/bin/toque check`
  shows where the JSON breaks), then `open -g "toque://reload"`. A theme named in `use` that is neither built
  in nor in `themes/` is ignored without an error.
- **A button says "unknown":** its `type` is not one Toque knows; check the spelling against this page.
- **Esc, volume, brightness or shortcut buttons do nothing:** Toque needs **System Settings → Privacy &
  Security → Accessibility**. Builds without a stable signature (the free downloads, your own ad hoc builds)
  lose it on every update: remove Toque from the list and add it again.
- **The bar disappears while you type:** *While typing* in the menu is on *Apple's suggestions*, or Toque has
  no Accessibility permission and uses them instead of its typing bar ([the typing bar](#the-typing-bar)).
- **No words on the typing bar:** the app does not tell where the caret is (some games and terminals), or
  there is a selection; the emoji button still works.

## Credits

The format, most widgets and this reference come from [MTMR](https://github.com/Toxblh/MTMR), built by
[@Toxblh](https://github.com/Toxblh) and [@ReDetection](https://github.com/ReDetection).
