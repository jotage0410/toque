#!/bin/bash
# Prints the CHANGELOG.md section of one version, without its heading, for the release notes.
#
#   scripts/changelog-section.sh 0.1.0
#
# The heading must start with "## [0.1.0]" (Keep a Changelog), for example "## [0.1.0] - 2026-12-20".
# Exits with an error when there is no such section, so a release never goes out without notes.
set -euo pipefail
# shellcheck source=common.sh
. "$(dirname "$0")/common.sh"

VERSION="${1:-}"
[ -n "$VERSION" ] || die "usage: scripts/changelog-section.sh VERSION"
FILE="${CHANGELOG:-$ROOT/CHANGELOG.md}"
[ -f "$FILE" ] || die "no $FILE"

if ! SECTION="$(awk -v heading="## [$VERSION]" '
  /^## / {
    if (found) exit
    if (index($0, heading) == 1) { found = 1; next }
  }
  found { lines[++n] = $0 }
  END {
    if (!found) exit 1
    first = 1
    while (first <= n && lines[first] ~ /^[[:space:]]*$/) first++
    last = n
    while (last >= first && lines[last] ~ /^[[:space:]]*$/) last--
    for (i = first; i <= last; i++) print lines[i]
  }
' "$FILE")"; then
  die "CHANGELOG.md has no '## [$VERSION]' section. Rename [Unreleased] to [$VERSION] before tagging (docs/releasing.md)."
fi

[ -n "$SECTION" ] || die "the '## [$VERSION]' section of CHANGELOG.md is empty"
printf '%s\n' "$SECTION"
