#!/bin/sh
# Помощник пакетов Fetu: регистрирует пользователя в службе VPN,
# создаёт ярлык на рабочем столе и аккуратно всё убирает при удалении.
set -eu

TARGET_DIR="/opt/fetu"
DATA_DIR="/var/lib/fetu"
SERVICE="$TARGET_DIR/fetu-service"

has_systemd() {
  [ -d /run/systemd/system ] && command -v systemctl >/dev/null 2>&1
}

detect_user() {
  if [ -n "${FETU_USER:-}" ]; then
    echo "$FETU_USER"
    return 0
  fi
  for home in /home/*; do
    [ -d "$home" ] || continue
    name=$(basename "$home")
    uid=$(id -u "$name" 2>/dev/null || true)
    [ -n "$uid" ] || continue
    [ "$uid" -ge 1000 ] && [ "$uid" -lt 60000 ] || continue
    shell=$(getent passwd "$name" | cut -d: -f7)
    case "$shell" in
      */nologin|*/false|"") continue ;;
    esac
    if [ -d "$home/.config" ] || [ -d "$home/Desktop" ] || [ -d "$home/Рабочий стол" ]; then
      echo "$name"
      return 0
    fi
  done
  getent passwd | awk -F: '$3 >= 1000 && $3 < 60000 && $7 !~ /(nologin|false)$/ {print $1; exit}'
}

user_home() {
  getent passwd "$1" | cut -d: -f6
}

desktop_shortcut_create() {
  user="$1"
  [ -n "$user" ] || return 0
  [ "$user" != "root" ] || return 0
  home=$(user_home "$user")
  [ -d "$home" ] || return 0
  desktop_dir=""
  if [ -f "$home/.config/user-dirs.dirs" ]; then
    desktop_dir=$(sed -n 's/^XDG_DESKTOP_DIR="\(.*\)"$/\1/p' "$home/.config/user-dirs.dirs" | head -1)
    desktop_dir=$(printf '%s' "$desktop_dir" | sed "s|\$HOME|$home|g")
  fi
  if [ -z "$desktop_dir" ] || [ ! -d "$desktop_dir" ]; then
    desktop_dir="$home/Desktop"
  fi
  [ -d "$desktop_dir" ] || return 0
  group=$(id -gn "$user")
  install -m 755 -o "$user" -g "$group" /usr/share/applications/fetu.desktop "$desktop_dir/fetu.desktop" 2>/dev/null || return 0
  if command -v runuser >/dev/null 2>&1 && command -v gio >/dev/null 2>&1; then
    runuser -u "$user" -- env HOME="$home" gio set "$desktop_dir/fetu.desktop" metadata::trusted true >/dev/null 2>&1 || true
  fi
}

desktop_shortcut_remove() {
  user="$1"
  [ -n "$user" ] || return 0
  [ "$user" != "root" ] || return 0
  home=$(user_home "$user")
  [ -d "$home" ] || return 0
  rm -f "$home/Desktop/fetu.desktop" "$home/Рабочий стол/fetu.desktop" 2>/dev/null || true
  if [ -f "$home/.config/user-dirs.dirs" ]; then
    desktop_dir=$(sed -n 's/^XDG_DESKTOP_DIR="\(.*\)"$/\1/p' "$home/.config/user-dirs.dirs" | head -1)
    desktop_dir=$(printf '%s' "$desktop_dir" | sed "s|\$HOME|$home|g")
    [ -n "$desktop_dir" ] && rm -f "$desktop_dir/fetu.desktop" 2>/dev/null || true
  fi
}

stop_service() {
  if has_systemd && [ -x "$SERVICE" ]; then
    "$SERVICE" stop >/dev/null 2>&1 || true
  fi
}

remove_service() {
  if has_systemd && [ -x "$SERVICE" ]; then
    "$SERVICE" stop >/dev/null 2>&1 || true
    "$SERVICE" uninstall >/dev/null 2>&1 || true
    systemctl daemon-reload >/dev/null 2>&1 || true
  fi
  rm -rf "$DATA_DIR" 2>/dev/null || true
}

install_all() {
  install -d -m 755 -o root -g root "$TARGET_DIR" "$TARGET_DIR/core" "$DATA_DIR" 2>/dev/null || true
  user=$(detect_user || true)
  if has_systemd && [ -x "$SERVICE" ]; then
    systemctl daemon-reload >/dev/null 2>&1 || true
    if [ -x "$TARGET_DIR/fetu-service" ]; then
      "$SERVICE" stop >/dev/null 2>&1 || true
      "$SERVICE" uninstall >/dev/null 2>&1 || true
    fi
    if [ -n "$user" ] && [ "$user" != "root" ]; then
      "$SERVICE" install "$user" >/dev/null 2>&1 || true
    else
      "$SERVICE" install >/dev/null 2>&1 || true
    fi
    "$SERVICE" start >/dev/null 2>&1 || true
    systemctl daemon-reload >/dev/null 2>&1 || true
  fi
  [ -n "$user" ] && desktop_shortcut_create "$user"
}

cleanup_all() {
  user=$(detect_user || true)
  stop_service
  remove_service
  for home in /home/*; do
    [ -d "$home" ] || continue
    name=$(basename "$home")
    desktop_shortcut_remove "$name"
  done
  [ -n "$user" ] && desktop_shortcut_remove "$user"
}

case "${1:-}" in
  install|configure) install_all ;;
  stop) stop_service ;;
  cleanup|remove) cleanup_all ;;
  *) echo "usage: $0 install|stop|cleanup" >&2; exit 2 ;;
esac
