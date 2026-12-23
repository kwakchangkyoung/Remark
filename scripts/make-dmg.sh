#!/bin/bash
set -euo pipefail

# 사용법: scripts/make-dmg.sh [--skip-build]
# --skip-build는 이미 만든(또는 공증한) build/Remark.app을 그대로 담는다.

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_DIR="$ROOT_DIR/build/Remark.app"
DMG_PATH="$ROOT_DIR/build/Remark.dmg"
STAGE_DIR="$ROOT_DIR/build/dmg-stage"

if [ "${1:-}" != "--skip-build" ]; then
    "$ROOT_DIR/scripts/make-app.sh"
fi
if [ ! -d "$APP_DIR" ]; then
    echo "앱을 찾을 수 없습니다: $APP_DIR" >&2
    exit 1
fi

rm -rf "$STAGE_DIR"
mkdir -p "$STAGE_DIR"
cp -R "$APP_DIR" "$STAGE_DIR/Remark.app"
ln -s /Applications "$STAGE_DIR/Applications"
rm -f "$DMG_PATH"
hdiutil create -volname "Remark" -srcfolder "$STAGE_DIR" -ov -format UDZO "$DMG_PATH" >/dev/null
rm -rf "$STAGE_DIR"

echo "DMG 생성: $DMG_PATH"
du -sh "$DMG_PATH"
