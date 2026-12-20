#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Builds dist/MacTidy.app, signed ad hoc for local use.
set -euo pipefail
cd "$(dirname "$0")/.."
# Raise both for each release. Sparkle compares the build number.
version="0.2.0"
build="4"
strings="$PWD/.build/strings"
mkdir -p "$strings"
swift build -c release -Xswiftc -emit-localized-strings -Xswiftc -emit-localized-strings-path -Xswiftc "$strings"
python3 scripts/check-strings.py "$strings"
app="dist/MacTidy.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
bin="$(swift build -c release --show-bin-path)"
cp "$bin/MacTidy" "$app/Contents/MacOS/MacTidy"
rm -rf "$app/Contents/Resources/MacTidy_TidyArt.bundle"
ditto "$bin/MacTidy_TidyArt.bundle" "$app/Contents/Resources/MacTidy_TidyArt.bundle"
# Sparkle updates the app itself. The binary looks for it in Contents/Frameworks.
mkdir -p "$app/Contents/Frameworks"
rm -rf "$app/Contents/Frameworks/Sparkle.framework"
ditto "$bin/Sparkle.framework" "$app/Contents/Frameworks/Sparkle.framework"
cp .build/artifacts/sparkle/Sparkle/LICENSE "$app/Contents/Resources/Sparkle-LICENSE"
install_name_tool -add_rpath "@executable_path/../Frameworks" "$app/Contents/MacOS/MacTidy"
cp LICENSE NOTICE.md Resources/AppIcon.icns "$app/Contents/Resources/"
xcrun xcstringstool compile --output-directory "$app/Contents/Resources" Localization/Localizable.xcstrings
cat > "$app/Contents/Info.plist" <<P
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
<key>CFBundleShortVersionString</key><string>$version</string>
<key>CFBundleVersion</key><string>$build</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>NSHighResolutionCapable</key><true/>
<key>SUFeedURL</key><string>https://raw.githubusercontent.com/inferno332/MacTidy/main/appcast.xml</string>
<key>SUPublicEDKey</key><string>ItSWHaXi9ohSrBiRJVK/mC6ADYRNI9lykON5tY9xoSg=</string>
</dict></plist>
P
# macOS ties folder permissions to the signature. An ad-hoc signature changes with every build,
# so macOS asks again each time. A fixed local certificate keeps the permissions.
identity="${SIGN_IDENTITY:-MacTidy Dev}"
if ! security find-identity -p codesigning | grep -qF "\"$identity\""; then
  echo "No certificate \"$identity\": signing ad hoc, macOS will ask for permissions again."
  identity="-"
fi
# Sparkle's helpers are signed inside out, before the framework and the app.
sparkle="$app/Contents/Frameworks/Sparkle.framework/Versions/B"
for part in XPCServices/Installer.xpc XPCServices/Downloader.xpc Autoupdate Updater.app ""; do
  codesign --force --sign "$identity" --preserve-metadata=entitlements "$sparkle/$part"
done
codesign --force --sign "$identity" "$app"
echo "Built $app"
