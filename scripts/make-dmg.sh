#!/bin/bash
# Puts Toque.app in a compressed disk image with a shortcut to /Applications.
#
#   scripts/make-dmg.sh path/to/Toque.app path/to/Toque-0.1.0.dmg
#
# The window is the plain Finder window: the app and the Applications shortcut, no background picture.
# Laying out icons needs Finder scripting, which is unreliable on build machines. Signing and notarizing
# the image is the caller's job (see .github/workflows/release.yml).
set -euo pipefail
# shellcheck source=common.sh
. "$(dirname "$0")/common.sh"

APP="${1:-}"
DMG="${2:-}"
[ -d "$APP" ] && [ -n "$DMG" ] || die "usage: scripts/make-dmg.sh APP DMG"

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
ditto "$APP" "$STAGE/$APP_NAME.app"
ln -s /Applications "$STAGE/Applications"

mkdir -p "$(dirname "$DMG")"
rm -f "$DMG"

# hdiutil sometimes fails with "Resource busy" on build machines; a second try usually works.
# macOS 27 marks `hdiutil create` as deprecated in favour of `diskutil image create`; it still works and
# exists on every macOS that builds Toque, so it stays until the runners drop it.
for attempt in 1 2 3; do
  if hdiutil create \
    -volname "$APP_NAME" \
    -srcfolder "$STAGE" \
    -fs HFS+ \
    -format UDZO \
    -imagekey zlib-level=9 \
    -ov \
    "$DMG" >/dev/null; then
    break
  fi
  [ "$attempt" -lt 3 ] || die "hdiutil could not create $DMG"
  echo "hdiutil failed, trying again in 5 s"
  sleep 5
done

hdiutil verify "$DMG" >/dev/null 2>&1 || die "$DMG does not verify"
note "Disk image: $DMG ($(du -h "$DMG" | awk '{ print $1 }'))"
