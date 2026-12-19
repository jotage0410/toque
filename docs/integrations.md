# Integrations

Toque has four ways for the rest of your Mac to reach the bar: **channels** (files any program can write),
the **`toque` command**, the **`toque://` URL scheme**, and ready-made items for **Claude Code**, **Ask
Claude**, **JSON APIs** and **Shortcuts**.

## Channels

A channel is a small JSON file in `~/Library/Application Support/Toque/channels/<id>.json`. A `channel` item
shows it and updates within a second of any change:

```json
{ "type": "channel", "id": "deploy", "title": "deploy", "align": "left", "width": 180 }
```

`title` is the placeholder shown while the channel is empty. The file can hold:

| Key | Meaning |
| --- | --- |
| `title` | the text |
| `icon` | an [SF Symbol](https://developer.apple.com/sf-symbols/) name (`checkmark.circle.fill`) or `icon:<name>` for a bundled icon |
| `color`, `background` | `#RRGGBB` or `#RRGGBBAA` |
| `state` | `idle`, `busy` (breathes), `attention` (blinks three times and taps your finger), `done` (a small bounce) |
| `progress` | 0 to 1 |
| `expires` | seconds after the last change; then the item goes back to its placeholder |
| `open` | a URL, a file path or an app bundle id to open on tap |

Any language can write it — the file is the API. Write to a temporary file and rename it, so the bar never
reads half a file.

## The `toque` command

`~/Library/Application Support/Toque/bin/toque` is written on every launch. It is a JavaScript for
Automation script, so it needs nothing installed. Add the folder to your `PATH`:

```bash
echo 'export PATH="$HOME/Library/Application Support/Toque/bin:$PATH"' >> ~/.zshrc
```

```text
toque set <id> [title] [--icon NAME] [--color #RRGGBB] [--background #RRGGBB]
                       [--state idle|busy|attention|done] [--progress 0..1] [--expires SECONDS] [--open URL]
toque clear <id>
toque toast <text> [--seconds N]
toque theme <name|preset>
toque reload
toque ask <prompt> [--input clipboard|selection|none] [--output bar|clipboard] [--model haiku]
toque claude-hook            (used by Claude Code hooks; reads the event on stdin)
```

Examples in [examples/scripts](../examples/scripts): `long-command.sh` shows any long command on the bar
while it runs; `github-ci.sh` shows the last GitHub Actions run.

## The `toque://` URL scheme

For Shortcuts, Alfred, Raycast, a browser bookmark or `open -g` (the `-g` keeps the current app in front):

| URL | Does |
| --- | --- |
| `toque://set?id=deploy&title=live&icon=checkmark&state=done&expires=60` | writes a channel |
| `toque://clear?id=deploy` | empties it |
| `toque://toast?text=Hello&seconds=4` | says something (Palco's mascot speaks it; elsewhere a `toast` channel shows it) |
| `toque://theme?use=midnight` | switches theme (`use=preset` goes back to the preset's) |
| `toque://reload` | reloads `items.json` |
| `toque://ask?prompt=...&input=clipboard&output=bar` | asks Claude (below) |

## Claude Code

```json
{ "type": "claudeCode", "align": "left", "width": 240 }
```

The item shows the most urgent of your Claude Code sessions:

| State | On the bar |
| --- | --- |
| working | the tool in use (`Bash…`) or `pensando…`, breathing |
| needs you | amber, blinks and taps your finger: a permission or a question is waiting |
| done | green, for a minute after Claude stops |
| idle | `Claude`, with the number of open sessions |

**Tap** brings the session's terminal or editor to the front. **Long press** forgets finished sessions.
With the Palco theme the mascot also says "Claude terminou!" or "Claude chamou!".

### Setting it up

Choose **Claude Code → Install Hooks in Claude Code…** in the menu. Toque asks first, saves a backup next to
`~/.claude/settings.json`, and adds one hook to the session events without touching your other hooks.
Running it again changes nothing. To do it by hand, **Copy Hook Settings** puts this on the clipboard:

```json
{
  "hooks": {
    "SessionStart": [{ "hooks": [{ "type": "command", "command": "\"/Users/you/Library/Application Support/Toque/bin/toque\" claude-hook", "timeout": 5 }] }],
    "UserPromptSubmit": [ ... ],
    "PreToolUse": [{ "matcher": "*", "hooks": [ ... ] }],
    "PostToolUse": [{ "matcher": "*", "hooks": [ ... ] }],
    "Notification": [ ... ],
    "Stop": [ ... ],
    "SessionEnd": [ ... ]
  }
}
```

The hook only writes `channels/claude-code/<session>.json` (state, tool name, folder, the app it runs in).
It never blocks or answers Claude: Toque shows status, it does not approve anything.

## Ask Claude

```json
{
  "type": "askClaude", "title": "Corrigir", "width": 96,
  "image": { "systemName": "text.badge.checkmark" },
  "prompt": "Fix spelling and grammar. Keep the language, the tone and the formatting: {text}",
  "input": "selection", "output": "replace", "model": "haiku"
}
```

| Key | Values |
| --- | --- |
| `prompt` | your instruction; `{text}` is replaced by the input (without it, the input goes after the prompt) |
| `input` | `selection` (copies the selected text; falls back to the clipboard), `clipboard`, `none` |
| `output` | `replace` (pastes over the selection), `clipboard`, `bar` (also shows it on the `claude-answer` channel) |
| `model` | any model name `claude --model` accepts (`haiku` is fast and cheap) |

It runs the [Claude Code CLI](https://docs.claude.com/en/docs/claude-code) you already use —
`claude -p` with **no tools** and no saved session — so it costs what a short Claude Code prompt costs and
needs no API key in Toque. Sign in once with `claude` → `/login`; if the login expired, the bar says so.
`selection` and `replace` press ⌘C/⌘V in the front app, which needs the Accessibility permission.

## JSON from any URL

```json
{
  "type": "httpJson", "url": "https://api.github.com/repos/Toxblh/MTMR",
  "path": "stargazers_count", "format": "★ {value}", "refreshInterval": 600, "width": 120
}
```

`path` walks objects and arrays (`data.items[0].price`), `decimals` fixes the number of decimals, and
`refreshInterval` is in seconds (at least 10). Toque adds no keys or tokens to the request; for an API that needs one, use a channel and your
own script, so the token stays out of `items.json`.

## Shortcuts

Any button can run a shortcut from the Shortcuts app:

```json
{ "type": "staticButton", "title": "Focus", "action": "shortcut", "shortcut": "Focus On" }
```

Inside `actions` too: `{ "trigger": "longTap", "action": "shortcut", "shortcut": "Lights Off" }`.
