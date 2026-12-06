#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)"
bash scripts/build-app.sh release

mkdir -p build/dist
rm -f "build/dist/Bento-${VERSION}.zip"
ditto -c -k --norsrc --noextattr --keepParent build/Bento.app "build/dist/Bento-${VERSION}.zip"
bash scripts/package-dmg.sh

echo "Wrote build/dist/Bento-${VERSION}.zip and .dmg"
