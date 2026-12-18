#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Builds dist/MacTidy.app and packs it as a zip and a DMG for a GitHub release.
set -euo pipefail
cd "$(dirname "$0")/.."
scripts/build-app.sh
app="dist/MacTidy.app"
version=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$app/Contents/Info.plist")
name="MacTidy-$version"
rm -f "dist/$name.zip" "dist/$name.dmg"
ditto -c -k --keepParent "$app" "dist/$name.zip"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
cp -R "$app" "$stage/"
ln -s /Applications "$stage/Applications"
hdiutil create -quiet -volname "MacTidy $version" -srcfolder "$stage" -format UDZO "dist/$name.dmg"
(cd dist && shasum -a 256 "$name.zip" "$name.dmg" > "$name.sha256")
echo "Packed dist/$name.zip and dist/$name.dmg"
cat "dist/$name.sha256"
