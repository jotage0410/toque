#!/bin/bash
# Writes a new version and checksum into the Homebrew cask.
#
#   scripts/update-cask.sh 0.1.0 <sha256 of Toque-0.1.0.dmg> [path/to/toque.rb]
#
# The default file is packaging/homebrew/toque.rb, the model kept in this repository. Point it at the copy
# in your tap (Casks/toque.rb) to update that one. The checksum is in SHA256SUMS.txt on the release.
set -euo pipefail
# shellcheck source=common.sh
. "$(dirname "$0")/common.sh"

VERSION="${1:-}"
SHA="${2:-}"
CASK="${3:-$ROOT/packaging/homebrew/toque.rb}"
[ -n "$VERSION" ] && [ -n "$SHA" ] || die "usage: scripts/update-cask.sh VERSION SHA256 [CASK]"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "casks take stable versions only (got $VERSION)"
[[ "$SHA" =~ ^[0-9a-f]{64}$ ]] || die "SHA256 must be 64 lowercase hex characters"
[ -f "$CASK" ] || die "no $CASK"

sed -i '' -E \
  -e "s/^(  version )\"[^\"]*\"/\\1\"$VERSION\"/" \
  -e "s/^(  sha256 )(\"[^\"]*\"|:no_check)/\\1\"$SHA\"/" \
  "$CASK"
grep -q "version \"$VERSION\"" "$CASK" && grep -q "sha256 \"$SHA\"" "$CASK" || die "could not update $CASK"
note "$CASK: $VERSION"
