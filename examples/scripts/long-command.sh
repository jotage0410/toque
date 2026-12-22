#!/bin/bash
# Wraps any long command and shows it on the bar while it runs:
#   long-command.sh npm run build
TOQUE="${TOQUE:-$HOME/Library/Application Support/Toque/bin/toque}"
"$TOQUE" set job "$1…" --icon hourglass --state busy
if "$@"; then
  "$TOQUE" set job "$1 ok" --icon checkmark.circle.fill --color "#3CCB7F" --state done --expires 60
else
  code=$?
  "$TOQUE" set job "$1 failed ($code)" --icon xmark.octagon.fill --color "#FF5F57" --state attention --expires 300
  exit $code
fi
