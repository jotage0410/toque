#!/bin/bash
# Local builds of Toque. Nothing here needs an Apple Developer account.
# Signed and notarized releases are made on GitHub by .github/workflows/release.yml (docs/releasing.md).
#
#   ./build.sh                 Debug build for this Mac
#   ./build.sh run             Debug build, quit the running Toque, open the new build
#   ./build.sh install         Release build for this Mac, copied to /Applications and opened
#                              (INSTALL_DIR changes the folder)
#   ./build.sh test [args]     unit tests (scheme UnitTests); extra args go to xcodebuild,
#                              for example: ./build.sh test -only-testing:ToqueTests/JSONValueTests
#   ./build.sh release         universal (arm64 + x86_64) Release build, ad hoc signature, zipped
#   ./build.sh dmg             the Release build in a disk image
#   ./build.sh clean           remove the build folder
#
# Environment:
#   DERIVED_DATA   build folder, default ~/Library/Developer/toque-dd (keep it out of cloud-synced folders)
#   OUT_DIR        zips, disk images and test results, default $DERIVED_DATA/dist
#   SIGN_IDENTITY  identity for Debug builds, default "-" (ad hoc). macOS ties the Accessibility permission
#                  to the signature, so an ad hoc build loses it on every rebuild; a self-signed
#                  code signing certificate of your own keeps it.
set -euo pipefail
# shellcheck source=scripts/common.sh
. "$(dirname "$0")/scripts/common.sh"
cd "$ROOT"

DEBUG_APP="$DERIVED_DATA/Build/Products/Debug/$APP_NAME.app"

debug_build() {
  note "Building $APP_NAME (Debug, $(uname -m))"
  xcb build \
    -project "$PROJECT" \
    -scheme "$APP_NAME" \
    -configuration Debug \
    -destination "platform=macOS,arch=$(uname -m)" \
    -derivedDataPath "$DERIVED_DATA" \
    "CODE_SIGN_IDENTITY=${SIGN_IDENTITY:--}" \
    CODE_SIGN_STYLE=Manual \
    DEVELOPMENT_TEAM= \
    "${VERSION_SETTINGS[@]}"
  [ -d "$DEBUG_APP" ] || die "no app at $DEBUG_APP"
  echo "$DEBUG_APP"
}

run_tests() {
  local result="$OUT_DIR/UnitTests.xcresult"
  mkdir -p "$OUT_DIR"
  rm -rf "$result"
  note "Running unit tests ($(uname -m))"
  # The tests are hosted in the app. Without the hardened runtime the ad hoc signed test bundle can be
  # loaded into the ad hoc signed host; release builds keep the hardened runtime.
  xcb test \
    -project "$PROJECT" \
    -scheme UnitTests \
    -destination "platform=macOS,arch=$(uname -m)" \
    -derivedDataPath "$DERIVED_DATA" \
    -resultBundlePath "$result" \
    CODE_SIGN_IDENTITY=- \
    CODE_SIGN_STYLE=Manual \
    DEVELOPMENT_TEAM= \
    ENABLE_HARDENED_RUNTIME=NO \
    "${VERSION_SETTINGS[@]}" \
    "$@"
}

native_release_build() {
  note "Building $APP_NAME (Release, $(uname -m))"
  xcb build \
    -project "$PROJECT" \
    -scheme "$APP_NAME" \
    -configuration Release \
    -destination "platform=macOS,arch=$(uname -m)" \
    -derivedDataPath "$DERIVED_DATA" \
    "CODE_SIGN_IDENTITY=${SIGN_IDENTITY:--}" \
    CODE_SIGN_STYLE=Manual \
    DEVELOPMENT_TEAM= \
    "${VERSION_SETTINGS[@]}"
  local app="$DERIVED_DATA/Build/Products/Release/$APP_NAME.app"
  [ -d "$app" ] || die "no app at $app"
  echo "$app"
}

release_build() {
  "$ROOT/scripts/build-app.sh" | tail -n 1
}

app_version() {
  plist_value "$1/Contents/Info.plist" CFBundleShortVersionString
}

case "${1:-debug}" in
  debug)
    debug_build
    ;;
  run)
    debug_build >/dev/null
    # Two apps cannot own the Touch Bar at once: quit the installed Toque first.
    osascript -e "tell application id \"$BUNDLE_ID\" to quit" >/dev/null 2>&1 || true
    sleep 1
    open "$DEBUG_APP"
    ;;
  install)
    APP="$(native_release_build | tail -n 1)"
    DEST="${INSTALL_DIR:-/Applications}/$APP_NAME.app"
    osascript -e "tell application id \"$BUNDLE_ID\" to quit" >/dev/null 2>&1 || true
    sleep 1
    rm -rf "$DEST"
    ditto "$APP" "$DEST"
    open "$DEST"
    note "Installed $DEST"
    ;;
  test)
    shift
    run_tests "$@"
    ;;
  release)
    APP="$(release_build)"
    ZIP="$OUT_DIR/$APP_NAME-$(app_version "$APP")-adhoc.zip"
    rm -f "$ZIP"
    ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP"
    note "App: $APP"
    note "Zip: $ZIP"
    ;;
  dmg)
    APP="$(release_build)"
    "$ROOT/scripts/make-dmg.sh" "$APP" "$OUT_DIR/$APP_NAME-$(app_version "$APP")-adhoc.dmg"
    ;;
  clean)
    rm -rf "$DERIVED_DATA"
    note "Removed $DERIVED_DATA"
    ;;
  -h | --help | help)
    sed -n '2,18p' "$0" | sed -E 's/^# ?//'
    ;;
  *)
    die "unknown command '$1' (try ./build.sh help)"
    ;;
esac
