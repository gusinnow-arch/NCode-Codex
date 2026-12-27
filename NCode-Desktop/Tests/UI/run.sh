#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
tmp="$(mktemp -d "${TMPDIR:-/tmp}/ncode-window.XXXXXX")"; trap 'status=$?; if [[ -f "$tmp/fixture.log" ]]; then echo "Fixture diagnostic trace:"; cat "$tmp/fixture.log"; fi; rm -rf "$tmp"; exit "$status"' EXIT
[[ -x Tests/UI/fake-app-server ]]
src=()
while IFS= read -r -d '' p; do src+=("$p"); done < <(find Sources -type f -name '*.m' ! -name main.m -print0)
sdk="$(xcrun --sdk macosx --show-sdk-path)"
xcrun --sdk macosx clang -arch x86_64 -isysroot "$sdk" -mmacosx-version-min=10.13 -fobjc-arc -fblocks -Werror=unguarded-availability-new -ISources -ISources/Engine -ISources/Storage -ISources/UI Tests/UI/WindowTests.m "${src[@]}" -framework Cocoa -framework QuartzCore -o "$tmp/window-tests"
NCODE_UI_FIXTURE_LOG="$tmp/fixture.log" "$tmp/window-tests" "$tmp"
