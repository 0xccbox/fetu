#!/bin/sh
# Подключает pacman-репозиторий Fetu и устанавливает пакет fetu по имени.
# Запуск одной командой:
#   curl -fsSL https://github.com/0xccbox/fetu/releases/latest/download/setup_fetu_repo.sh | sudo bash
set -eu

if [ "$(id -u)" -ne 0 ]; then
  echo "Запустите с правами root: curl -fsSL https://github.com/0xccbox/fetu/releases/latest/download/setup_fetu_repo.sh | sudo bash" >&2
  exit 1
fi

REPO_URL="${FETU_REPO_URL:-https://github.com/0xccbox/fetu/releases/latest/download}"
CONF="/etc/pacman.conf"

if ! grep -q '^\[fetu\]' "$CONF"; then
  cp -a "$CONF" "${CONF}.bak-fetu" 2>/dev/null || true
  {
    printf '\n[fetu]\n'
    printf 'SigLevel = Optional TrustAll\n'
    printf 'Server = %s\n' "$REPO_URL"
  } >> "$CONF"
  echo "Репозиторий [fetu] добавлен в $CONF (резервная копия: ${CONF}.bak-fetu)."
else
  echo "Репозиторий [fetu] уже подключён в $CONF."
fi

if command -v pacman >/dev/null 2>&1; then
  pacman -Syu --noconfirm --needed fetu
else
  echo "pacman не найден. Этот скрипт предназначен для Arch Linux." >&2
  exit 1
fi

echo "Fetu установлен. Запускать: fetu (или из меню приложений)."
