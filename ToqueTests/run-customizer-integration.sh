#!/bin/bash
# Run the native window regressions from a disposable build with its own entry point.
set -euo pipefail

repo_dir="$(cd "$(dirname "$0")/.." && pwd)"
test_dir="$(mktemp -d "${TMPDIR:-/tmp}/mtmr-customizer-tests.XXXXXX")"
trap 'rm -rf "$test_dir"' EXIT

for entry in Toque Toque.xcodeproj ToqueTests Resources Sparkle.framework; do
    ditto "$repo_dir/$entry" "$test_dir/$entry"
done
# Each fixture owns its @main and runs in a fresh process.
for fixture in "$repo_dir"/ToqueTests/*Integration.swift; do
    sed '/^@NSApplicationMain$/d' "$repo_dir/Toque/AppDelegate.swift" > "$test_dir/Toque/AppDelegate.swift"
    cat "$fixture" >> "$test_dir/Toque/AppDelegate.swift"

    cd "$test_dir"
    xcodebuild build -project Toque.xcodeproj -scheme Toque -configuration Debug -quiet \
        -destination "platform=macOS,arch=$(uname -m)" -derivedDataPath Build \
        DEVELOPMENT_TEAM="" CODE_SIGN_IDENTITY="" PRODUCT_BUNDLE_IDENTIFIER="local.Toque.CustomizerTests"
    mkdir -p Presets
    Build/Build/Products/Debug/Toque.app/Contents/MacOS/Toque "$test_dir/Presets"
done
