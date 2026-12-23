#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
ACCOUNT="app.remark.Remark"
GENERATE_KEYS="$ROOT_DIR/.build/artifacts/sparkle/Sparkle/bin/generate_keys"
PUBLIC_KEY_FILE="$ROOT_DIR/Resources/sparkle-public-key.txt"

cd "$ROOT_DIR"
if [ ! -x "$GENERATE_KEYS" ]; then
    swift package resolve >/dev/null
fi
if [ ! -x "$GENERATE_KEYS" ]; then
    echo "Sparkle generate_keys를 찾을 수 없습니다." >&2
    exit 1
fi

if ! PUBLIC_KEY="$("$GENERATE_KEYS" --account "$ACCOUNT" -p 2>/dev/null)"; then
    "$GENERATE_KEYS" --account "$ACCOUNT" >/dev/null
    PUBLIC_KEY="$("$GENERATE_KEYS" --account "$ACCOUNT" -p)"
fi

PUBLIC_KEY="$(printf '%s' "$PUBLIC_KEY" | tr -d '[:space:]')"
if [ -z "$PUBLIC_KEY" ]; then
    echo "Sparkle 공개 키를 읽지 못했습니다." >&2
    exit 1
fi

printf '%s\n' "$PUBLIC_KEY" > "$PUBLIC_KEY_FILE"
echo "Sparkle 공개 키: $PUBLIC_KEY"
echo "저장됨: $PUBLIC_KEY_FILE"
echo "개인 키는 이 Mac 키체인의 '$ACCOUNT' 계정에만 있습니다."
