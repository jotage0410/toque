#!/bin/bash
# Builds a universal (arm64 + x86_64) Release Toque.app into $OUT_DIR.
#
#   scripts/build-app.sh
#       Ad hoc signature. Runs on the Mac that built it; needs no Apple account. Downloaded copies are
#       blocked by Gatekeeper until the user allows them (docs/releasing.md).
#
#   SIGNING=developer-id TEAM_ID=ABCDE12345 scripts/build-app.sh
#       Developer ID signature with the hardened runtime, ready for notarization. The "Developer ID
#       Application" certificate of that team must be in a keychain on the search list.
#
# The last line printed is the path of the app.
set -euo pipefail
# shellcheck source=common.sh
. "$(dirname "$0")/common.sh"

SIGNING="${SIGNING:-adhoc}"
ARCHIVE="$DERIVED_DATA/Toque.xcarchive"
PLIST="$ROOT/Toque/Info.plist"
APP="$OUT_DIR/$APP_NAME.app"

case "$SIGNING" in
  adhoc)
    # No hardened runtime: it only matters for notarization, and its library validation can refuse an
    # ad hoc signed Sparkle.framework inside an ad hoc signed app.
    SIGN_SETTINGS=(CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= ENABLE_HARDENED_RUNTIME=NO)
    ;;
  developer-id)
    [ -n "${TEAM_ID:-}" ] || die "SIGNING=developer-id needs TEAM_ID"
    SIGN_SETTINGS=(
      "CODE_SIGN_IDENTITY=Developer ID Application"
      CODE_SIGN_STYLE=Manual
      "DEVELOPMENT_TEAM=$TEAM_ID"
      ENABLE_HARDENED_RUNTIME=YES
      CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO
      "OTHER_CODE_SIGN_FLAGS=--timestamp"
    )
    ;;
  *)
    die "SIGNING must be adhoc or developer-id (got '$SIGNING')"
    ;;
esac

# The Release configuration still has a build phase that adds one to CFBundleVersion in the tracked
# Info.plist (left over from MTMR's release script). Versions now come from scripts/set-version.sh, so put
# the file back the way it was and keep the working tree clean.
ORIGINAL_BUILD="$(plist_value "$PLIST" CFBundleVersion)"
restore_build_number() {
  local now
  now="$(plist_value "$PLIST" CFBundleVersion)"
  if [ -n "$ORIGINAL_BUILD" ] && [ "$now" != "$ORIGINAL_BUILD" ]; then
    /usr/libexec/PlistBuddy -c "Set :CFBundleVersion $ORIGINAL_BUILD" "$PLIST"
  fi
}
trap restore_build_number EXIT

mkdir -p "$OUT_DIR"
rm -rf "$ARCHIVE" "$APP"

note "Archiving $APP_NAME (Release, arm64 + x86_64, $SIGNING)"
xcb archive \
  -project "$PROJECT" \
  -scheme "$APP_NAME" \
  -configuration Release \
  -destination "generic/platform=macOS" \
  -archivePath "$ARCHIVE" \
  -derivedDataPath "$DERIVED_DATA" \
  ARCHS="arm64 x86_64" \
  ONLY_ACTIVE_ARCH=NO \
  "${SIGN_SETTINGS[@]}"

if [ "$SIGNING" = "developer-id" ]; then
  OPTIONS="$(mktemp -d)/export-options.plist"
  cp "$ROOT/export-options.plist" "$OPTIONS"
  /usr/libexec/PlistBuddy -c "Add :teamID string $TEAM_ID" "$OPTIONS"
  note "Exporting with Developer ID"
  xcb -exportArchive \
    -archivePath "$ARCHIVE" \
    -exportOptionsPlist "$OPTIONS" \
    -exportPath "$OUT_DIR"
  rm -f "$OPTIONS"
else
  ditto "$ARCHIVE/Products/Applications/$APP_NAME.app" "$APP"
fi

[ -d "$APP" ] || die "no $APP_NAME.app in $OUT_DIR"

ARCHS="$(lipo -archs "$APP/Contents/MacOS/$APP_NAME")"
case "$ARCHS" in
  *arm64*x86_64* | *x86_64*arm64*) ;;
  *) die "expected a universal binary, got: $ARCHS" ;;
esac

codesign --verify --deep --strict --verbose=2 "$APP"
if [ "$SIGNING" = "developer-id" ]; then
  codesign --display --verbose=2 "$APP" 2>&1 | grep -q 'flags=.*runtime' \
    || die "the app is not signed with the hardened runtime"
fi

INFO="$APP/Contents/Info.plist"
note "$APP_NAME $(plist_value "$INFO" CFBundleShortVersionString) ($(plist_value "$INFO" CFBundleVersion)), macOS $(plist_value "$INFO" LSMinimumSystemVersion)+, $ARCHS"
echo "$APP"
