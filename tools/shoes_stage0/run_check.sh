#!/usr/bin/env bash
# Этап 0: офлайн-проверка конфигов-проб через `shoes check`.
# Usage: ./run_check.sh [DIR]     DIR по умолчанию probes/; для заполненных — filled/
set -euo pipefail

VERSION="v0.3.8"
SHA256="83a31e39a622b0a28d74b8c73488bb8aa42b1758251b355685f65c80f484e5a6"  # shoes-x86_64-unknown-linux-musl.tar.gz
ASSET="shoes-x86_64-unknown-linux-musl.tar.gz"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN_DIR="$HERE/.bin"
DIR="${1:-probes}"
case "$DIR" in /*) PROBE_DIR="$DIR" ;; *) PROBE_DIR="$HERE/$DIR" ;; esac

mkdir -p "$BIN_DIR"
if [[ ! -x "$BIN_DIR/shoes" ]]; then
  tmp="$(mktemp -d)"
  echo ">> downloading shoes $VERSION"
  curl -fsSL -o "$tmp/$ASSET" "https://github.com/cfal/shoes/releases/download/$VERSION/$ASSET"
  echo "$SHA256  $tmp/$ASSET" | sha256sum -c - >/dev/null
  tar -xzf "$tmp/$ASSET" -C "$tmp"
  found="$(find "$tmp" -type f -name shoes -perm -u+x | head -n1)"
  [[ -n "$found" ]] || { echo "!! shoes binary not found in archive"; exit 1; }
  mv "$found" "$BIN_DIR/shoes"
  rm -rf "$tmp"
fi

"$BIN_DIR/shoes" --version
echo ">> checking: $PROBE_DIR"
rc=0
for f in "$PROBE_DIR"/*.yaml; do
  [[ -e "$f" ]] || { echo "!! no yaml in $PROBE_DIR"; exit 1; }
  name="$(basename "$f")"
  if out="$("$BIN_DIR/shoes" check "$f" 2>&1)"; then
    echo "  OK    $name"
  else
    echo "  FAIL  $name"
    printf '%s\n' "$out" | sed 's/^/        /'
    rc=1
  fi
done
exit $rc
