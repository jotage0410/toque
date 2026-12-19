#!/bin/bash
# Sends a zip, disk image or package to Apple's notary service and waits for the answer.
#
#   scripts/notarize.sh path/to/file
#
# Uses a notarytool keychain profile, so no password goes on the command line here:
#   NOTARY_PROFILE   profile name (default toque-notary)
#   NOTARY_KEYCHAIN  keychain that holds it (optional; CI uses its temporary keychain)
# Create the profile once with:
#   xcrun notarytool store-credentials toque-notary --apple-id <apple id> --team-id <team id>
# (it asks for the app-specific password). On rejection the notary log is printed and the script fails.
# Stapling is the caller's job: xcrun stapler staple <app or dmg>.
set -euo pipefail
# shellcheck source=common.sh
. "$(dirname "$0")/common.sh"

FILE="${1:-}"
[ -f "$FILE" ] || die "usage: scripts/notarize.sh FILE"

PROFILE_ARGS=(--keychain-profile "${NOTARY_PROFILE:-toque-notary}")
if [ -n "${NOTARY_KEYCHAIN:-}" ]; then
  PROFILE_ARGS+=(--keychain "$NOTARY_KEYCHAIN")
fi

note "Notarizing $(basename "$FILE")"
RESULT="$(xcrun notarytool submit "$FILE" "${PROFILE_ARGS[@]}" --wait --timeout 45m --output-format json)" || true

json_field() {
  printf '%s' "$RESULT" | /usr/bin/python3 -c "import json, sys; print(json.load(sys.stdin).get('$1', ''))" 2>/dev/null || true
}
ID="$(json_field id)"
STATUS="$(json_field status)"

if [ "$STATUS" != "Accepted" ]; then
  echo "Notarization result: ${STATUS:-no answer}" >&2
  printf '%s\n' "$RESULT" >&2
  if [ -n "$ID" ]; then
    xcrun notarytool log "$ID" "${PROFILE_ARGS[@]}" >&2 || true
  fi
  die "notarization of $(basename "$FILE") failed"
fi
note "Accepted (submission $ID)"
