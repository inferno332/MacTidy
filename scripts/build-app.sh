#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Builds dist/MacTidy.app, signed ad hoc for local use.
set -euo pipefail
cd "$(dirname "$0")/.."
strings="$PWD/.build/strings"
mkdir -p "$strings"
swift build -c release -Xswiftc -emit-localized-strings -Xswiftc -emit-localized-strings-path -Xswiftc "$strings"
python3 scripts/check-strings.py "$strings"
app="dist/MacTidy.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$(swift build -c release --show-bin-path)/MacTidy" "$app/Contents/MacOS/MacTidy"
cp LICENSE NOTICE.md Resources/AppIcon.icns "$app/Contents/Resources/"
xcrun xcstringstool compile --output-directory "$app/Contents/Resources" Localization/Localizable.xcstrings
cat > "$app/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleDevelopmentRegion</key><string>en</string>
<key>CFBundleLocalizations</key><array><string>en</string><string>vi</string></array>
<key>CFBundleExecutable</key><string>MacTidy</string>
<key>CFBundleIdentifier</key><string>dev.local.mactidy</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundleName</key><string>MacTidy</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
P
# macOS ties folder permissions to the signature. An ad-hoc signature changes with every build,
# so macOS asks again each time. A fixed local certificate keeps the permissions.
identity="${SIGN_IDENTITY:-MacTidy Dev}"
if ! security find-identity -p codesigning | grep -qF "\"$identity\""; then
  echo "No certificate \"$identity\": signing ad hoc, macOS will ask for permissions again."
  identity="-"
fi
codesign --force --sign "$identity" "$app"
echo "Built $app"
