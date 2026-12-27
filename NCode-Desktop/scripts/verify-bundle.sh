#!/bin/bash
set -euo pipefail
app="${1:?Usage: verify-bundle.sh path/to/NCode.app}"
exe="$app/Contents/MacOS/NCode"
[[ -x "$exe" && -s "$app/Contents/Resources/NCode.icns" ]]
[[ "$(/usr/libexec/PlistBuddy -c 'Print LSMinimumSystemVersion' "$app/Contents/Info.plist")" == "10.13" ]]
archs="$(xcrun lipo -archs "$exe")"; [[ "$archs" == x86_64 ]]
min="$(xcrun otool -l "$exe" | awk '/cmd LC_VERSION_MIN_MACOSX/ {old=1} /cmd LC_BUILD_VERSION/ {new=1} old && $1=="version" {print $2; old=0} new && $1=="minos" {print $2; new=0}')"
[[ "$min" == "10.13" || "$min" == "10.13.0" ]] || { echo "Unexpected Mach-O min: $min" >&2; exit 1; }
xcrun otool -L "$exe" | awk 'NR > 1 {print $1; if ($1 !~ "^(/System/Library/|/usr/lib/)") bad=1} END{exit bad}'
/usr/bin/sips -g format "$app/Contents/Resources/NCode.icns"
printf 'Mach-O: %s, min macOS %s (static check; not a 10.13 runtime test).\n' "$archs" "$min"
