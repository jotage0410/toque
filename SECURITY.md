# Security

Toque runs with the Accessibility permission, can run shell commands and scripts that you configure, and
reads files other programs write. Please report anything that could let someone else use those powers.

## Reporting

Use **Security → Report a vulnerability** on the GitHub repository (private vulnerability reporting).
Please do not open a public issue for a security problem. You will get an answer within a week.

## What is in scope

- A way to run code or keystrokes through Toque without the user's own configuration (for example through
  a `toque://` link, a channel file or a shared preset or theme).
- Leaks of data that Toque reads (clipboard, selected text, Claude Code session details).
- Problems in the update path once signed releases exist.

Shared presets can contain shell and AppleScript actions by design: treat a preset from a stranger like a
script from a stranger, and read it before you use it.
