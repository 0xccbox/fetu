#!/usr/bin/env bash
# Скачивает официальный бинарник Leadaxe/sing-box-lx для Linux/macOS с проверкой SHA-256.
# Использование: tools/fetch_singbox_desktop.sh <linux|darwin> <amd64|arm64> <out_dir>
set -euo pipefail

OS="${1:?usage: fetch_singbox_desktop.sh <linux|darwin> <amd64|arm64> <out_dir>}"
ARCH="${2:?usage: fetch_singbox_desktop.sh <linux|darwin> <amd64|arm64> <out_dir>}"
OUT="${3:?usage: fetch_singbox_desktop.sh <linux|darwin> <amd64|arm64> <out_dir>}"
VERSION="1.14.11-lx.62"

case "$OS-$ARCH" in
  linux-amd64)  HASH="29db62f4869367ae1efad0dba46925475d4d76bd02ba8325a3ecc92d18afbbb8" ;;
  linux-arm64)  HASH="b360bf9c53ed05ee8a61f90e211d1ed745268029be48e16d8585ac3d1487a7f1" ;;
  darwin-amd64) HASH="7b1671b0a94162ca058b38d3c6de4dad2547f734e48b90ec5b4297b33b1ffbe3" ;;
  darwin-arm64) HASH="1f9d63fe170b1eb44578c1ec7b245d48fb9af9f7c9748d102f704e02c0958696" ;;
  *) echo "Unsupported platform: $OS-$ARCH" >&2; exit 1 ;;
esac

sha256() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  else
    shasum -a 256 "$1" | awk '{print $1}'
  fi
}

NAME="sing-box-${VERSION}-${OS}-${ARCH}"
URL="https://github.com/Leadaxe/sing-box-lx/releases/download/v${VERSION}/${NAME}.tar.gz"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "Downloading $URL"
curl -fsSL --connect-timeout 20 --max-time 600 -o "$TMP/${NAME}.tar.gz" "$URL"
ACTUAL="$(sha256 "$TMP/${NAME}.tar.gz")"
if [ "$ACTUAL" != "$HASH" ]; then
  echo "SHA-256 mismatch for ${NAME}.tar.gz: expected $HASH, got $ACTUAL" >&2
  exit 1
fi
tar -xzf "$TMP/${NAME}.tar.gz" -C "$TMP"
SRC="$TMP/${NAME}/sing-box"
if [ ! -f "$SRC" ]; then
  echo "sing-box binary not found in archive: $SRC" >&2
  exit 1
fi
mkdir -p "$OUT"
install -m 0755 "$SRC" "$OUT/sing-box"
echo "Core ready: $OUT/sing-box"
