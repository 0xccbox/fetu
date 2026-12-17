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

# Снимаем правила Kill Switch и убираем ссылку на anchor из /etc/pf.conf.
/sbin/pfctl -a com.fetu.killswitch -f - < /dev/null >/dev/null 2>&1 || true
PF_CONF="/etc/pf.conf"
PF_ANCHOR_LINE='anchor "com.fetu.killswitch"'
if [ -f "$PF_CONF" ] && grep -Fqx "$PF_ANCHOR_LINE" "$PF_CONF"; then
  tmp_conf="$(mktemp)"
  grep -Fvx "$PF_ANCHOR_LINE" "$PF_CONF" > "$tmp_conf" || true
  cat "$tmp_conf" > "$PF_CONF"
  rm -f "$tmp_conf"
  if /sbin/pfctl -s info 2>/dev/null | grep -q "Status: Enabled"; then
    /sbin/pfctl -f "$PF_CONF" || true
  fi
fi
rm -f "$PF_CONF.fetu-backup"

rm -rf "$TARGET_DIR" "$DATA_DIR/service.json" "$DATA_DIR/install.json"
echo "Демон FetuVpnService удалён."
