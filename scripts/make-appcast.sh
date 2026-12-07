#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)"
SPARKLE_VERSION="${SPARKLE_VERSION:-2.10.1}"
TOOLS_DIR="build/sparkle-tools"
GENERATE="$TOOLS_DIR/bin/generate_appcast"
NOTES="${1:-build/dist/release-notes.md}"

if [ ! -f "build/dist/Bento-${VERSION}.zip" ]; then
    echo "Missing build/dist/Bento-${VERSION}.zip; run scripts/package.sh first" >&2
    exit 1
fi

if [ ! -f "$NOTES" ]; then
    echo "Missing release notes at $NOTES" >&2
    exit 1
fi

if [ -z "${SPARKLE_PRIVATE_KEY:-}" ]; then
    echo "Set SPARKLE_PRIVATE_KEY to the private EdDSA key" >&2
    exit 1
fi

if [ ! -x "$GENERATE" ]; then
    mkdir -p "$TOOLS_DIR"
    TMP="$(mktemp -d)"
    trap 'rm -rf "$TMP"' EXIT
    curl -fsSL \
        "https://github.com/sparkle-project/Sparkle/releases/download/${SPARKLE_VERSION}/Sparkle-for-Swift-Package-Manager.zip" \
        -o "$TMP/sparkle.zip"
    unzip -q "$TMP/sparkle.zip" "bin/generate_appcast" -d "$TOOLS_DIR"
    chmod +x "$GENERATE"
fi

APPCAST_DIR="build/appcast"
rm -rf "$APPCAST_DIR"
mkdir -p "$APPCAST_DIR"
cp "build/dist/Bento-${VERSION}.zip" "$APPCAST_DIR/"
cp "$NOTES" "$APPCAST_DIR/Bento-${VERSION}.md"

DOWNLOAD_URL_PREFIX="${APPCAST_DOWNLOAD_URL_PREFIX:-https://github.com/eucaliptuskoala/bento/releases/download/v${VERSION}/}"
PRIVATE_KEY="$(printf '%s' "$SPARKLE_PRIVATE_KEY" | tr -d '\r\n')"

printf '%s' "$PRIVATE_KEY" | "$GENERATE" "$APPCAST_DIR" \
    --ed-key-file - \
    --download-url-prefix "$DOWNLOAD_URL_PREFIX" \
    --embed-release-notes \
    --maximum-deltas 0 \
    --maximum-versions 0

cp "$APPCAST_DIR/appcast.xml" build/dist/appcast.xml
echo "Wrote build/dist/appcast.xml"
