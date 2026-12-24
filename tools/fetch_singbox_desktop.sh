#!/usr/bin/env bash
# Скачивает официальный бинарник Leadaxe/sing-box-lx для Linux/macOS с проверкой SHA-256.
# Использование: tools/fetch_singbox_desktop.sh <linux|darwin> <amd64|arm64> <out_dir>
set -euo pipefail

OS="${1:?usage: fetch_singbox_desktop.sh <linux|darwin> <amd64|arm64> <out_dir>}"
ARCH="${2:?usage: fetch_singbox_desktop.sh <linux|darwin> <amd64|arm64> <out_dir>}"
OUT="${3:?usage: fetch_singbox_desktop.sh <linux|darwin> <amd64|arm64> <out_dir>}"
VERSION="1.14.10-lx.60"

case "$OS-$ARCH" in
  linux-amd64)  HASH="0ae6374b201a45af9c45b95afd43692174aafcd97c0bf3a69adf5969324825ed" ;;
  linux-arm64)  HASH="c8ebc5d022588281d6745e7834a80823a95c4e4c7d839a738a409712727a3ed7" ;;
  darwin-amd64) HASH="ed8ab2e2c76b62966d506738ab207e92e1a96a64110119d2112e5d8e170030b4" ;;
  darwin-arm64) HASH="4312a92badb1f5be7ff88c491c030ce974992296fa38f8ebb9d7fdfc8da7cb1b" ;;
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
