#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ "$(uname -s)" == Darwin ]] || { echo "Native tests require macOS." >&2; exit 2; }
export MACOSX_DEPLOYMENT_TARGET=10.13
tmp="$(mktemp -d "${TMPDIR:-/tmp}/ncode-tests.XXXXXX")"; trap 'rm -rf "$tmp"' EXIT
base=()
while IFS= read -r -d '' p; do base+=("$p"); done < <(find Sources/Engine Sources/Storage -name '*.m' -type f -print0)
sdk="$(xcrun --sdk macosx --show-sdk-path)"
count=0
for suite in Tests/*; do
  [[ -d "$suite" ]] || continue
  if [[ -f "$suite/run.sh" ]]; then bash "$suite/run.sh"; count=$((count+1)); continue; fi
  for test in "$suite"/*.m; do
    [[ -f "$test" ]] || continue; count=$((count+1)); echo "TEST $test"
    xcrun --sdk macosx clang -arch x86_64 -isysroot "$sdk" -mmacosx-version-min=10.13 -fobjc-arc -fblocks -Wall -Werror=unguarded-availability-new -ISources -ISources/Engine -ISources/Storage -ISources/UI "$test" "${base[@]}" -framework Cocoa -framework QuartzCore -o "$tmp/t$count"
    "$tmp/t$count"
  done
done
[[ "$count" -gt 0 ]] || { echo "No native tests found" >&2; exit 1; }
app="${BUILD_DIR:-$PWD/build}/NCode.app"
[[ -x "$app/Contents/MacOS/NCode" ]] || bash scripts/build.sh
bash scripts/verify-bundle.sh "$app"
"$app/Contents/MacOS/NCode" --ui-smoke
echo "PASS $count native test executable(s) and UI smoke."
