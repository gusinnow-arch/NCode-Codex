#!/bin/bash
# POSIX tools + stock macOS bash 3.2 and Apple Command Line Tools.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ "$(uname -s)" == Darwin ]] || { echo "Для сборки нужны macOS и Apple Command Line Tools (xcode-select --install)." >&2; exit 2; }
arch=x86_64
out="${BUILD_DIR:-$PWD/build}"; app="$out/NCode.app"
mkdir -p "$out"
stage="$(mktemp -d "$out/.stage.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
contents="$stage/NCode.app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources"
src=()
while IFS= read -r -d '' p; do src+=("$p"); done < <(find Sources -type f -name '*.m' -print0)
(( ${#src[@]} > 0 )) || { echo "No Objective-C sources" >&2; exit 2; }
sdk="$(xcrun --sdk macosx --show-sdk-path)"
export MACOSX_DEPLOYMENT_TARGET=10.13
xcrun --sdk macosx clang -arch "$arch" -isysroot "$sdk" -mmacosx-version-min=10.13 -O2 -fobjc-arc -fblocks -Wall -Werror=unguarded-availability-new -Werror=implicit-function-declaration -ISources -ISources/UI -ISources/Storage -ISources/Engine "${src[@]}" -framework Cocoa -framework QuartzCore -o "$contents/MacOS/NCode"
cp Resources/Info.plist "$contents/Info.plist"
for r in Resources/*; do case "$r" in */Info.plist|*.svg|*.png) continue;; esac; cp -R "$r" "$contents/Resources/"; done
/usr/bin/plutil -lint "$contents/Info.plist"
/usr/bin/codesign --force --sign - --timestamp=none "$stage/NCode.app"
/usr/bin/codesign --verify --strict "$stage/NCode.app"
bash scripts/verify-bundle.sh "$stage/NCode.app"
# Only replace a generated NCode.app; refuse to overwrite unrelated files or a symlink.
if [[ -e "$app" || -L "$app" ]]; then
  [[ ! -L "$app" && -f "$app/Contents/Info.plist" && "$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$app/Contents/Info.plist")" == "io.github.gusinnow-arch.NCode" ]] || { echo "Refusing to overwrite: $app" >&2; exit 2; }
  mv "$app" "$stage/previous"
fi
if ! mv "$stage/NCode.app" "$app"; then [[ ! -d "$stage/previous" ]] || mv "$stage/previous" "$app"; exit 1; fi
echo "$app"
