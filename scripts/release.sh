#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
ACCOUNT="app.remark.Remark"
PUBLISH=0
VERSION=""
NOTES_SOURCE=""

for argument in "$@"; do
    case "$argument" in
        --publish)
            PUBLISH=1
            ;;
        -* )
            echo "알 수 없는 옵션입니다: $argument" >&2
            exit 1
            ;;
        *)
            if [ -z "$VERSION" ]; then
                VERSION="$argument"
            elif [ -z "$NOTES_SOURCE" ]; then
                NOTES_SOURCE="$argument"
            else
                echo "인자가 너무 많습니다." >&2
                exit 1
            fi
            ;;
    esac
done

if [ -z "$VERSION" ]; then
    echo "사용법: scripts/release.sh <버전> [릴리즈 노트.md] [--publish]" >&2
    exit 1
fi
if [[ ! "$VERSION" =~ ^[0-9]+(\.[0-9]+)*$ ]]; then
    echo "버전은 0.1.0처럼 숫자와 점만 사용해야 합니다: $VERSION" >&2
    exit 1
fi
if [ -n "$NOTES_SOURCE" ] && [ ! -f "$NOTES_SOURCE" ]; then
    echo "릴리즈 노트 파일을 찾을 수 없습니다: $NOTES_SOURCE" >&2
    exit 1
fi

cd "$ROOT_DIR"
if [ -n "$(git status --porcelain --untracked-files=normal)" ]; then
    echo "작업 트리가 깨끗하지 않습니다. 커밋하거나 정리한 뒤 릴리즈하세요." >&2
    git status --short >&2
    exit 1
fi

OUT_DIR="$ROOT_DIR/build/release/$VERSION"
APP_DIR="$ROOT_DIR/build/Remark.app"
ZIP_PATH="$OUT_DIR/Remark-$VERSION.zip"
APPCAST_PATH="$OUT_DIR/appcast.xml"
NOTES_OUTPUT="$OUT_DIR/Remark-$VERSION.md"
# DMG는 이름을 고정해 releases/latest/download/Remark.dmg 링크가 항상 최신 버전을 가리키게 한다.
DMG_PATH="$OUT_DIR/Remark.dmg"
GENERATE_APPCAST="$ROOT_DIR/.build/artifacts/sparkle/Sparkle/bin/generate_appcast"

rm -rf "$OUT_DIR"
mkdir -p "$OUT_DIR"

"$ROOT_DIR/scripts/make-app.sh" "$VERSION"

SIGN_IDENTITY="${REMARK_SIGN_IDENTITY:--}"
if [[ "$SIGN_IDENTITY" == Developer\ ID\ Application:* ]]; then
    if [ -z "${REMARK_NOTARY_PROFILE:-}" ]; then
        echo "Developer ID 공증에는 REMARK_NOTARY_PROFILE이 필요합니다." >&2
        exit 1
    fi
    NOTARY_ZIP="$OUT_DIR/notarize-submit.zip"
    (cd "$ROOT_DIR/build" && ditto -c -k --keepParent Remark.app "$NOTARY_ZIP")
    xcrun notarytool submit "$NOTARY_ZIP" --keychain-profile "$REMARK_NOTARY_PROFILE" --wait
    xcrun stapler staple "$APP_DIR"
    rm -f "$NOTARY_ZIP"
fi

rm -f "$ZIP_PATH"
(cd "$ROOT_DIR/build" && ditto -c -k --keepParent Remark.app "release/$VERSION/Remark-$VERSION.zip")

if [ -n "$NOTES_SOURCE" ]; then
    cp "$NOTES_SOURCE" "$NOTES_OUTPUT"
else
    printf '# Remark %s\n' "$VERSION" > "$NOTES_OUTPUT"
fi

if [ ! -x "$GENERATE_APPCAST" ]; then
    echo "Sparkle generate_appcast를 찾을 수 없습니다." >&2
    exit 1
fi
"$GENERATE_APPCAST" \
    --account "$ACCOUNT" \
    --download-url-prefix "https://github.com/kwakchangkyoung/Remark/releases/download/v$VERSION/" \
    --embed-release-notes \
    -o "$APPCAST_PATH" \
    "$OUT_DIR"

if ! grep -q 'sparkle:edSignature=' "$APPCAST_PATH"; then
    echo "appcast에 EdDSA 서명이 없습니다: $APPCAST_PATH" >&2
    exit 1
fi

# appcast를 만든 뒤에 DMG를 둔다. 먼저 두면 generate_appcast가 DMG도 업데이트 항목으로 잡는다.
"$ROOT_DIR/scripts/make-dmg.sh" --skip-build
mv "$ROOT_DIR/build/Remark.dmg" "$DMG_PATH"
if [[ "$SIGN_IDENTITY" == Developer\ ID\ Application:* ]]; then
    codesign --force --sign "$SIGN_IDENTITY" --timestamp "$DMG_PATH"
    xcrun notarytool submit "$DMG_PATH" --keychain-profile "$REMARK_NOTARY_PROFILE" --wait
    xcrun stapler staple "$DMG_PATH"
fi

print_upload_commands() {
    cat <<COMMANDS
업로드 명령:
  git tag v$VERSION
  git push origin v$VERSION
  gh release create v$VERSION "$ZIP_PATH" "$DMG_PATH" "$APPCAST_PATH" --title "Remark $VERSION" --notes-file "$NOTES_OUTPUT"
COMMANDS
}

echo "릴리즈 산출물:"
ls -lh "$ZIP_PATH" "$DMG_PATH" "$APPCAST_PATH" "$NOTES_OUTPUT"

if [ "$PUBLISH" = "1" ]; then
    git tag "v$VERSION"
    git push origin "v$VERSION"
    gh release create "v$VERSION" "$ZIP_PATH" "$DMG_PATH" "$APPCAST_PATH" --title "Remark $VERSION" --notes-file "$NOTES_OUTPUT"
else
    print_upload_commands
fi
