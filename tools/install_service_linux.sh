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

SHOES_SOURCE="$SOURCE_DIR/core/shoes"
SHOES_TARGET="$TARGET_DIR/core/shoes"
shoes_docs=(
  LICENSE THIRD_PARTY_NOTICES.md SOURCE.txt 0001-stdin.patch
  licenses/MPL-2.0.txt licenses/dependencies.txt licenses/gotatun-CLOUDFLARE.txt licenses/musl-1.2.5.txt
  licenses/rust-1.100.0-COPYRIGHT-library.html licenses/rust-1.100.0-compiler-builtins.txt
  licenses/rust-1.100.0-sysroot-supplement.txt
)
with_shoes=false
if [[ -e "$SHOES_SOURCE" || -L "$SHOES_SOURCE" ]]; then
  with_shoes=true
  for directory in "$SHOES_SOURCE" "$SHOES_SOURCE/licenses"; do
    if [[ ! -d "$directory" || -L "$directory" ]]; then
      echo "Некорректный каталог пакета shoes: $directory" >&2
      exit 1
    fi
  done
  for file in shoes "${shoes_docs[@]}"; do
    if [[ ! -f "$SHOES_SOURCE/$file" || ! -s "$SHOES_SOURCE/$file" || -L "$SHOES_SOURCE/$file" ]]; then
      echo "В пакете shoes отсутствует или повреждён файл core/shoes/$file." >&2
      exit 1
    fi
  done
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
if $with_shoes; then
  assert_protected_path "$SHOES_TARGET" directory
  assert_protected_path "$SHOES_TARGET/licenses" directory
  for file in shoes "${shoes_docs[@]}"; do
    assert_protected_path "$SHOES_TARGET/$file" file
  done
fi

if [ -x "$TARGET_DIR/fetu-service" ]; then
  "$TARGET_DIR/fetu-service" stop || true
  "$TARGET_DIR/fetu-service" uninstall || true
fi

install -d -m 755 -o root -g root "$TARGET_DIR" "$TARGET_DIR/core" "$DATA_DIR"
install -m 755 -o root -g root "$SOURCE_DIR/fetu-service" "$TARGET_DIR/fetu-service"
install -m 755 -o root -g root "$SOURCE_DIR/core/sing-box" "$TARGET_DIR/core/sing-box"
if $with_shoes; then
  install -d -m 755 -o root -g root "$SHOES_TARGET" "$SHOES_TARGET/licenses"
  install -m 755 -o root -g root "$SHOES_SOURCE/shoes" "$SHOES_TARGET/shoes"
  for file in "${shoes_docs[@]}"; do
    install -m 644 -o root -g root "$SHOES_SOURCE/$file" "$SHOES_TARGET/$file"
  done
  if ! "$TARGET_DIR/fetu-service" verify-shoes; then
    echo 'Не удалось проверить установленный модуль shoes. Используйте shoes и fetu-service из одной сборки.' >&2
    exit 1
  fi
fi

if [ -n "$DESKTOP_USER" ] && [ "$DESKTOP_USER" != "root" ]; then
  "$TARGET_DIR/fetu-service" install "$DESKTOP_USER"
else
  "$TARGET_DIR/fetu-service" install
fi
"$TARGET_DIR/fetu-service" start
echo "Служба FetuVpnService установлена и запущена в $TARGET_DIR (пользователь: ${DESKTOP_USER:-root})."
