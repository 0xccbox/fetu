#!/usr/bin/env bash
# Устанавливает fetu-service и sing-box на macOS (launchd daemon) с защищёнными правами.
# Запускать через sudo: sudo tools/install_service_macos.sh [source_dir] [desktop_user]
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
  arm64|aarch64) GO_ARCH="arm64" ;;
  *) echo "Неподдерживаемая архитектура: $ARCH" >&2; exit 1 ;;
esac

SOURCE_DIR="${1:-$REPO_ROOT/service/dist/darwin-$GO_ARCH}"
DESKTOP_USER="${2:-${SUDO_USER:-}}"
TARGET_DIR="/Library/Application Support/FetuService"
DATA_DIR="/Library/Application Support/Fetu"

if [ ! -f "$SOURCE_DIR/fetu-service" ] || [ ! -f "$SOURCE_DIR/core/sing-box" ]; then
  echo "Не найдены fetu-service или core/sing-box в $SOURCE_DIR." >&2
  echo "Сначала соберите: tools/build_service.ps1 -Os darwin -Arch $GO_ARCH" >&2
  exit 1
fi

if [ -x "$TARGET_DIR/fetu-service" ]; then
  "$TARGET_DIR/fetu-service" stop || true
  "$TARGET_DIR/fetu-service" uninstall || true
fi

install -d -m 755 -o root -g wheel "$TARGET_DIR" "$TARGET_DIR/core" "$DATA_DIR"
install -m 755 -o root -g wheel "$SOURCE_DIR/fetu-service" "$TARGET_DIR/fetu-service"
install -m 755 -o root -g wheel "$SOURCE_DIR/core/sing-box" "$TARGET_DIR/core/sing-box"

# Разрешаем наш pf anchor в основном ruleset (идемпотентно, с резервной копией).
PF_CONF="/etc/pf.conf"
PF_ANCHOR_LINE='anchor "com.fetu.killswitch"'
if [ -f "$PF_CONF" ] && ! grep -Fqx "$PF_ANCHOR_LINE" "$PF_CONF"; then
  if [ ! -f "$PF_CONF.fetu-backup" ]; then
    cp -p "$PF_CONF" "$PF_CONF.fetu-backup"
  fi
  printf '
%s
' "$PF_ANCHOR_LINE" >> "$PF_CONF"
fi
if /sbin/pfctl -s info 2>/dev/null | grep -q "Status: Enabled"; then
  /sbin/pfctl -f "$PF_CONF" || true
fi
# Убираем устаревшие правила Kill Switch, оставшиеся после сбоя службы.
/sbin/pfctl -a com.fetu.killswitch -f - < /dev/null >/dev/null 2>&1 || true

if [ -n "$DESKTOP_USER" ] && [ "$DESKTOP_USER" != "root" ]; then
  "$TARGET_DIR/fetu-service" install "$DESKTOP_USER"
else
  "$TARGET_DIR/fetu-service" install
fi
"$TARGET_DIR/fetu-service" start
echo "Демон FetuVpnService установлен и запущен (пользователь: ${DESKTOP_USER:-root})."
