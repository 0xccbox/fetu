#!/usr/bin/env bash
# Собирает .deb для Ubuntu / Debian / Linux Mint (x64).
# Требуется dpkg-deb (есть в любом Ubuntu/Debian-контейнере).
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
[ -x "$APP_DIR/fetu" ] || { echo "no executable fetu in $APP_DIR" >&2; exit 1; }
[ -x "$SERVICE" ] || { echo "no service binary: $SERVICE" >&2; exit 1; }
[ -x "$CORE" ] || { echo "no core binary: $CORE" >&2; exit 1; }
ICON="${ICON:-$REPO_ROOT/assets/brand/fetu-icon.png}"
[ -f "$ICON" ] || { echo "no icon: $ICON" >&2; exit 1; }

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
ROOT="$WORK/root"
mkdir -p "$ROOT/DEBIAN" "$ROOT/opt/fetu/app" "$ROOT/opt/fetu/core" \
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
install -m 755 "$SCRIPT_DIR/../../packaging/linux/common/register-user.sh" "$ROOT/opt/fetu/register-user.sh"
install -m 644 "$SCRIPT_DIR/../../packaging/linux/common/fetu.desktop" "$ROOT/usr/share/applications/fetu.desktop"
install -m 644 "$ICON" "$ROOT/usr/share/icons/hicolor/128x128/apps/fetu.png"

install -m 755 "$SCRIPT_DIR/../../packaging/linux/deb/postinst" "$ROOT/DEBIAN/postinst"
install -m 755 "$SCRIPT_DIR/../../packaging/linux/deb/prerm" "$ROOT/DEBIAN/prerm"
install -m 755 "$SCRIPT_DIR/../../packaging/linux/deb/postrm" "$ROOT/DEBIAN/postrm"
SIZE="$(du -sk "$ROOT" | awk '{print $1}')"
cat > "$ROOT/DEBIAN/control" <<EOF
Package: fetu
Version: ${VERSION}-1
Section: net
Priority: optional
Architecture: amd64
Maintainer: Fetu <noreply@0xccbox.github.io>
Installed-Size: ${SIZE}
Depends: libc6 (>= 2.35), libgtk-3-0, libsecret-1-0, libstdc++6, liblzma5, nftables
Description: Fetu VPN client
 Free and open-source VPN client for sing-box subscriptions.
 Installs the desktop app, VPN service and core together with a menu shortcut.
EOF

mkdir -p "$OUT"
PKG="$OUT/Fetu-${TAG}-linux-x64.deb"
dpkg-deb --build --root-owner-group "$ROOT" "$PKG" >/dev/null
echo "DEB ready: $PKG"
