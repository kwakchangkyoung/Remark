#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_DIR="$ROOT_DIR/build/Remark.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
FRAMEWORKS_DIR="$CONTENTS_DIR/Frameworks"
SWIFT_PRODUCT="$ROOT_DIR/.build/release/Remark"
UNIVERSAL_DIR="$ROOT_DIR/build/universal"
EXECUTABLE="$UNIVERSAL_DIR/Remark"
SPARKLE_ROOT="$ROOT_DIR/.build/artifacts/sparkle/Sparkle/Sparkle.xcframework"
VERSION="${1:-${REMARK_VERSION:-0.1.0}}"

if [[ ! "$VERSION" =~ ^[0-9]+(\.[0-9]+)*$ ]]; then
    echo "버전은 0.1.0처럼 숫자와 점만 사용해야 합니다: $VERSION" >&2
    exit 1
fi

if [ -n "${REMARK_BUILD_NUMBER:-}" ]; then
    BUILD_NUMBER="$REMARK_BUILD_NUMBER"
else
    BUILD_NUMBER="$(git -C "$ROOT_DIR" rev-list --count HEAD 2>/dev/null || echo 1)"
fi
if [[ ! "$BUILD_NUMBER" =~ ^[0-9]+$ ]]; then
    echo "빌드 번호는 단조 증가하는 정수여야 합니다: $BUILD_NUMBER" >&2
    exit 1
fi

cd "$ROOT_DIR"
rm -rf "$UNIVERSAL_DIR"
mkdir -p "$UNIVERSAL_DIR"
for ARCH in x86_64 arm64; do
    swift build -c release --triple "$ARCH-apple-macosx14.0"
    if [ ! -x "$SWIFT_PRODUCT" ]; then
        echo "$ARCH 실행 파일을 찾을 수 없습니다: $SWIFT_PRODUCT" >&2
        exit 1
    fi
    cp "$SWIFT_PRODUCT" "$UNIVERSAL_DIR/Remark-$ARCH"
done
lipo -create "$UNIVERSAL_DIR/Remark-x86_64" "$UNIVERSAL_DIR/Remark-arm64" -output "$EXECUTABLE"
rm -f "$UNIVERSAL_DIR/Remark-x86_64" "$UNIVERSAL_DIR/Remark-arm64"
LIPO_INFO="$(lipo -info "$EXECUTABLE")"
if [[ "$LIPO_INFO" != *x86_64* || "$LIPO_INFO" != *arm64* ]]; then
    echo "유니버설 실행 파일을 만들지 못했습니다: $LIPO_INFO" >&2
    exit 1
fi
echo "유니버설 실행 파일: $LIPO_INFO"

SPARKLE_FRAMEWORK="$(find "$SPARKLE_ROOT" -type d -name Sparkle.framework -print -quit 2>/dev/null)"
if [ -z "$SPARKLE_FRAMEWORK" ]; then
    echo "Sparkle.framework를 찾을 수 없습니다. swift package resolve 결과를 확인하세요." >&2
    exit 1
fi

PUBLIC_KEY_FILE="$ROOT_DIR/Resources/sparkle-public-key.txt"
if [ ! -f "$PUBLIC_KEY_FILE" ]; then
    echo "Sparkle 공개 키가 없습니다. scripts/sparkle-keys.sh를 먼저 실행하세요." >&2
    exit 1
fi
SPARKLE_PUBLIC_KEY="$(tr -d '[:space:]' < "$PUBLIC_KEY_FILE")"
if [ -z "$SPARKLE_PUBLIC_KEY" ]; then
    echo "Sparkle 공개 키 파일이 비어 있습니다: $PUBLIC_KEY_FILE" >&2
    exit 1
fi

SPARKLE_FEED_URL="${REMARK_SPARKLE_FEED_URL:-https://github.com/kwakchangkyoung/Remark/releases/latest/download/appcast.xml}"
SPARKLE_FEED_URL_XML="$(printf '%s' "$SPARKLE_FEED_URL" | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g')"

mkdir -p "$MACOS_DIR" "$RESOURCES_DIR" "$FRAMEWORKS_DIR"
cp "$EXECUTABLE" "$MACOS_DIR/Remark"
strip -x "$MACOS_DIR/Remark" 2>/dev/null
if ! otool -l "$MACOS_DIR/Remark" | grep -q '@executable_path/../Frameworks'; then
    install_name_tool -add_rpath '@executable_path/../Frameworks' "$MACOS_DIR/Remark"
fi

rm -rf "$FRAMEWORKS_DIR/Sparkle.framework"
ditto "$SPARKLE_FRAMEWORK" "$FRAMEWORKS_DIR/Sparkle.framework"

cp "$ROOT_DIR/Resources/AppIcon.icns" "$RESOURCES_DIR/AppIcon.icns"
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

cat > "$CONTENTS_DIR/Info.plist" <<PLIST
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
            <key>CFBundleTypeExtensions</key>
            <array>
                <string>md</string>
                <string>markdown</string>
            </array>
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
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Remark</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>$VERSION</string>
    <key>CFBundleVersion</key>
    <string>$BUILD_NUMBER</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.developer-tools</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHumanReadableCopyright</key>
    <string>Copyright © Remark contributors</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>SUEnableAutomaticChecks</key>
    <true/>
    <key>SUFeedURL</key>
    <string>$SPARKLE_FEED_URL_XML</string>
    <key>SUPublicEDKey</key>
    <string>$SPARKLE_PUBLIC_KEY</string>
    <key>UTImportedTypeDeclarations</key>
    <array>
        <dict>
            <key>UTTypeIdentifier</key>
            <string>net.daringfireball.markdown</string>
            <key>UTTypeDescription</key>
            <string>Markdown 문서</string>
            <key>UTTypeConformsTo</key>
            <array>
                <string>public.plain-text</string>
            </array>
            <key>UTTypeTagSpecification</key>
            <dict>
                <key>public.filename-extension</key>
                <array>
                    <string>md</string>
                    <string>markdown</string>
                </array>
                <key>public.mime-type</key>
                <array>
                    <string>text/markdown</string>
                </array>
            </dict>
        </dict>
    </array>
</dict>
</plist>
PLIST

if [ "${REMARK_TEST_ALLOW_LOCAL_HTTP:-0}" = "1" ]; then
    /usr/libexec/PlistBuddy -c 'Add :NSAppTransportSecurity dict' "$CONTENTS_DIR/Info.plist" 2>/dev/null || true
    /usr/libexec/PlistBuddy -c 'Add :NSAppTransportSecurity:NSAllowsLocalNetworking bool true' "$CONTENTS_DIR/Info.plist"
fi

plutil -lint "$CONTENTS_DIR/Info.plist" >/dev/null

SIGN_IDENTITY="${REMARK_SIGN_IDENTITY:--}"
sign_code() {
    local path="$1"
    shift
    if [ "$SIGN_IDENTITY" = "-" ]; then
        codesign --force --sign - --options runtime --timestamp=none "$@" "$path" >/dev/null
    elif [[ "$SIGN_IDENTITY" == Developer\ ID\ Application:* ]]; then
        codesign --force --sign "$SIGN_IDENTITY" --options runtime --timestamp "$@" "$path" >/dev/null
    else
        codesign --force --sign "$SIGN_IDENTITY" --timestamp=none "$@" "$path" >/dev/null
    fi
}

EMBEDDED_SPARKLE="$FRAMEWORKS_DIR/Sparkle.framework/Versions/B"
for service in "$EMBEDDED_SPARKLE/XPCServices/Installer.xpc" "$EMBEDDED_SPARKLE/XPCServices/Downloader.xpc"; do
    if [ -d "$service" ]; then
        sign_code "$service" --preserve-metadata=entitlements
    fi
done
if [ -f "$EMBEDDED_SPARKLE/Autoupdate" ]; then
    sign_code "$EMBEDDED_SPARKLE/Autoupdate" --preserve-metadata=entitlements
fi
if [ -d "$EMBEDDED_SPARKLE/Updater.app" ]; then
    sign_code "$EMBEDDED_SPARKLE/Updater.app" --preserve-metadata=entitlements
fi
sign_code "$FRAMEWORKS_DIR/Sparkle.framework"
APP_SIGN_ARGS=()
if [ "$SIGN_IDENTITY" = "-" ]; then
    APP_ENTITLEMENTS="$ROOT_DIR/build/remark-adhoc.entitlements"
    cat > "$APP_ENTITLEMENTS" <<'ENTITLEMENTS'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>com.apple.security.cs.disable-library-validation</key>
    <true/>
</dict>
</plist>
ENTITLEMENTS
    APP_SIGN_ARGS+=(--entitlements "$APP_ENTITLEMENTS")
fi
sign_code "$APP_DIR" ${APP_SIGN_ARGS[@]+"${APP_SIGN_ARGS[@]}"}

echo "생성됨: $APP_DIR"
echo "버전: $VERSION ($BUILD_NUMBER)"
du -sh "$APP_DIR"
