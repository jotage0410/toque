# shellcheck shell=bash disable=SC2034
# Shared settings for build.sh and scripts/*.sh. Source it; do not run it.
#
# DERIVED_DATA  Xcode build folder. Default ~/Library/Developer/toque-dd: outside the repository, because
#               a repository in a cloud-synced folder would upload every build.
# OUT_DIR       where apps, zips and disk images land. Default $DERIVED_DATA/dist.

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT="$ROOT/Toque.xcodeproj"
APP_NAME="Toque"
BUNDLE_ID="io.github.jotage0410.Toque"
DERIVED_DATA="${DERIVED_DATA:-$HOME/Library/Developer/toque-dd}"
OUT_DIR="${OUT_DIR:-$DERIVED_DATA/dist}"

die() {
  echo "error: $*" >&2
  exit 1
}

note() {
  echo "==> $*"
}

# xcodebuild with readable output: xcbeautify when it is installed (GitHub annotations on CI),
# otherwise xcodebuild -quiet, which prints only warnings and errors.
xcb() {
  if command -v xcbeautify >/dev/null 2>&1; then
    if [ "${GITHUB_ACTIONS:-}" = "true" ]; then
      xcodebuild "$@" 2>&1 | xcbeautify --renderer github-actions
    else
      xcodebuild "$@" 2>&1 | xcbeautify
    fi
  else
    xcodebuild -quiet "$@"
  fi
}

plist_value() {
  /usr/libexec/PlistBuddy -c "Print :$2" "$1" 2>/dev/null || true
}
