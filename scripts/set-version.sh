#!/bin/bash
# Writes the version of a release into Toque/Info.plist before it is built.
#
#   scripts/set-version.sh 0.1.0 1042
#
# VERSION is what people see (CFBundleShortVersionString). BUILD is the number Sparkle compares
# (CFBundleVersion) and must grow with every release; the release workflow uses 1000 plus the number of
# commits up to the tag, which grows along main and stays above the 4xx build numbers inherited from MTMR.
# On CI the change is thrown away with the checkout; locally, review it before committing.
set -euo pipefail
# shellcheck source=common.sh
. "$(dirname "$0")/common.sh"

VERSION="${1:-}"
BUILD="${2:-}"
[ -n "$VERSION" ] && [ -n "$BUILD" ] || die "usage: scripts/set-version.sh VERSION BUILD"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.]+)?$ ]] || die "VERSION must look like 1.2.3 or 1.2.3-beta.1"
[[ "$BUILD" =~ ^[0-9]+$ ]] || die "BUILD must be a whole number"

PLIST="$ROOT/Toque/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$PLIST"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD" "$PLIST"
note "Toque/Info.plist: version $VERSION, build $BUILD"
