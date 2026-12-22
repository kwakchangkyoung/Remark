#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_DIR="$ROOT_DIR/build/Remark.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
EXECUTABLE="$ROOT_DIR/.build/release/Remark"

cd "$ROOT_DIR"
swift build -c release

if [ ! -x "$EXECUTABLE" ]; then
    echo "실행 파일을 찾을 수 없습니다: $EXECUTABLE" >&2
    exit 1
fi

mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
cp "$EXECUTABLE" "$MACOS_DIR/Remark"
strip -x "$MACOS_DIR/Remark" 2>/dev/null
cp "$ROOT_DIR/Resources/viewer.html" "$RESOURCES_DIR/viewer.html"
cp "$ROOT_DIR/Resources/viewer-base.css" "$RESOURCES_DIR/viewer-base.css"
cp "$ROOT_DIR/Resources/viewer-blocks.css" "$RESOURCES_DIR/viewer-blocks.css"
cp "$ROOT_DIR/Resources/viewer-extra.css" "$RESOURCES_DIR/viewer-extra.css"
cp "$ROOT_DIR/Resources/viewer-nav.css" "$RESOURCES_DIR/viewer-nav.css"
cp "$ROOT_DIR/Resources/viewer.js" "$RESOURCES_DIR/viewer.js"
cp "$ROOT_DIR/Resources/viewer-update.js" "$RESOURCES_DIR/viewer-update.js"
cp "$ROOT_DIR/Resources/viewer-toc.js" "$RESOURCES_DIR/viewer-toc.js"
cp "$ROOT_DIR/Resources/viewer-search.js" "$RESOURCES_DIR/viewer-search.js"
cp "$ROOT_DIR/Resources/viewer-diff-core.js" "$RESOURCES_DIR/viewer-diff-core.js"
cp "$ROOT_DIR/Resources/viewer-diff.js" "$RESOURCES_DIR/viewer-diff.js"

cat > "$CONTENTS_DIR/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>ko</string>
    <key>CFBundleDisplayName</key>
    <string>Remark</string>
    <key>CFBundleDocumentTypes</key>
    <array>
        <dict>
            <key>CFBundleTypeName</key>
            <string>Markdown 문서</string>
            <key>CFBundleTypeRole</key>
            <string>Viewer</string>
            <key>LSHandlerRank</key>
            <string>Alternate</string>
            <key>LSItemContentTypes</key>
            <array>
                <string>net.daringfireball.markdown</string>
            </array>
        </dict>
    </array>
    <key>CFBundleExecutable</key>
    <string>Remark</string>
    <key>CFBundleIdentifier</key>
    <string>app.remark.Remark</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Remark</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>0.1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
PLIST

plutil -lint "$CONTENTS_DIR/Info.plist" >/dev/null
codesign --force --sign - "$APP_DIR" >/dev/null

echo "생성됨: $APP_DIR"
du -sh "$APP_DIR"
