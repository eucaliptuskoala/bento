#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="${1:-release}"
APP="build/Bento.app"

if [ "$(uname -m)" = "arm64" ]; then
    swift build -c "$CONFIG" --product Bento --arch arm64 --arch x86_64
    BIN="$(swift build -c "$CONFIG" --show-bin-path --arch arm64 --arch x86_64)/Bento"
else
    swift build -c "$CONFIG" --product Bento
    BIN="$(swift build -c "$CONFIG" --show-bin-path)/Bento"
fi

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Bento"
cp Resources/Info.plist "$APP/Contents/Info.plist"
if [ -f Resources/AppIcon.icns ]; then
    cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
fi
printf 'APPL????' > "$APP/Contents/PkgInfo"
codesign --force --sign - "$APP"

echo "Built $APP"
