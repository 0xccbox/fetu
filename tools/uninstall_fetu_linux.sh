#!/usr/bin/env bash
# Полностью удаляет Fetu с Linux: приложение, службу, меню и ярлык рабочего стола.
# Пользовательские данные (подписки и правила) не трогает.
set -euo pipefail

SCRIPT_PATH="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$(basename "${BASH_SOURCE[0]}")"
if [ "$(id -u)" -ne 0 ]; then
  TARGET_USER="${SUDO_USER:-${USER:-$(id -un)}}"
  if [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] && command -v pkexec >/dev/null 2>&1; then
    exec pkexec env FETU_INSTALL_USER="$TARGET_USER" "$SCRIPT_PATH" "$@"
  fi
  exec sudo env FETU_INSTALL_USER="$TARGET_USER" "$SCRIPT_PATH" "$@"
fi

BUNDLE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DESKTOP_USER="${FETU_INSTALL_USER:-${SUDO_USER:-}}"
if [ -z "$DESKTOP_USER" ] || [ "$DESKTOP_USER" = "root" ]; then
  DESKTOP_USER="$(getent passwd 1000 | cut -d: -f1 || true)"
fi

if pgrep -f "^/opt/fetu/app/fetu" >/dev/null 2>&1; then
  pkill -f "^/opt/fetu/app/fetu" || true
  sleep 1
fi

if [ -f "$BUNDLE_DIR/uninstall_service_linux.sh" ]; then
  bash "$BUNDLE_DIR/uninstall_service_linux.sh"
elif [ -x /opt/fetu/fetu-service ]; then
  /opt/fetu/fetu-service stop || true
  /opt/fetu/fetu-service uninstall || true
fi
rm -rf /opt/fetu /var/lib/fetu/service.json /var/lib/fetu/install.json
rm -f /usr/share/applications/fetu.desktop
rm -f /usr/share/icons/hicolor/128x128/apps/fetu.png

if [ -n "$DESKTOP_USER" ] && [ "$DESKTOP_USER" != "root" ]; then
  HOME_DIR="$(getent passwd "$DESKTOP_USER" | cut -d: -f6)"
  rm -f "$HOME_DIR/Desktop/fetu.desktop" "$HOME_DIR/Рабочий стол/fetu.desktop"
fi
if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database /usr/share/applications >/dev/null 2>&1 || true
fi
echo "Fetu удалён (пользовательские данные сохранены)."
