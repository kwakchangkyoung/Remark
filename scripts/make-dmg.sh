#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_DIR="$ROOT_DIR/build/Remark.app"
DMG_PATH="$ROOT_DIR/build/Remark.dmg"
STAGE_DIR="$ROOT_DIR/build/dmg-stage"

"$ROOT_DIR/scripts/make-app.sh"

rm -rf "$STAGE_DIR"
mkdir -p "$STAGE_DIR"
cp -R "$APP_DIR" "$STAGE_DIR/Remark.app"
ln -s /Applications "$STAGE_DIR/Applications"
rm -f "$DMG_PATH"
hdiutil create -volname "Remark" -srcfolder "$STAGE_DIR" -ov -format UDZO "$DMG_PATH" >/dev/null
rm -rf "$STAGE_DIR"

echo "DMG 생성: $DMG_PATH"
du -sh "$DMG_PATH"
