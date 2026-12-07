#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

BIN=".build/debug/Bento"
if [ ! -x "$BIN" ]; then
    echo "Build Bento first: swift build" >&2
    exit 1
fi

OUT="build/icon"
ICONSET="$OUT/AppIcon.iconset"
rm -rf "$OUT"
mkdir -p "$ICONSET"

"$BIN" --render-icon "$OUT"

for size in 16 32 128 256 512; do
    sips -z "$size" "$size" "$OUT/AppIcon-1024.png" \
        --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
    double=$((size * 2))
    sips -z "$double" "$double" "$OUT/AppIcon-1024.png" \
        --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
done

iconutil -c icns "$ICONSET" -o Resources/AppIcon.icns
mkdir -p docs
sips -z 512 512 "$OUT/AppIcon-1024.png" --out docs/icon.png >/dev/null
echo "Wrote Resources/AppIcon.icns and docs/icon.png"
