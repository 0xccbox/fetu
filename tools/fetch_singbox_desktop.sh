#!/usr/bin/env bash
# Скачивает официальный бинарник Leadaxe/sing-box-lx для Linux/macOS с проверкой SHA-256.
# Использование: tools/fetch_singbox_desktop.sh <linux|darwin> <amd64|arm64> <out_dir>
set -euo pipefail

OS="${1:?usage: fetch_singbox_desktop.sh <linux|darwin> <amd64|arm64> <out_dir>}"
ARCH="${2:?usage: fetch_singbox_desktop.sh <linux|darwin> <amd64|arm64> <out_dir>}"
OUT="${3:?usage: fetch_singbox_desktop.sh <linux|darwin> <amd64|arm64> <out_dir>}"
VERSION="1.14.10-lx.57"

case "$OS-$ARCH" in
  linux-amd64)  HASH="bb48674d408cc0b459e09f78cd173c9e15b3849db5c1f64a0fdd087f6eaf27d1" ;;
  linux-arm64)  HASH="aa9e2dd7f2f80dbb6afe3b6d1e0b1efead4cb1a411f95c4399c8b77e0ae92dd5" ;;
  darwin-amd64) HASH="3abf0a50bfa22a9388cb68cd224bb3e61e30b4124159fc2fd9d0f18db5d3ea3e" ;;
  darwin-arm64) HASH="75ed8082c3e7db82e99c9b71c94f68148c7fc5da099195518db6a57dd31e1d2c" ;;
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
