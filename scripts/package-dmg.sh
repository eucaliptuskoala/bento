#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)"
APP="build/Bento.app"
DMG="build/dist/Bento-${VERSION}.dmg"
STAGE="build/dmg-stage"

if [ ! -d "$APP" ]; then
    echo "Missing $APP; run scripts/build-app.sh first" >&2
    exit 1
fi

rm -rf "$STAGE"
mkdir -p "$STAGE" build/dist
cp -R "$APP" "$STAGE/Bento.app"
ln -s /Applications "$STAGE/Applications"

rm -f "$DMG"
hdiutil create \
    -quiet \
    -volname "Bento" \
    -srcfolder "$STAGE" \
    -ov \
    -format UDZO \
    "$DMG"

rm -rf "$STAGE"
echo "Wrote $DMG"
