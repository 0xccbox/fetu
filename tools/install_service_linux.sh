#!/usr/bin/env bash
# Устанавливает fetu-service и sing-box на Linux (systemd) с минимальными правами.
# Запускать через sudo: sudo tools/install_service_linux.sh [source_dir] [desktop_user]
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "Ошибка: запустите скрипт с правами root (sudo)." >&2
  exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
ARCH="$(uname -m)"
case "$ARCH" in
  x86_64|amd64) GO_ARCH="amd64" ;;
  aarch64|arm64) GO_ARCH="arm64" ;;
  *) echo "Неподдерживаемая архитектура: $ARCH" >&2; exit 1 ;;
esac

SOURCE_DIR="${1:-$REPO_ROOT/service/dist/linux-$GO_ARCH}"
DESKTOP_USER="${2:-${SUDO_USER:-}}"
TARGET_DIR="/opt/fetu"
DATA_DIR="/var/lib/fetu"

if [ ! -f "$SOURCE_DIR/fetu-service" ] || [ ! -f "$SOURCE_DIR/core/sing-box" ]; then
  echo "Не найдены fetu-service или core/sing-box в $SOURCE_DIR." >&2
  echo "Сначала соберите: tools/build_service.ps1 -Os linux -Arch $GO_ARCH" >&2
  exit 1
fi

assert_protected_path() {
  local path="$1" kind="$2" owner mode
  [[ -e "$path" || -L "$path" ]] || return 0
  if [[ ! -L "$path" ]] &&
    { [[ "$kind" == directory && -d "$path" ]] || [[ "$kind" == file && -f "$path" ]]; } &&
    read -r owner mode < <(stat -c '%u %a' -- "$path") &&
    [[ "$owner" == 0 && "$mode" =~ ^[0-7]{3,4}$ ]] && (( (8#$mode & 022) == 0 )); then
    return 0
  fi
  echo "Требуется путь без ссылок, доступный для записи только root: $path" >&2
  exit 1
}

for directory in / /opt "$TARGET_DIR" "$TARGET_DIR/core" /var /var/lib "$DATA_DIR"; do
  assert_protected_path "$directory" directory
done
assert_protected_path "$TARGET_DIR/fetu-service" file
assert_protected_path "$TARGET_DIR/core/sing-box" file

if [ -x "$TARGET_DIR/fetu-service" ]; then
  "$TARGET_DIR/fetu-service" stop || true
  "$TARGET_DIR/fetu-service" uninstall || true
fi

install -d -m 755 -o root -g root "$TARGET_DIR" "$TARGET_DIR/core" "$DATA_DIR"
install -m 755 -o root -g root "$SOURCE_DIR/fetu-service" "$TARGET_DIR/fetu-service"
install -m 755 -o root -g root "$SOURCE_DIR/core/sing-box" "$TARGET_DIR/core/sing-box"

# Убираем устаревшую таблицу Kill Switch, оставшуюся после сбоя службы.
if command -v nft >/dev/null 2>&1; then
  nft delete table inet fetu >/dev/null 2>&1 || true
fi

if [ -n "$DESKTOP_USER" ] && [ "$DESKTOP_USER" != "root" ]; then
  "$TARGET_DIR/fetu-service" install "$DESKTOP_USER"
else
  "$TARGET_DIR/fetu-service" install
fi
"$TARGET_DIR/fetu-service" start
echo "Служба FetuVpnService установлена и запущена в $TARGET_DIR (пользователь: ${DESKTOP_USER:-root})."
