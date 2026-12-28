#!/usr/bin/env bash
# Скачивает официальный libbox AAR Leadaxe/sing-box-lx с проверкой SHA-256.
# Использование: tools/fetch_android_libbox.sh [out_file]
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="1.14.11-lx.62"
HASH="69d122d8a1d601c7ccc78a0ccaa2c0b37a1c6022710b089b4a168db59f55c02f"
OUT="${1:-$ROOT/android/app/libs/libbox.aar}"

sha256() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  else
    shasum -a 256 "$1" | awk '{print $1}'
  fi
}

if [ -f "$OUT" ] && [ "$(sha256 "$OUT")" = "$HASH" ]; then
  echo "Хеш libbox $VERSION проверен: $OUT"
  exit 0
fi

URL="https://github.com/Leadaxe/sing-box-lx/releases/download/v${VERSION}/libbox-${VERSION}.aar"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$(dirname "$OUT")"

echo "Скачиваю $URL"
curl -fsSL --connect-timeout 20 --max-time 600 -o "$TMP/libbox.aar" "$URL"
ACTUAL="$(sha256 "$TMP/libbox.aar")"
if [ "$ACTUAL" != "$HASH" ]; then
  echo "SHA-256 libbox не совпал: ожидался $HASH, получен $ACTUAL" >&2
  exit 1
fi
install -m 0644 "$TMP/libbox.aar" "$OUT"
echo "Готово: $OUT"
