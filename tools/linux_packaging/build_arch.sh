#!/usr/bin/env bash
# Собирает пакет Arch Linux (pacman): fetu-<version>-1-x86_64.pkg.tar.zst
# Нужны tar и zstd (есть в Arch и в контейнере archlinux).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
APP_DIR="" SERVICE="" CORE="" MODULES="" VERSION="" TAG="" OUT="" ICON=""
while [ $# -gt 0 ]; do
  case "$1" in
    --app) APP_DIR="$2"; shift 2 ;;
    --service) SERVICE="$2"; shift 2 ;;
    --core) CORE="$2"; shift 2 ;;
    --modules) MODULES="$2"; shift 2 ;;
    --version) VERSION="$2"; shift 2 ;;
    --tag) TAG="$2"; shift 2 ;;
    --out) OUT="$2"; shift 2 ;;
    --icon) ICON="$2"; shift 2 ;;
    *) echo "unknown arg: $1" >&2; exit 2 ;;
  esac
done
[ -n "$APP_DIR" ] && [ -n "$SERVICE" ] && [ -n "$CORE" ] && [ -n "$VERSION" ] && [ -n "$TAG" ] && [ -n "$OUT" ] || {
  echo "usage: $0 --app DIR --service BIN --core BIN --version X --tag vY --out DIR [--icon PNG] [--modules DIR]" >&2
  exit 2
}
command -v zstd >/dev/null 2>&1 || { echo "zstd not found" >&2; exit 1; }
[ -x "$APP_DIR/fetu" ] || { echo "no executable fetu in $APP_DIR" >&2; exit 1; }
[ -x "$SERVICE" ] || { echo "no service binary: $SERVICE" >&2; exit 1; }
[ -x "$CORE" ] || { echo "no core binary: $CORE" >&2; exit 1; }
ICON="${ICON:-$REPO_ROOT/assets/brand/fetu-icon.png}"
[ -f "$ICON" ] || { echo "no icon: $ICON" >&2; exit 1; }

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
ROOT="$WORK/pkg"
mkdir -p "$ROOT/opt/fetu/app" "$ROOT/opt/fetu/core" \
  "$ROOT/usr/share/applications" "$ROOT/usr/share/icons/hicolor/128x128/apps"
cp -a "$APP_DIR/." "$ROOT/opt/fetu/app/"
if [ -n "$MODULES" ]; then
  [ -x "$MODULES/olcrtc" ] && [ -x "$MODULES/stormdns" ] || { echo "no modules binaries in $MODULES" >&2; exit 1; }
  install -d -m 755 "$ROOT/opt/fetu/app/modules"
  install -m 755 "$MODULES/olcrtc" "$MODULES/stormdns" "$ROOT/opt/fetu/app/modules/"
fi
install -m 644 "$REPO_ROOT/NOTICE" "$ROOT/opt/fetu/app/NOTICE"
install -d -m 755 "$ROOT/opt/fetu/app/licenses"
install -m 644 "$REPO_ROOT/assets/licenses/"*.txt "$ROOT/opt/fetu/app/licenses/"
chmod 755 "$ROOT/opt/fetu/app/fetu"
find "$ROOT/opt/fetu/app" -type d -exec chmod 755 {} +
find "$ROOT/opt/fetu/app" -type f -exec chmod go-w {} +
install -m 755 "$SERVICE" "$ROOT/opt/fetu/fetu-service"
install -m 755 "$CORE" "$ROOT/opt/fetu/core/sing-box"
install -m 755 "$REPO_ROOT/packaging/linux/common/register-user.sh" "$ROOT/opt/fetu/register-user.sh"
install -m 644 "$REPO_ROOT/packaging/linux/common/fetu.desktop" "$ROOT/usr/share/applications/fetu.desktop"
install -m 644 "$ICON" "$ROOT/usr/share/icons/hicolor/128x128/apps/fetu.png"

cat > "$ROOT/.INSTALL" <<'EOF'
post_install() {
  [ -x /opt/fetu/register-user.sh ] && /opt/fetu/register-user.sh install || true
}
post_upgrade() {
  [ -x /opt/fetu/register-user.sh ] && /opt/fetu/register-user.sh install || true
}
pre_remove() {
  [ -x /opt/fetu/register-user.sh ] && /opt/fetu/register-user.sh cleanup || true
}
post_remove() {
  rm -rf /var/lib/fetu 2>/dev/null || true
}
EOF
chmod 644 "$ROOT/.INSTALL"
SIZE="$(du -sb "$ROOT" | awk '{print $1}')"
BUILDDATE="$(date +%s)"
cat > "$ROOT/.PKGINFO" <<EOF
pkgname = fetu
pkgbase = fetu
pkgver = ${VERSION}-1
pkgdesc = Fetu VPN client
builddate = ${BUILDDATE}
packager = Fetu
size = ${SIZE}
arch = x86_64
license = GPL-3.0-or-later
depend = gtk3
depend = libsecret
depend = nftables
EOF

mkdir -p "$OUT"
NAME="fetu-${VERSION}-1-x86_64.pkg.tar.zst"
( cd "$ROOT" && tar --use-compress-program=zstd -cf "$OUT/$NAME" .PKGINFO .INSTALL opt usr )
echo "Arch package ready: $OUT/$NAME"
