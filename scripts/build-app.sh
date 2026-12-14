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
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$APP/Contents/Frameworks"
cp "$BIN" "$APP/Contents/MacOS/Bento"
cp Resources/Info.plist "$APP/Contents/Info.plist"
if [ -f Resources/AppIcon.icns ]; then
    cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
fi
for lproj in Resources/*.lproj; do
    [ -d "$lproj" ] || continue
    cp -R "$lproj" "$APP/Contents/Resources/"
done

FRAMEWORK="$(dirname "$BIN")/Sparkle.framework"
if [ ! -d "$FRAMEWORK" ]; then
    echo "Missing $FRAMEWORK; run swift build first" >&2
    exit 1
fi
cp -R "$FRAMEWORK" "$APP/Contents/Frameworks/Sparkle.framework"

printf 'APPL????' > "$APP/Contents/PkgInfo"
codesign --force --sign - "$APP"
codesign --verify --deep --strict "$APP"

echo "Built $APP"
