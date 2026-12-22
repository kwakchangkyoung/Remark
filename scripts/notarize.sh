#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_DIR="$ROOT_DIR/build/Remark.app"
DMG_PATH="$ROOT_DIR/build/Remark.dmg"

if [ -z "${REMARK_NOTARY_PROFILE:-}" ] || [ -z "${REMARK_SIGN_IDENTITY:-}" ]; then
    cat <<'GUIDE'
공증 준비가 필요합니다.
1. 키체인에 Developer ID Application 인증서를 설치합니다.
2. xcrun notarytool store-credentials <profile-name> --apple-id <apple-id> --team-id <team-id> 로 인증 정보를 저장합니다.
3. REMARK_SIGN_IDENTITY='Developer ID Application: <이름> (<팀ID>)' 를 설정합니다.
4. REMARK_NOTARY_PROFILE='<profile-name>' 를 설정한 뒤 이 스크립트를 다시 실행합니다.
GUIDE
    exit 1
fi

if [[ "$REMARK_SIGN_IDENTITY" != Developer\ ID\ Application:* ]]; then
    echo "공증에는 Developer ID Application 인증서가 필요합니다: $REMARK_SIGN_IDENTITY" >&2
    exit 1
fi

REMARK_SIGN_IDENTITY="$REMARK_SIGN_IDENTITY" "$ROOT_DIR/scripts/make-dmg.sh"

xcrun notarytool submit "$DMG_PATH" --keychain-profile "$REMARK_NOTARY_PROFILE" --wait
xcrun stapler staple "$DMG_PATH"
spctl -a -vvv "$APP_DIR"

echo "공증과 스테이플 확인 완료: $DMG_PATH"
