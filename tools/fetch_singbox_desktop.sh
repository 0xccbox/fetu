#!/usr/bin/env bash
# Скачивает официальный бинарник Leadaxe/sing-box-lx для Linux/macOS с проверкой SHA-256.
# Использование: tools/fetch_singbox_desktop.sh <linux|darwin> <amd64|arm64> <out_dir>
set -euo pipefail

OS="${1:?usage: fetch_singbox_desktop.sh <linux|darwin> <amd64|arm64> <out_dir>}"
ARCH="${2:?usage: fetch_singbox_desktop.sh <linux|darwin> <amd64|arm64> <out_dir>}"
OUT="${3:?usage: fetch_singbox_desktop.sh <linux|darwin> <amd64|arm64> <out_dir>}"
VERSION="1.14.9-lx.56"

case "$OS-$ARCH" in
  linux-amd64)  HASH="e0d6e8b219337a278ccd546c2a8ef3470bac881ddfd0dffecadb6b85d3a6b715" ;;
  linux-arm64)  HASH="f4be0a4779e470dc2280718f785e5ba71c5ecd2100b335c061446d31e2cb6fda" ;;
  darwin-amd64) HASH="4e57a6482b5bca69c27dbb1ee320dd195ffca73973b9d8c1b0cda14cdc859a88" ;;
  darwin-arm64) HASH="fbb5bded31128f7c8cb4e0351775311d3197fc677f2ad8a112ad12218fb9d62f" ;;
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
