#!/bin/bash
# Builds "Snipping Tool.app" into ./build. "./build.sh install" also copies it to /Applications.
# Optional: VERSION=1.2.3 sets the version, UNIVERSAL=1 builds for Apple silicon and Intel,
# SIGN_ID="…" signs with a certificate instead of ad hoc.
set -euo pipefail
cd "$(dirname "$0")"

if [ "${UNIVERSAL:-0}" = "1" ]; then
    # Apple silicon + Intel in one binary
    swift build -c release --arch arm64 --arch x86_64
    BIN=".build/apple/Products/Release/SnippingTool"
else
    swift build -c release
    BIN=".build/release/SnippingTool"
fi

APP="build/Snipping Tool.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/SnippingTool"
cp Resources/Info.plist "$APP/Contents/Info.plist"
if [ -n "${VERSION:-}" ]; then
    /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$APP/Contents/Info.plist"
fi

if [ ! -f Resources/AppIcon.icns ]; then
    TMP=$(mktemp -d)
    swift scripts/make_icon.swift "$TMP/icon.png"
    mkdir "$TMP/AppIcon.iconset"
    for s in 16 32 128 256 512; do
        sips -z $s $s "$TMP/icon.png" --out "$TMP/AppIcon.iconset/icon_${s}x${s}.png" >/dev/null
        sips -z $((s*2)) $((s*2)) "$TMP/icon.png" --out "$TMP/AppIcon.iconset/icon_${s}x${s}@2x.png" >/dev/null
    done
    iconutil -c icns "$TMP/AppIcon.iconset" -o Resources/AppIcon.icns
    rm -rf "$TMP"
fi
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

# Signing identity: set SIGN_ID to a certificate name to keep the screen-recording permission across builds.
codesign --force --deep --sign "${SIGN_ID:--}" "$APP"
echo "Built: $APP"

if [ "${1:-}" = "install" ]; then
    rm -rf "/Applications/Snipping Tool.app"
    cp -R "$APP" /Applications/
    echo "Installed: /Applications/Snipping Tool.app"
fi
