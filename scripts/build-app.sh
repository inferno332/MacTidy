#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Builds dist/MacTidy.app, signed ad hoc for local use.
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release
app="dist/MacTidy.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$(swift build -c release --show-bin-path)/MacTidy" "$app/Contents/MacOS/MacTidy"
cp LICENSE NOTICE.md "$app/Contents/Resources/"
cat > "$app/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>MacTidy</string>
<key>CFBundleIdentifier</key><string>dev.local.mactidy</string>
<key>CFBundleName</key><string>MacTidy</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
P
codesign --force --sign - "$app"
echo "Built $app"
