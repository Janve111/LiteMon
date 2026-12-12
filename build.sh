#!/bin/zsh
set -euo pipefail

cd "${0:A:h}"

APP_DIR="LiteMon.app"
MACOS_DIR="$APP_DIR/Contents/MacOS"
RES_DIR="$APP_DIR/Contents/Resources"
BUILD_TMP="build"

mkdir -p "$MACOS_DIR" "$RES_DIR" "$BUILD_TMP"

echo "[1/3] Compiling C hardware sensor core (-Os)..."
clang -Os -Wall -Wextra -target arm64-apple-macos13.0 \
    -c Sources/Sensors.c \
    -o "$BUILD_TMP/Sensors.o"

echo "[2/3] Compiling AppKit UI & linking LiteMon (-Osize)..."
swiftc -Osize -whole-module-optimization -target arm64-apple-macos13.0 \
    -import-objc-header Sources/Bridge.h \
    Sources/main.swift Sources/SystemBatteryHistory.swift \
    "$BUILD_TMP/Sensors.o" \
    -framework Cocoa \
    -framework IOKit \
    -framework CoreFoundation \
    -Xlinker -dead_strip \
    -o "$MACOS_DIR/LiteMon"

strip -x "$MACOS_DIR/LiteMon"
cp Resources/Info.plist "$APP_DIR/Contents/Info.plist"
if [ -f Resources/AppIcon.icns ]; then
    cp Resources/AppIcon.icns "$RES_DIR/AppIcon.icns"
fi
rm -rf "$BUILD_TMP"

echo "[3/3] Signing app bundle (ad-hoc)..."
codesign --force --deep --sign - "$APP_DIR"

echo "Build complete: $(pwd)/$APP_DIR"
ls -lh "$MACOS_DIR/LiteMon"
