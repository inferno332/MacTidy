#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Builds dist/MacTidy.app, packs it as a zip and a DMG for a GitHub release,
# and writes appcast.xml for Sparkle. Usage: scripts/package.sh [release-notes.html]
set -euo pipefail
cd "$(dirname "$0")/.."
notes="${1:-}"
scripts/build-app.sh
app="dist/MacTidy.app"
plist="$app/Contents/Info.plist"
version=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$plist")
build=$(/usr/libexec/PlistBuddy -c "Print CFBundleVersion" "$plist")
name="MacTidy-$version"
rm -f "dist/$name.zip" "dist/$name.dmg"
ditto -c -k --keepParent "$app" "dist/$name.zip"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
cp -R "$app" "$stage/"
ln -s /Applications "$stage/Applications"
hdiutil create -quiet -volname "MacTidy $version" -srcfolder "$stage" -format UDZO "dist/$name.dmg"
(cd dist && shasum -a 256 "$name.zip" "$name.dmg" > "$name.sha256")

# Sparkle installs the zip. sign_update signs it with the private key in the login Keychain.
signature=$(.build/artifacts/sparkle/Sparkle/bin/sign_update "dist/$name.zip")
release="https://github.com/inferno332/MacTidy/releases"
if [[ -n "$notes" ]]; then
  description=$(cat "$notes")
else
  description="<p><a href=\"$release/tag/v$version\">See what is new in MacTidy $version</a></p>"
fi
cat > appcast.xml <<XML
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>MacTidy</title>
    <item>
      <title>MacTidy $version</title>
      <pubDate>$(LC_ALL=C date -u "+%a, %d %b %Y %H:%M:%S +0000")</pubDate>
      <sparkle:version>$build</sparkle:version>
      <sparkle:shortVersionString>$version</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>14.0</sparkle:minimumSystemVersion>
      <sparkle:fullReleaseNotesLink>$release</sparkle:fullReleaseNotesLink>
      <description><![CDATA[$description]]></description>
      <enclosure url="$release/download/v$version/$name.zip" type="application/octet-stream" $signature/>
    </item>
  </channel>
</rss>
XML
echo "Packed dist/$name.zip and dist/$name.dmg, wrote appcast.xml"
cat "dist/$name.sha256"
