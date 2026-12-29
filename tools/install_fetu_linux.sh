#!/usr/bin/env bash
# Устанавливает Fetu на Linux одним запуском: приложение, служба, ярлык меню и
# значок на рабочем столе. Запускается обычным пользователем — права получает
# через pkexec (графическое окно пароля) или sudo.
set -euo pipefail

SCRIPT_PATH="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$(basename "${BASH_SOURCE[0]}")"
if [ "$(id -u)" -ne 0 ]; then
  TARGET_USER="${SUDO_USER:-${USER:-$(id -un)}}"
  if [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] && command -v pkexec >/dev/null 2>&1; then
    exec pkexec env \
      FETU_INSTALL_USER="$TARGET_USER" \
      FETU_INSTALL_DISPLAY="${DISPLAY:-}" \
      FETU_INSTALL_WAYLAND_DISPLAY="${WAYLAND_DISPLAY:-}" \
      FETU_INSTALL_XAUTHORITY="${XAUTHORITY:-}" \
      FETU_INSTALL_DBUS="${DBUS_SESSION_BUS_ADDRESS:-}" \
      FETU_INSTALL_RUNTIME_DIR="${XDG_RUNTIME_DIR:-}" \
      "$SCRIPT_PATH" "$@"
  fi
  if command -v sudo >/dev/null 2>&1; then
    exec sudo env \
      FETU_INSTALL_USER="$TARGET_USER" \
      FETU_INSTALL_DISPLAY="${DISPLAY:-}" \
      FETU_INSTALL_WAYLAND_DISPLAY="${WAYLAND_DISPLAY:-}" \
      FETU_INSTALL_XAUTHORITY="${XAUTHORITY:-}" \
      FETU_INSTALL_DBUS="${DBUS_SESSION_BUS_ADDRESS:-}" \
      FETU_INSTALL_RUNTIME_DIR="${XDG_RUNTIME_DIR:-}" \
      "$SCRIPT_PATH" "$@"
  fi
  echo "Нужны права администратора: запустите через sudo или pkexec." >&2
  exit 1
fi

BUNDLE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_SOURCE="$BUNDLE_DIR"
if [ -d "$BUNDLE_DIR/app" ]; then
  APP_SOURCE="$BUNDLE_DIR/app"
fi
APP_DIR="/opt/fetu/app"
DESKTOP_USER="${FETU_INSTALL_USER:-${SUDO_USER:-}}"
if [ -z "$DESKTOP_USER" ] || [ "$DESKTOP_USER" = "root" ]; then
  DESKTOP_USER="$(logname 2>/dev/null || true)"
fi
if [ -z "$DESKTOP_USER" ] || [ "$DESKTOP_USER" = "root" ]; then
  DESKTOP_USER="$(getent passwd 1000 | cut -d: -f1 || true)"
fi

fail() {
  echo "Ошибка установки: $*" >&2
  if [ -n "${DISPLAY:-}" ] && command -v zenity >/dev/null 2>&1; then
    zenity --error --title="Fetu" --text="$*" >/dev/null 2>&1 || true
  fi
  exit 1
}

if [ ! -x "$APP_SOURCE/fetu" ] && [ ! -x "$APP_SOURCE/AppRun" ]; then
  fail "в архиве нет приложения fetu"
fi
for required in "$BUNDLE_DIR/service/fetu-service" "$BUNDLE_DIR/service/core/sing-box"; do
  [ -e "$required" ] || fail "в архиве нет $required"
done
[ -f "$BUNDLE_DIR/install_service_linux.sh" ] || fail "в архиве нет install_service_linux.sh"

echo "Устанавливаю приложение Fetu в $APP_DIR..."
if pgrep -f "^/opt/fetu/app/fetu" >/dev/null 2>&1; then
  pkill -f "^/opt/fetu/app/fetu" || true
  sleep 1
fi
rm -rf "$APP_DIR"
install -d -m 755 -o root -g root "$APP_DIR"
if [ "$APP_SOURCE" = "$BUNDLE_DIR" ]; then
  for item in fetu lib data AppRun modules NOTICE licenses; do
    if [ -e "$BUNDLE_DIR/$item" ]; then
      cp -a "$BUNDLE_DIR/$item" "$APP_DIR/"
    fi
  done
else
  cp -a "$APP_SOURCE/." "$APP_DIR/"
fi
chown -R root:root "$APP_DIR"
find "$APP_DIR" -type d -exec chmod 755 {} +
find "$APP_DIR" -type f -exec chmod go-w {} +
APP_EXEC="$APP_DIR/fetu"
if [ -x "$APP_DIR/AppRun" ]; then
  APP_EXEC="$APP_DIR/AppRun"
fi
[ -x "$APP_EXEC" ] || fail "не найден запускаемый файл приложения"
chmod 755 "$APP_EXEC"

echo "Устанавливаю и запускаю службу VPN..."
bash "$BUNDLE_DIR/install_service_linux.sh" "$BUNDLE_DIR/service" "$DESKTOP_USER"

ICON_SRC=""
for candidate in \
  "$APP_DIR/data/fetu-icon.png" \
  "$APP_DIR/fetu-icon.png" \
  "$APP_DIR/usr/share/icons/hicolor/128x128/apps/fetu.png"; do
  if [ -f "$candidate" ]; then
    ICON_SRC="$candidate"
    break
  fi
done
if [ -n "$ICON_SRC" ]; then
  install -Dm644 "$ICON_SRC" /usr/share/icons/hicolor/128x128/apps/fetu.png
fi

cat > /usr/share/applications/fetu.desktop <<DESKTOP
[Desktop Entry]
Type=Application
Version=1.0
Name=Fetu
Comment=VPN client
Comment[ru]=VPN-клиент Fetu
Exec=${APP_EXEC}
Icon=fetu
Terminal=false
Categories=Network;VPN;Security;
StartupWMClass=fetu
DESKTOP
chmod 644 /usr/share/applications/fetu.desktop

if [ -n "$DESKTOP_USER" ] && [ "$DESKTOP_USER" != "root" ]; then
  HOME_DIR="$(getent passwd "$DESKTOP_USER" | cut -d: -f6)"
  DESKTOP_DIR=""
  if [ -f "$HOME_DIR/.config/user-dirs.dirs" ]; then
    DESKTOP_DIR="$(sed -n 's/^XDG_DESKTOP_DIR="\(.*\)"$/\1/p' "$HOME_DIR/.config/user-dirs.dirs" | head -1)"
    DESKTOP_DIR="${DESKTOP_DIR/\$HOME/$HOME_DIR}"
  fi
  if [ -z "$DESKTOP_DIR" ] || [ ! -d "$DESKTOP_DIR" ]; then
    DESKTOP_DIR="$HOME_DIR/Desktop"
  fi
  if [ -d "$HOME_DIR" ]; then
    install -d -m 755 -o "$DESKTOP_USER" -g "$(id -gn "$DESKTOP_USER")" "$DESKTOP_DIR"
    install -m 755 -o "$DESKTOP_USER" -g "$(id -gn "$DESKTOP_USER")" \
      /usr/share/applications/fetu.desktop "$DESKTOP_DIR/fetu.desktop"
    if command -v gio >/dev/null 2>&1; then
      runuser -u "$DESKTOP_USER" -- env HOME="$HOME_DIR" \
        gio set "$DESKTOP_DIR/fetu.desktop" metadata::trusted true >/dev/null 2>&1 || true
    fi
  fi
fi
if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database /usr/share/applications >/dev/null 2>&1 || true
fi

echo "Готово: Fetu установлен. Ярлык — в меню и на рабочем столе."

# По возможности сразу запускаем приложение от имени пользователя.
if [ "${FETU_INSTALL_NO_LAUNCH:-0}" != "1" ] && [ -n "$DESKTOP_USER" ] && [ -n "${FETU_INSTALL_DISPLAY:-}" ]; then
  HOME_DIR="$(getent passwd "$DESKTOP_USER" | cut -d: -f6)"
  runuser -u "$DESKTOP_USER" -- env \
    HOME="$HOME_DIR" \
    DISPLAY="$FETU_INSTALL_DISPLAY" \
    XAUTHORITY="${FETU_INSTALL_XAUTHORITY:-$HOME_DIR/.Xauthority}" \
    DBUS_SESSION_BUS_ADDRESS="${FETU_INSTALL_DBUS:-}" \
    XDG_RUNTIME_DIR="${FETU_INSTALL_RUNTIME_DIR:-/run/user/$(id -u "$DESKTOP_USER")}" \
    setsid "$APP_EXEC" </dev/null >/dev/null 2>&1 &
fi
