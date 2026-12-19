#!/bin/bash
# Temporary keychain for the release workflow. Never run it on your own Mac: it is made for a disposable
# GitHub runner and changes the keychain search list.
#
#   scripts/ci-keychain.sh create   import the Developer ID certificate and store the notary profile
#   scripts/ci-keychain.sh delete   remove the keychain and every temporary file (always runs at the end)
#
# create reads, from the environment (GitHub secrets, never files in the repository):
#   MACOS_CERTIFICATE_P12       the "Developer ID Application" certificate and key, .p12 in base64
#   MACOS_CERTIFICATE_PASSWORD  the password of that .p12
#   NOTARY_APPLE_ID, NOTARY_TEAM_ID, NOTARY_PASSWORD (an app-specific password)
# and writes to $GITHUB_ENV: NOTARY_KEYCHAIN, NOTARY_PROFILE and SIGNING_IDENTITY (the certificate's
# SHA-1 fingerprint, which is public information).
set -euo pipefail
# shellcheck source=common.sh
. "$(dirname "$0")/common.sh"

: "${RUNNER_TEMP:?ci-keychain.sh only runs on GitHub Actions}"
KEYCHAIN="$RUNNER_TEMP/toque-signing.keychain-db"
CERT="$RUNNER_TEMP/toque-certificate.p12"
PROFILE="toque-notary"

create() {
  local missing="" name password identity
  for name in MACOS_CERTIFICATE_P12 MACOS_CERTIFICATE_PASSWORD NOTARY_APPLE_ID NOTARY_TEAM_ID NOTARY_PASSWORD; do
    [ -n "${!name:-}" ] || missing="$missing $name"
  done
  [ -z "$missing" ] || die "missing secrets:$missing"

  password="$(openssl rand -base64 32)"
  security create-keychain -p "$password" "$KEYCHAIN"
  security set-keychain-settings -lut 21600 "$KEYCHAIN"
  security unlock-keychain -p "$password" "$KEYCHAIN"

  printf '%s' "$MACOS_CERTIFICATE_P12" | base64 --decode > "$CERT"
  security import "$CERT" -k "$KEYCHAIN" -f pkcs12 -P "$MACOS_CERTIFICATE_PASSWORD" \
    -T /usr/bin/codesign -T /usr/bin/security >/dev/null
  rm -f "$CERT"
  security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$password" "$KEYCHAIN" >/dev/null

  # First on the search list, so codesign and xcodebuild find the identity; keep the others after it.
  security list-keychains -d user | xargs security list-keychains -d user -s "$KEYCHAIN"

  identity="$(security find-identity -v -p codesigning "$KEYCHAIN" | awk '/"Developer ID Application/ { print $2; exit }')"
  [ -n "$identity" ] || die "the .p12 has no valid \"Developer ID Application\" identity"

  xcrun notarytool store-credentials "$PROFILE" \
    --apple-id "$NOTARY_APPLE_ID" \
    --team-id "$NOTARY_TEAM_ID" \
    --password "$NOTARY_PASSWORD" \
    --keychain "$KEYCHAIN" >/dev/null

  {
    echo "NOTARY_KEYCHAIN=$KEYCHAIN"
    echo "NOTARY_PROFILE=$PROFILE"
    echo "SIGNING_IDENTITY=$identity"
  } >> "${GITHUB_ENV:-/dev/null}"
  note "Signing keychain ready ($identity)"
}

delete() {
  rm -f "$CERT"
  if [ -f "$KEYCHAIN" ]; then
    security delete-keychain "$KEYCHAIN" || true
    note "Signing keychain removed"
  fi
}

case "${1:-}" in
  create) create ;;
  delete) delete ;;
  *) die "usage: scripts/ci-keychain.sh create|delete" ;;
esac
