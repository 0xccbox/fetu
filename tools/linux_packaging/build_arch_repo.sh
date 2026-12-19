#!/usr/bin/env bash
# Создаёт базу данных pacman-репозитория Fetu (fetu.db / fetu.db.tar.gz)
# из уже собранного пакета .pkg.tar.zst. Нужен repo-add (пакет pacman в Arch).
set -euo pipefail

PACKAGE="" OUT=""
while [ $# -gt 0 ]; do
  case "$1" in
    --package) PACKAGE="$2"; shift 2 ;;
    --out) OUT="$2"; shift 2 ;;
    *) echo "unknown arg: $1" >&2; exit 2 ;;
  esac
done
[ -n "$PACKAGE" ] && [ -n "$OUT" ] || {
  echo "usage: $0 --package FILE.pkg.tar.zst --out DIR" >&2
  exit 2
}
command -v repo-add >/dev/null 2>&1 || { echo "repo-add not found (install pacman)" >&2; exit 1; }
[ -f "$PACKAGE" ] || { echo "no package: $PACKAGE" >&2; exit 1; }

mkdir -p "$OUT"
PKG_ABS="$(readlink -f "$PACKAGE")"
DB="$OUT/fetu.db.tar.gz"
rm -f "$DB" "$OUT/fetu.db" "$OUT/fetu.files" "$OUT/fetu.files.tar.gz"
repo-add "$DB" "$PKG_ABS" >/dev/null
# repo-add делает fetu.db ссылкой; для GitHub Releases нужны обычные файлы.
rm -f "$OUT/fetu.db"
cp "$DB" "$OUT/fetu.db"
rm -f "$OUT/fetu.files" "$OUT/fetu.files.tar.gz"
echo "Pacman repo ready: $OUT/fetu.db"
