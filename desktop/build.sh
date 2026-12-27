#!/bin/bash
set -eu
cd "$(dirname "$0")"
app=NCode.app/Contents
mkdir -p "$app/MacOS" "$app/Resources"
clang -fobjc-arc -arch x86_64 -mmacosx-version-min=10.13 -framework Cocoa -framework WebKit main.m -o "$app/MacOS/NCode"
cp NCode.html "$app/Resources/"
cat > "$app/Info.plist" <<'PLIST'
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>NCode</string>
<key>CFBundleIdentifier</key><string>arch.gusinnow.NCodeDesktop</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>10.13</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
plutil -lint "$app/Info.plist"
codesign --force --sign - NCode.app
ditto -c -k --keepParent NCode.app NCode.zip
