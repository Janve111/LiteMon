#!/bin/zsh
set -euo pipefail

cd "${0:A:h}"

if [ ! -d "LiteMon.app" ]; then
    ./build.sh
fi

DMG_NAME="LiteMon-macOS-arm64.dmg"
STAGE_DIR="build_dmg_stage"

rm -rf "$STAGE_DIR" "$DMG_NAME"
mkdir -p "$STAGE_DIR"

cp -R "LiteMon.app" "$STAGE_DIR/LiteMon.app"
ln -s /Applications "$STAGE_DIR/Applications"

echo "Packaging $DMG_NAME..."
hdiutil create \
    -volname "LiteMon" \
    -srcfolder "$STAGE_DIR" \
    -ov \
    -format UDZO \
    "$DMG_NAME"

rm -rf "$STAGE_DIR"
ls -lh "$DMG_NAME"
