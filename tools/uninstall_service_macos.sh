#!/usr/bin/env bash
# Останавливает и удаляет launchd-демон FetuVpnService на macOS.
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "Ошибка: запустите скрипт с правами root (sudo)." >&2
  exit 1
fi

TARGET_DIR="/Library/Application Support/FetuService"
DATA_DIR="/Library/Application Support/Fetu"
if [ -x "$TARGET_DIR/fetu-service" ]; then
  "$TARGET_DIR/fetu-service" stop || true
  "$TARGET_DIR/fetu-service" uninstall || true
fi

rm -rf "$TARGET_DIR" "$DATA_DIR/service.json" "$DATA_DIR/install.json"
echo "Демон FetuVpnService удалён."
