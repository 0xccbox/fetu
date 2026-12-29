#!/usr/bin/env bash
# Собирает универсальный самораспаковывающийся установщик Fetu-<tag>-linux-x64.run
# (работает на Ubuntu, Arch, Fedora и других x64-дистрибутивах без FUSE).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
APP_DIR="" SERVICE="" CORE="" MODULES="" VERSION="" TAG="" OUT=""
while [ $# -gt 0 ]; do
  case "$1" in
    --app) APP_DIR="$2"; shift 2 ;;
    --service) SERVICE="$2"; shift 2 ;;
    --core) CORE="$2"; shift 2 ;;
    --modules) MODULES="$2"; shift 2 ;;
    --version) VERSION="$2"; shift 2 ;;
    --tag) TAG="$2"; shift 2 ;;
    --out) OUT="$2"; shift 2 ;;
    *) echo "unknown arg: $1" >&2; exit 2 ;;
  esac
done
[ -n "$APP_DIR" ] && [ -n "$SERVICE" ] && [ -n "$CORE" ] && [ -n "$VERSION" ] && [ -n "$TAG" ] && [ -n "$OUT" ] || {
  echo "usage: $0 --app DIR --service BIN --core BIN --version X --tag vY --out DIR [--modules DIR]" >&2
  exit 2
}
[ -x "$APP_DIR/fetu" ] || { echo "no launcher $APP_DIR/fetu" >&2; exit 1; }
[ -x "$SERVICE" ] || { echo "no service binary: $SERVICE" >&2; exit 1; }
[ -x "$CORE" ] || { echo "no core binary: $CORE" >&2; exit 1; }

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
PAYLOAD="$WORK/payload"
mkdir -p "$PAYLOAD/app" "$PAYLOAD/service/core"
cp -a "$APP_DIR/." "$PAYLOAD/app/"
if [ -n "$MODULES" ]; then
  [ -x "$MODULES/olcrtc" ] && [ -x "$MODULES/stormdns" ] || { echo "no modules binaries in $MODULES" >&2; exit 1; }
  install -d -m 755 "$PAYLOAD/app/modules"
  install -m 755 "$MODULES/olcrtc" "$MODULES/stormdns" "$PAYLOAD/app/modules/"
fi
install -m 644 "$REPO_ROOT/NOTICE" "$PAYLOAD/app/NOTICE"
install -d -m 755 "$PAYLOAD/app/licenses"
install -m 644 "$REPO_ROOT/assets/licenses/"*.txt "$PAYLOAD/app/licenses/"
chmod 755 "$PAYLOAD/app/fetu"
find "$PAYLOAD/app" -type d -exec chmod 755 {} +
find "$PAYLOAD/app" -type f -exec chmod go-w {} +
install -m 755 "$SERVICE" "$PAYLOAD/service/fetu-service"
install -m 755 "$CORE" "$PAYLOAD/service/core/sing-box"
install -m 755 "$REPO_ROOT/tools/install_fetu_linux.sh" "$PAYLOAD/install_fetu_linux.sh"
install -m 755 "$REPO_ROOT/tools/uninstall_fetu_linux.sh" "$PAYLOAD/uninstall_fetu_linux.sh"
install -m 755 "$REPO_ROOT/tools/install_service_linux.sh" "$PAYLOAD/install_service_linux.sh"
install -m 755 "$REPO_ROOT/tools/uninstall_service_linux.sh" "$PAYLOAD/uninstall_service_linux.sh"

mkdir -p "$OUT"
RUN="$OUT/Fetu-${TAG}-linux-x64.run"
cat > "$RUN" <<'EOF'
#!/bin/sh
set -eu
SELF="$0"
case "$SELF" in
  /*) ;;
  *) SELF="$(pwd)/$SELF" ;;
esac
TMP="$(mktemp -d /tmp/fetu-install.XXXXXX)"
cleanup() { rm -rf "$TMP"; }
trap cleanup EXIT HUP INT TERM
PAYLOAD_LINE="$(awk '/^__FETU_PAYLOAD_BELOW__$/ {print NR + 1; exit}' "$SELF")"
if [ -z "$PAYLOAD_LINE" ]; then
  echo "Повреждён установочный файл: не найден архив." >&2
  exit 1
fi
tail -n +"$PAYLOAD_LINE" "$SELF" | tar -xzf - -C "$TMP"
rc=0
bash "$TMP/install_fetu_linux.sh" "$@" || rc=$?
exit "$rc"
EOF
chmod 755 "$RUN"
# Важно: маркер должен быть последней строкой скрипта; архив дописываем сразу после него.
printf '__FETU_PAYLOAD_BELOW__\n' >> "$RUN"
tar -C "$PAYLOAD" -czf - . >> "$RUN"
chmod 755 "$RUN"
echo "Universal installer ready: $RUN"
