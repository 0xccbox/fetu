#!/usr/bin/env bash
# Останавливает и удаляет службу FetuVpnService на Linux.
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "Ошибка: запустите скрипт с правами root (sudo)." >&2
  exit 1
fi

TARGET_DIR="/opt/fetu"
if [ -x "$TARGET_DIR/fetu-service" ]; then
  if [ -f "$TARGET_DIR/core/shoes/shoes" ]; then
    if systemctl is-active --quiet FetuVpnService.service; then
      "$TARGET_DIR/fetu-service" stop
    fi
    "$TARGET_DIR/fetu-service" clear-shoes-protection
  else
    "$TARGET_DIR/fetu-service" stop || true
  fi
  "$TARGET_DIR/fetu-service" uninstall || true
fi

rm -rf "$TARGET_DIR" "/var/lib/fetu/service.json" "/var/lib/fetu/install.json"
echo "Служба FetuVpnService удалена."
