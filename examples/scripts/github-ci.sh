#!/bin/bash
# Shows the latest GitHub Actions run of the current repository on a "ci" channel.
# Needs the GitHub CLI (gh). Run it from a repository, by hand, from cron or from launchd:
#   */5 * * * * cd ~/code/my-repo && ~/Library/Application\ Support/Toque/examples/github-ci.sh
set -euo pipefail
TOQUE="${TOQUE:-$HOME/Library/Application Support/Toque/bin/toque}"
read -r status conclusion name < <(gh run list --limit 1 --json status,conclusion,workflowName \
  --jq '.[0] | "\(.status) \(.conclusion // "-") \(.workflowName | gsub(" "; "_"))"')
name="${name//_/ }"
case "$status/$conclusion" in
  completed/success) "$TOQUE" set ci "$name" --icon checkmark.circle.fill --color "#3CCB7F" --state done ;;
  completed/*)       "$TOQUE" set ci "$name: $conclusion" --icon xmark.octagon.fill --color "#FF5F57" --state attention ;;
  *)                 "$TOQUE" set ci "$name…" --icon arrow.triangle.2.circlepath --state busy ;;
esac
