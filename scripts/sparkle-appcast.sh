#!/bin/bash
# Signs the update archive with Sparkle's EdDSA key and writes appcast.xml next to it.
#
#   scripts/sparkle-appcast.sh <folder> <tag>
#
# <folder> holds only the update: Toque-<version>.zip (the notarized, stapled app) and, optionally,
# Toque-<version>.md with its release notes, which are embedded in the appcast.
#
# Environment:
#   SPARKLE_ED_PRIVATE_KEY  the private key exported with `generate_keys -x` (a GitHub secret; it is
#                           passed to generate_appcast on standard input and never written to disk)
#   SPARKLE_VERSION         Sparkle release whose tools are used (match Sparkle.framework)
#   SPARKLE_SHA256          SHA-256 of Sparkle-<version>.tar.xz from the Sparkle releases page
#   GITHUB_REPOSITORY       owner/name, for the download URLs of the GitHub Release
set -euo pipefail
# shellcheck source=common.sh
. "$(dirname "$0")/common.sh"

FOLDER="${1:-}"
TAG="${2:-}"
[ -d "$FOLDER" ] && [ -n "$TAG" ] || die "usage: scripts/sparkle-appcast.sh FOLDER TAG"
: "${SPARKLE_ED_PRIVATE_KEY:?SPARKLE_ED_PRIVATE_KEY is not set}"
: "${SPARKLE_VERSION:?SPARKLE_VERSION is not set}"
: "${SPARKLE_SHA256:?SPARKLE_SHA256 is not set}"
: "${GITHUB_REPOSITORY:?GITHUB_REPOSITORY is not set (owner/name)}"

FRAMEWORK_VERSION="$(plist_value "$ROOT/Sparkle.framework/Resources/Info.plist" CFBundleShortVersionString)"
if [ -n "$FRAMEWORK_VERSION" ] && [ "$FRAMEWORK_VERSION" != "$SPARKLE_VERSION" ]; then
  echo "warning: Sparkle.framework is $FRAMEWORK_VERSION but the tools are $SPARKLE_VERSION" >&2
fi

TOOLS="$(mktemp -d)"
trap 'rm -rf "$TOOLS"' EXIT
ARCHIVE="$TOOLS/Sparkle-$SPARKLE_VERSION.tar.xz"
curl -fsSL --retry 3 -o "$ARCHIVE" \
  "https://github.com/sparkle-project/Sparkle/releases/download/$SPARKLE_VERSION/Sparkle-$SPARKLE_VERSION.tar.xz"
echo "$SPARKLE_SHA256  $ARCHIVE" | shasum -a 256 -c - >/dev/null || die "Sparkle tools do not match SPARKLE_SHA256"
tar -xJf "$ARCHIVE" -C "$TOOLS"
GENERATE="$TOOLS/bin/generate_appcast"
[ -x "$GENERATE" ] || die "generate_appcast not found in Sparkle $SPARKLE_VERSION"

note "Generating appcast.xml for $TAG"
printf '%s' "$SPARKLE_ED_PRIVATE_KEY" | "$GENERATE" \
  --ed-key-file - \
  --download-url-prefix "https://github.com/$GITHUB_REPOSITORY/releases/download/$TAG/" \
  --link "https://github.com/$GITHUB_REPOSITORY" \
  --embed-release-notes \
  --maximum-deltas 0 \
  -o "$FOLDER/appcast.xml" \
  "$FOLDER"

grep -q 'sparkle:edSignature=' "$FOLDER/appcast.xml" || die "appcast.xml has no EdDSA signature"
note "Appcast: $FOLDER/appcast.xml"
